import 'dart:async';
import 'package:zhenhe/app/modules/live/views/custom_live_resource.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app/utils/video_request_headers.dart';
import 'package:zhenhe/app/services/casting/cast_models.dart';
import 'package:zhenhe/app/services/casting/airplay_switch_coordinator.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:video_player/video_player.dart';

import '../../../../app_session.dart';
import '../../../common/video_player/dlna_controller.dart';
import '../../root/controllers/root_controller.dart';
import '../../root/models/root_tab_destination.dart';
import '../views/live_view.dart';
import '../data/live_channel.dart';
import '../utils/live_source_type.dart';
import '../utils/live_ui_policy.dart';

class LiveController extends GetxController with GetTickerProviderStateMixin {
  RootController rootController = Get.find<RootController>();

  /// 直播数据（按分组聚合后的频道）
  final liveMapList = <String, List<LiveChannel>>{}.obs;

  List<String> get groupList => liveMapList.keys.toList();

  List<LiveChannel> get channelList {
    return _channelsForGroup(currentGroupIndex.value);
  }

  List<LiveChannel> get selectedChannelList {
    return _channelsForGroup(selectedGroupIndex.value);
  }

  List<LiveChannel> _channelsForGroup(int groupIndex) {
    if (groupList.isEmpty) return [];
    if (groupIndex < 0 || groupIndex >= groupList.length) return [];
    return liveMapList[groupList[groupIndex]] ?? [];
  }

  LiveChannel? get currentChannel {
    if (channelList.isEmpty ||
        currentChannelIndex.value >= channelList.length) {
      return null;
    }
    return channelList[currentChannelIndex.value];
  }

  /// 索引状态
  final currentGroupIndex = 0.obs;
  final currentChannelIndex = 0.obs;
  final selectedGroupIndex = 0.obs;
  final selectedChannelIndex = 0.obs;

  /// UI 状态
  final isShowChannelList = false.obs;
  final isFullScreen = false.obs;
  final isLoading = true.obs;
  final isPlaying = false.obs;
  final showControls = true.obs;
  final errorMessage = ''.obs;
  final isCurrentSourceVod = false.obs;
  final channelSwitchMessage = ''.obs;

  /// 播放器相关
  VideoPlayerController? videoController;
  Worker? _worker;
  Timer? _hideControlsTimer;
  Timer? _channelSwitchMessageTimer;
  int _videoRequestId = 0;
  int _channelSwitchRequestId = 0;
  final Set<Future<void>> _disposalTasks = {};
  bool _leavingTab = false;
  DateTime? _lastGestureSwitchAt;
  static const Duration _gestureSwitchThrottle = Duration(milliseconds: 350);
  final Dio _playlistDio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 4),
      receiveTimeout: const Duration(seconds: 4),
      responseType: ResponseType.plain,
    ),
  );

  bool get shouldShowPlaybackControls {
    final controller = videoController;
    if (controller == null || !controller.value.isInitialized) return false;
    if (!isCurrentSourceVod.value) return false;
    return controller.value.duration.inMilliseconds > 0;
  }

  /// 自定义源
  String? customLiveM3u;
  final m3uController = TextEditingController();

  /// 动画控制器
  late AnimationController fadeController;
  late Animation<double> fadeAnimation;

  @override
  void onInit() {
    super.onInit();
    _initAnimations();
    _initWorker();
    loadData();
  }

  void _initAnimations() {
    fadeController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );
    fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: fadeController, curve: Curves.easeInOut));
  }

  void _initWorker() {
    _worker = ever(rootController.currentIndex, (index) async {
      if (rootController.tabIdAt(index) != RootTabId.live) {
        if (_leavingTab) return;
        await _disposeVideoController();
      } else if (videoController == null && currentChannel != null) {
        _leavingTab = false;
        onTapScreen();
        unawaited(_initializeVideo(currentChannel!.currentUrl));
      } else if (rootController.tabIdAt(index) == RootTabId.live) {
        _leavingTab = false;
      }
    });
  }

  /// 已显示的视频先释放；未完成初始化的源尚未创建画面，完成后自行清理。
  Future<void> prepareToLeaveTab() async {
    _leavingTab = true;
    _channelSwitchRequestId++;
    _videoRequestId++;
    final controller = videoController;
    if (controller != null && !controller.value.isInitialized) {
      videoController = null;
      isLoading.value = false;
      isPlaying.value = false;
      // initialize() 结束时会因 requestId 失效而释放这个未显示的控制器。
    } else if (controller != null) {
      await _disposeVideoController();
    }
    // 频道切换中可能已有显示中的旧画面正在异步释放。
    await Future.wait(_disposalTasks.toList());
  }

  /// 退出过程中又选回直播 Tab 时，重新启动已释放的频道画面。
  void resumeAfterTabCleanup() {
    _leavingTab = false;
    final channel = currentChannel;
    if (rootController.tabIdAt(rootController.currentIndex.value) ==
            RootTabId.live &&
        videoController == null &&
        channel != null) {
      unawaited(_initializeVideo(channel.currentUrl));
    }
  }

  /// 加载直播数据
  Future<void> loadData() async {
    if (liveMapList.isNotEmpty) return;

    try {
      isLoading.value = true;
      errorMessage.value = '';

      String? m3uUrl = await _getM3uUrl();
      if (m3uUrl == null || m3uUrl.trim().isEmpty) {
        errorMessage.value = '暂无直播源';
        isLoading.value = false;
        return;
      }

      final fetchedData = await app.fetchLiveDetail(m3uUrl: m3uUrl);
      liveMapList.value = groupChannelsByTvgId(fetchedData);

      if (channelList.isNotEmpty) {
        _startInitialPlaybackIfVisible();
        fadeController.forward();
      } else {
        errorMessage.value = '直播源中暂无可播放频道';
      }
    } on PostgrestException catch (e) {
      logger.e('Supabase error: $e');
      await _loadDefaultM3u();
    } catch (e) {
      logger.e('Load data error: $e');
      errorMessage.value = '加载直播源失败，请稍后重试';
      ToastUtil.show(errorMessage.value);
    } finally {
      isLoading.value = false;
      update();
    }
  }

  /// 强制重新加载频道数据，用于空态与失败态重试。
  Future<void> reloadData() async {
    await _disposeVideoController();
    liveMapList.clear();
    currentGroupIndex.value = 0;
    currentChannelIndex.value = 0;
    selectedGroupIndex.value = 0;
    selectedChannelIndex.value = 0;
    await loadData();
  }

  /// 只切换频道目录正在浏览的分组，不改变当前播放频道。
  void selectBrowseGroup(int groupIndex) {
    if (groupIndex < 0 || groupIndex >= groupList.length) return;
    selectedGroupIndex.value = groupIndex;
    selectedChannelIndex.value = groupIndex == currentGroupIndex.value
        ? currentChannelIndex.value
        : -1;
    update(['groupList']);
  }

  /// 从目录中选择并播放频道。
  Future<void> playChannel(int groupIndex, int channelIndex) {
    return switchChannel(groupIndex, channelIndex);
  }

  /// 重试当前频道；没有频道时重新拉取列表。
  Future<void> retryCurrentChannel() async {
    errorMessage.value = '';
    if (currentChannel == null) {
      await reloadData();
      return;
    }
    await switchChannel(currentGroupIndex.value, currentChannelIndex.value);
  }

  Future<String?> _getM3uUrl() async {
    try {
      final user = app.supabase.client.auth.currentUser;
      if (user == null) {
        return app.isReviewing.isFalse ? await app.getLiveM3uUrl() : null;
      }
      String uid = user.id;
      Map<String, dynamic>? liveMap = await app.supabase.client
          .from('custom_live_resource')
          .select()
          .eq('uuid', uid)
          .maybeSingle();

      if (liveMap != null && liveMap['m3u'] != null) {
        customLiveM3u = liveMap['m3u'].toString();
        return customLiveM3u;
      }

      if (app.isReviewing.isFalse) {
        return await app.getLiveM3uUrl();
      }
      return null;
    } catch (e) {
      logger.e('Get M3U URL error: $e');
      return app.isReviewing.isFalse ? await app.getLiveM3uUrl() : null;
    }
  }

  Future<void> _loadDefaultM3u() async {
    try {
      String? m3uUrl;
      if (app.isReviewing.isFalse) {
        m3uUrl = await app.getLiveM3uUrl();
      }
      if (m3uUrl == null || m3uUrl.trim().isEmpty) {
        errorMessage.value = '暂无直播源';
        return;
      }

      final fetchedData = await app.fetchLiveDetail(m3uUrl: m3uUrl);
      liveMapList.value = groupChannelsByTvgId(fetchedData);

      if (channelList.isNotEmpty) {
        _startInitialPlaybackIfVisible();
        fadeController.forward();
      }
    } catch (e) {
      logger.e('Load default M3U error: $e');
    } finally {
      update();
    }
  }

  /// 切换频道
  Future<void> switchChannel(int groupIndex, int index) async {
    if (index < 0 || groupIndex < 0) return;
    if (groupIndex >= groupList.length) return;
    final targetChannelList = _channelsForGroup(groupIndex);
    if (index >= targetChannelList.length) return;

    final switchRequestId = ++_channelSwitchRequestId;

    await _disposeVideoController();
    if (switchRequestId != _channelSwitchRequestId) return;

    currentGroupIndex.value = groupIndex;
    currentChannelIndex.value = index;
    selectedGroupIndex.value = groupIndex;
    selectedChannelIndex.value = index;
    update(['groupList']);

    // 重置源的索引，从第一个源开始尝试
    targetChannelList[index].resetSource();

    if (rootController.tabIdAt(rootController.currentIndex.value) !=
        RootTabId.live) {
      isLoading.value = false;
      update();
      return;
    }

    await _initializeVideo(targetChannelList[index].currentUrl);
    update();
  }

  /// 尝试切换到当前频道的下一个播放源
  void trySwitchToNextSource() {
    final channel = currentChannel;
    if (channel == null) return;

    if (channel.hasNextSource) {
      channel.tryNextSource();
      unawaited(_initializeVideo(channel.currentUrl));
    } else {
      // 所有源都试过了，重置后重试
      unawaited(
        switchChannel(currentGroupIndex.value, currentChannelIndex.value),
      );
    }
  }

  /// 初始化视频播放器（含自动切换备用源）
  Future<void> _initializeVideo(String url) async {
    if (_leavingTab ||
        rootController.tabIdAt(rootController.currentIndex.value) !=
            RootTabId.live) {
      isLoading.value = false;
      return;
    }

    if (videoController != null) {
      await _disposeVideoController();
    }
    if (_leavingTab ||
        rootController.tabIdAt(rootController.currentIndex.value) !=
            RootTabId.live) {
      isLoading.value = false;
      return;
    }

    final requestId = ++_videoRequestId;

    isLoading.value = true;
    isCurrentSourceVod.value = LiveSourceType.isDirectVodUrl(url);
    errorMessage.value = '';

    final controller = VideoPlayerController.networkUrl(
      Uri.parse(url),
      httpHeaders: VideoRequestHeaders.forUrl(url),
    );
    videoController = controller;

    try {
      await controller.setLooping(false);
      await controller.initialize();

      if (requestId != _videoRequestId || videoController != controller) {
        if (videoController == controller) videoController = null;
        await _disposeDetachedController(controller);
        return;
      }

      if (rootController.tabIdAt(rootController.currentIndex.value) ==
          RootTabId.live) {
        await controller.play();
        isPlaying.value = true;
        isLoading.value = false;
        _showControlsTemporarily();
        unawaited(_resolveCurrentSourceType(url, requestId));
      } else {
        await _disposeVideoController();
      }
    } catch (error) {
      if (requestId != _videoRequestId) {
        if (videoController == controller) videoController = null;
        await _disposeDetachedController(controller);
        return;
      }

      if (videoController == controller) {
        videoController = null;
      }
      await _disposeDetachedController(controller);

      // 尝试自动切换到同一频道的下一个播放源
      final channel = currentChannel;
      if (channel != null && channel.tryNextSource()) {
        logger.w(
          '直播源初始化失败，自动切换频道 [${channel.name}] 到第 ${channel.currentSourceIndex + 1}/${channel.sourceCount} 个源: $error',
        );
        isLoading.value = false;
        await _initializeVideo(channel.currentUrl);
        return;
      }

      // 所有源都尝试过了，显示错误
      logger.e('Video initialization error: $error');
      errorMessage.value = '频道加载失败，请稍后重试';
      ToastUtil.show(errorMessage.value);
      isLoading.value = false;
    }
  }

  void _startInitialPlaybackIfVisible() {
    if (rootController.tabIdAt(rootController.currentIndex.value) !=
        RootTabId.live) {
      isLoading.value = false;
      return;
    }

    onTapScreen();
    unawaited(
      switchChannel(currentGroupIndex.value, currentChannelIndex.value),
    );
  }

  /// 销毁视频控制器
  ///
  /// 使用安全的异步销毁逻辑，确保 MPV 原生线程有足够时间停止
  Future<void> _disposeVideoController() {
    late final Future<void> task;
    task = _disposeVideoControllerNow().whenComplete(() {
      _disposalTasks.remove(task);
    });
    _disposalTasks.add(task);
    return task;
  }

  Future<void> _disposeVideoControllerNow() async {
    final disposeRequestId = ++_videoRequestId;
    if (videoController != null) {
      final controller = videoController;
      videoController = null; // 先置空，阻止新的回调访问

      try {
        // 1. 停止播放
        await controller?.pause();
      } catch (e) {
        logger.w('暂停直播播放器失败，继续释放: $e');
      }
      try {
        await Future.delayed(const Duration(milliseconds: 100));
        await controller?.dispose();
        await Future.delayed(const Duration(milliseconds: 50));
      } catch (e) {
        logger.w('释放直播播放器失败: $e');
      } finally {
        if (_videoRequestId == disposeRequestId) {
          isPlaying.value = false;
          isLoading.value = false;
          isCurrentSourceVod.value = false;
        }
      }
    }
  }

  Future<void> _disposeDetachedController(
    VideoPlayerController controller,
  ) async {
    try {
      await controller.pause();
    } catch (e) {
      logger.w('暂停失效直播播放器失败，继续释放: $e');
    }
    try {
      await Future.delayed(const Duration(milliseconds: 100));
      await controller.dispose();
      await Future.delayed(const Duration(milliseconds: 50));
    } catch (e) {
      logger.w('释放失效直播播放器失败: $e');
    }
  }

  /// 全屏切换
  void toggleFullScreen() async {
    isFullScreen.toggle();
    if (isFullScreen.value) {
      _enterFullScreen();
    } else {
      _exitFullScreen();
    }
  }

  void _enterFullScreen() async {
    if (app.isLargeScreenDevice) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else if (GetPlatform.isMobile) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
      if (GetPlatform.isAndroid) {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      } else {
        await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersive);
      }
    }
    Navigator.push(
      Get.context!,
      MaterialPageRoute(
        builder: (ctx) =>
            const LiveView(presentation: LiveViewPresentation.standalone),
      ),
    );
  }

  void _exitFullScreen() async {
    isShowChannelList.value = false;

    if (app.isLargeScreenDevice) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
        DeviceOrientation.portraitDown,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else if (GetPlatform.isMobile) {
      await SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: [SystemUiOverlay.top, SystemUiOverlay.bottom],
      );
    }
    Get.back();
  }

  void handleBackPressed() {
    if (isFullScreen.value) {
      toggleFullScreen();
    } else {
      Get.back();
    }
  }

  /// 打开统一投屏弹窗。
  Future<void> startDLNAProjection() async {
    if (currentChannel == null) {
      ToastUtil.show('请先选择频道');
      return;
    }
    final channel = currentChannel!;
    final url = channel.currentUrl;
    final dlnaController = Get.isRegistered<DLNAController>()
        ? Get.find<DLNAController>()
        : Get.put(DLNAController());
    await dlnaController.open(
      media: CastMediaRequest(
        url: url,
        title: channel.name,
        mimeType: CastMediaRequest.inferMimeType(url),
        isLive: true,
        headers: VideoRequestHeaders.forCasting(url),
      ),
      pauseLocal: () async {
        await videoController?.pause();
        isPlaying.value = false;
      },
      resumeLocal: () async {
        await videoController?.play();
        isPlaying.value = true;
      },
      isSystemPlayer: app.playerType.value == AppConstants.playerTypeStandard,
      switchToSystemPlayer: () async {
        final context = AirPlayPlaybackContext<(int, int)>(
          mediaUrl: url,
          selection: (currentGroupIndex.value, currentChannelIndex.value),
          position: Duration.zero,
        );
        await const AirPlaySwitchCoordinator().switchAndRestore(
          context: context,
          pauseCurrentPlayback: () async {
            await videoController?.pause();
            isPlaying.value = false;
          },
          switchBackend: () async {
            app.playerType.value = AppConstants.playerTypeStandard;
            await app.storage.write(
              AppConstants.playerTypeKey,
              AppConstants.playerTypeStandard,
            );
            app.switchPlayer();
          },
          restore: (snapshot) =>
              switchChannel(snapshot.selection.$1, snapshot.selection.$2),
        );
      },
    );
  }

  /// 播放/暂停切换
  void togglePlayPause() {
    if (videoController == null) return;
    if (!shouldShowPlaybackControls) return;

    if (isPlaying.value) {
      videoController?.pause();
      isPlaying.value = false;
    } else {
      videoController?.play();
      isPlaying.value = true;
    }
    _showControlsTemporarily();
  }

  /// 控制栏显示/隐藏
  void toggleControls() {
    showControls.value = !showControls.value;
    if (showControls.value) {
      _showControlsTemporarily();
    } else {
      _hideControlsTimer?.cancel();
    }
  }

  void _showControlsTemporarily() {
    showControls.value = true;
    _hideControlsTimer?.cancel();
    _hideControlsTimer = Timer(const Duration(seconds: 5), () {
      if (isPlaying.value && !isShowChannelList.value) {
        showControls.value = false;
      }
    });
  }

  Future<void> _resolveCurrentSourceType(String url, int requestId) async {
    if (requestId != _videoRequestId) return;
    if (LiveSourceType.isDirectVodUrl(url)) {
      isCurrentSourceVod.value = true;
      update();
      return;
    }

    if (LiveSourceType.isLiveProtocolUrl(url) ||
        !LiveSourceType.isHlsUrl(url)) {
      isCurrentSourceVod.value = false;
      update();
      return;
    }

    final isVod = await _hlsPlaylistIsVod(url);
    if (requestId != _videoRequestId) return;

    isCurrentSourceVod.value = isVod;
    update();
  }

  Future<bool> _hlsPlaylistIsVod(String url) async {
    try {
      final uri = Uri.parse(url);
      final playlist = await _fetchPlaylist(uri);
      if (LiveSourceType.hlsPlaylistIsVod(playlist)) return true;

      final variantUri = LiveSourceType.firstVariantPlaylistUri(playlist, uri);
      if (variantUri == null) return false;

      final variantPlaylist = await _fetchPlaylist(variantUri);
      return LiveSourceType.hlsPlaylistIsVod(variantPlaylist);
    } catch (e) {
      logger.w('识别 HLS 直播/点播类型失败，默认按直播处理: $e');
      return false;
    }
  }

  Future<String> _fetchPlaylist(Uri uri) async {
    final response = await _playlistDio.getUri<String>(
      uri,
      options: Options(headers: VideoRequestHeaders.forUrl(uri.toString())),
    );
    return response.data ?? '';
  }

  /// 频道列表显示/隐藏
  void toggleIsShowChannelList() {
    isShowChannelList.value = !isShowChannelList.value;
    if (isShowChannelList.value) {
      selectedGroupIndex.value = currentGroupIndex.value;
      selectedChannelIndex.value = currentChannelIndex.value;
      showControls.value = true;
      _hideControlsTimer?.cancel();
    } else {
      _showControlsTemporarily();
    }
  }

  /// 根据播放器区域的垂直滑动切换频道。
  Future<bool> handleVerticalSwipe({
    required double distance,
    required double velocity,
  }) async {
    final direction = LiveUiPolicy.resolveSwipe(
      distance: distance,
      velocity: velocity,
    );
    if (direction == null) return false;
    return switchAdjacentChannel(direction, fromGesture: true);
  }

  /// 切换全局相邻频道；跨过空分组，但不会在首尾循环。
  Future<bool> switchAdjacentChannel(
    LiveChannelDirection direction, {
    bool fromGesture = false,
  }) async {
    if (groupList.isEmpty || currentChannel == null) return false;
    if (fromGesture && !_canHandleGestureSwitch()) return false;

    final position = LiveUiPolicy.adjacentPosition(
      groupSizes: [
        for (var group = 0; group < groupList.length; group++)
          _channelsForGroup(group).length,
      ],
      current: LiveChannelPosition(
        groupIndex: currentGroupIndex.value,
        channelIndex: currentChannelIndex.value,
      ),
      direction: direction,
    );
    if (position == null) return false;

    if (fromGesture) {
      _lastGestureSwitchAt = DateTime.now();
      HapticFeedback.lightImpact();
    }

    final target = _channelsForGroup(
      position.groupIndex,
    )[position.channelIndex];
    _showChannelSwitchMessage(target.name);
    await switchChannel(position.groupIndex, position.channelIndex);
    return true;
  }

  bool _canHandleGestureSwitch() {
    final lastSwitchAt = _lastGestureSwitchAt;
    if (lastSwitchAt == null) return true;
    return DateTime.now().difference(lastSwitchAt) >= _gestureSwitchThrottle;
  }

  void _showChannelSwitchMessage(String channelName) {
    channelSwitchMessage.value = channelName;
    _channelSwitchMessageTimer?.cancel();
    _channelSwitchMessageTimer = Timer(const Duration(milliseconds: 1200), () {
      channelSwitchMessage.value = '';
    });
  }

  /// 屏幕点击处理
  void onTapScreen() {
    if (isShowChannelList.value) {
      toggleIsShowChannelList();
    } else {
      toggleControls();
    }
  }

  /// 遥控器处理
  void handleRemoteControl(int keyCode) {
    if (keyCode == 19) {
      _handleUpKey();
    } else if (keyCode == 20) {
      _handleDownKey();
    } else if (keyCode == 66) {
      onTapScreen();
    }
  }

  /// 切换到上一频道
  void switchToPreviousChannel() {
    _handleUpKey();
  }

  /// 切换到下一频道
  void switchToNextChannel() {
    _handleDownKey();
  }

  void _handleUpKey() {
    unawaited(switchAdjacentChannel(LiveChannelDirection.previous));
  }

  void _handleDownKey() {
    unawaited(switchAdjacentChannel(LiveChannelDirection.next));
  }

  /// 跳转到添加订阅源页面
  void onJumpAddM3u() {
    Get.to(() => const CustomLiveResource());
  }

  /// 添加自定义订阅源
  Future<void> onTapAddM3u() async {
    final m3uUrl = m3uController.text.trim();
    final uri = Uri.tryParse(m3uUrl);
    if (m3uUrl.isEmpty ||
        uri == null ||
        !uri.hasScheme ||
        (uri.scheme != 'http' && uri.scheme != 'https')) {
      ToastUtil.show('请输入正确的订阅源');
      return;
    }

    try {
      isLoading.value = true;
      final fetchedData = await app.fetchLiveDetail(m3uUrl: m3uUrl);
      if (fetchedData.isEmpty) {
        ToastUtil.show('订阅源无可用频道，请检查地址');
        return;
      }

      final user = app.supabase.client.auth.currentUser;
      if (user == null) {
        ToastUtil.show('请先登录后再添加订阅源');
        return;
      }
      String uid = user.id;
      await app.supabase.client.from('custom_live_resource').upsert({
        'uuid': uid,
        'm3u': m3uUrl,
      });

      ToastUtil.show('添加成功');
      await Future.delayed(const Duration(seconds: 1));

      // 重新加载数据
      liveMapList.clear();
      liveMapList.value = groupChannelsByTvgId(fetchedData);
      customLiveM3u = m3uUrl;
      if (channelList.isNotEmpty) {
        await switchChannel(0, 0);
      }

      Get.back();
    } catch (e) {
      logger.e('Add M3U error: $e');
      ToastUtil.show('添加失败，请稍后重试');
    } finally {
      isLoading.value = false;
    }
  }

  /// 删除自定义订阅源
  Future<void> onDeleteCustomLiveM3u() async {
    try {
      Get.dialog(
        AlertDialog(
          title: const Text('确认删除'),
          content: const Text('确定要删除自定义订阅源吗？\n删除后将使用默认直播源。'),
          actions: [
            TextButton(onPressed: () => Get.back(), child: const Text('取消')),
            TextButton(
              onPressed: () async {
                Get.back();
                await _performDelete();
              },
              child: const Text('确定'),
            ),
          ],
        ),
      );
    } catch (e) {
      logger.e('Delete M3U error: $e');
      ToastUtil.show('删除失败');
    }
  }

  Future<void> _performDelete() async {
    try {
      isLoading.value = true;
      final user = app.supabase.client.auth.currentUser;
      if (user == null) {
        ToastUtil.show('请先登录');
        return;
      }
      String uid = user.id;
      await app.supabase.client
          .from('custom_live_resource')
          .delete()
          .eq('uuid', uid);

      liveMapList.clear();
      customLiveM3u = null;
      m3uController.clear();

      ToastUtil.show('删除成功');
      await loadData();

      Get.back();
    } catch (e) {
      logger.e('Perform delete error: $e');
      ToastUtil.show('删除失败');
    } finally {
      isLoading.value = false;
    }
  }

  @override
  void onClose() {
    _worker?.dispose();
    m3uController.dispose();
    fadeController.dispose();
    unawaited(_disposeVideoController());
    _hideControlsTimer?.cancel();
    _channelSwitchMessageTimer?.cancel();
    _playlistDio.close();
    super.onClose();
  }
}
