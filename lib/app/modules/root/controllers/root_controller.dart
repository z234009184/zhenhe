import 'dart:async';
import 'package:zhenhe/app/utils/app_constants.dart';

import 'package:zhenhe/app/modules/home/views/home_view.dart';
import 'package:zhenhe/app/modules/live/controllers/live_controller.dart';
import 'package:zhenhe/app/modules/live/views/live_view.dart';
import 'package:zhenhe/app/modules/profile/controllers/profile_controller.dart';
import 'package:zhenhe/app/modules/profile/views/profile_view.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter/widgets.dart';

import '../../../design/components/zh_empty_state.dart';
import '../../../routes/app_pages.dart';
import '../../media/controllers/media_home_controller.dart';
import '../../media/views/media_home_view.dart';
import '../models/root_tab_destination.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import '../../shortplay/views/shortplay_catalog_view.dart';
import '../../music_player/controllers/music_player_controller.dart';
import '../../music_player/controllers/music_browse_controller.dart';

class RootController extends GetxController {
  RootController({List<RootTabId>? tabs})
    : tabIds = List.unmodifiable(tabs ?? buildRootTabIds());

  final List<RootTabId> tabIds;
  List<RootTabDestination> get destinations =>
      tabIds.map(RootTabDestination.forId).toList(growable: false);
  RootTabId? tabIdAt(int index) =>
      index >= 0 && index < tabIds.length ? tabIds[index] : null;
  bool isMediaTab(int index) => tabIdAt(index) == RootTabId.live;

  //TODO: Implement RootController
  var currentIndex = 0.obs;

  /// 导航先响应点击；内容在该帧绘制完成后再切换。
  final RxInt selectedIndex = 0.obs;

  /// 媒体目标等待旧播放器退出时，先显示轻量过渡画面。
  final RxnInt pendingMediaIndex = RxnInt();
  int _tapGeneration = 0;

  /// 仅缓存已访问的普通页面，避免首页和个人页每次切回都重新装载整棵树。
  final Set<int> visitedNonMediaTabs = {0};

  /// 切离媒体页时保留其渲染表面，直到播放器释放完毕。
  final RxnInt retainedMediaIndex = RxnInt();
  Future<void>? _profileTabRefreshFuture;
  bool _isSwitchingTab = false;
  int? _pendingTabIndex;
  bool _isClosed = false;

  // ==================== 返回键处理 ====================

  /// 上次按返回键的时间
  DateTime? _lastBackPressedAt;

  /// 音乐覆盖层共用返回顺序；对话框由 Navigator 优先消费。
  bool dismissMusicLayer() {
    if (tabIdAt(currentIndex.value) != RootTabId.media) return false;
    if (Get.isRegistered<MusicPlayerController>() &&
        Get.find<MusicPlayerController>().dismissPlayerLayer()) {
      return true;
    }
    if (Get.isRegistered<MusicBrowseController>()) {
      final browse = Get.find<MusicBrowseController>();
      if (browse.isSearchVisible.value) {
        browse.closeSearch();
        return true;
      }
    }
    return false;
  }

  /// 处理返回键：返回 true 表示允许退出，false 表示拦截退出
  bool handleBackPressed() {
    if (dismissMusicLayer()) {
      _lastBackPressedAt = null;
      return false;
    }
    final moviesIndex = tabIds.indexOf(RootTabId.movies);
    if (moviesIndex >= 0 &&
        (currentIndex.value != moviesIndex ||
            selectedIndex.value != moviesIndex)) {
      _lastBackPressedAt = null;
      unawaited(onTap(moviesIndex));
      return false;
    }
    // 只在 Android 平台处理
    if (!GetPlatform.isAndroid) return true;

    if (_lastBackPressedAt == null ||
        DateTime.now().difference(_lastBackPressedAt!) >
            const Duration(seconds: 1)) {
      // 两次点击间隔超过1秒则重新计时
      _lastBackPressedAt = DateTime.now();
      ToastUtil.show('再按一次退出应用');
      return false;
    }
    // 1秒内再次按返回键，退出应用
    SystemNavigator.pop();
    return true;
  }

  /// 返回文音的音乐分段并展开播放器，沿用根 Tab 的切换流程。
  void openMusicFullPlayer() {
    final mediaIndex = tabIds.indexOf(RootTabId.media);
    if (_isClosed || mediaIndex < 0) return;
    unawaited(onTap(mediaIndex));
    if (Get.isRegistered<MediaHomeController>()) {
      Get.find<MediaHomeController>().select(MediaSegment.music);
    }
    if (Get.isRegistered<MusicPlayerController>()) {
      Get.find<MusicPlayerController>().openFullPlayer();
    }
  }

  late List<Widget> widgets = [
    for (final id in tabIds)
      switch (id) {
        RootTabId.movies => const HomeView(),
        RootTabId.live => const LiveView(
          presentation: LiveViewPresentation.tab,
        ),
        RootTabId.shortplay =>
          ShortplayPlatformPolicy.isEnabled()
              ? const ShortplayCatalogView()
              : const ZhEmptyState(title: '当前平台暂不支持短剧'),
        RootTabId.media => const MediaHomeView(),
        RootTabId.profile => const ProfileView(),
      },
  ];
  @override
  void onInit() async {
    super.onInit();

    if (app.isPrivacyLockEnabled.value && app.isRequireLockOnLaunch.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await Get.toNamed(Routes.APP_LOCK, arguments: {'mode': 'unlock'});
      });
    }
  }

  @override
  void onClose() {
    _isClosed = true;
    _tapGeneration++;
    logger.w('toolController close');
    super.onClose();
  }

  Future<void> onTap(int index) async {
    if (_isClosed || index < 0 || index >= widgets.length) return;
    selectedIndex.value = index;
    pendingMediaIndex.value = isMediaTab(index) && currentIndex.value != index
        ? index
        : null;
    final tapGeneration = ++_tapGeneration;
    WidgetsBinding.instance.scheduleFrame();
    await WidgetsBinding.instance.endOfFrame;
    if (_isClosed || tapGeneration != _tapGeneration) return;
    await _switchTabContent(index);
  }

  Future<void> _switchTabContent(int index) async {
    if (_isSwitchingTab) {
      // 原生播放器仍在退出时，普通页面无需等待；媒体页须排队避免双播放器。
      if (!isMediaTab(index)) {
        _pendingTabIndex = index;
        _commitTab(index);
      } else {
        _pendingTabIndex = index;
      }
      return;
    }
    if (currentIndex.value == index) return;

    final leavingMediaIndex =
        retainedMediaIndex.value ??
        (isMediaTab(currentIndex.value) ? currentIndex.value : null);
    if (leavingMediaIndex == null) {
      _commitTab(index);
      return;
    }

    _isSwitchingTab = true;
    var cleaned = false;
    try {
      // 先启动退出逻辑，再切页；旧 Texture 留在树中直到清理完成。
      final cleanup = prepareToLeaveMediaTab(leavingMediaIndex);
      retainedMediaIndex.value = leavingMediaIndex;
      if (!isMediaTab(index)) _commitTab(index);
      await cleanup;
      cleaned = true;
      if (!_isClosed &&
          _pendingTabIndex == null &&
          selectedIndex.value == index &&
          isMediaTab(index)) {
        _commitTab(index);
      }
    } catch (error) {
      logger.w('切换 Tab 前停止播放失败: $error');
      _pendingTabIndex = null;
      pendingMediaIndex.value = null;
      selectedIndex.value = currentIndex.value;
    } finally {
      if (cleaned) retainedMediaIndex.value = null;
      _isSwitchingTab = false;
      final pending = _pendingTabIndex;
      _pendingTabIndex = null;
      if (cleaned &&
          pending == leavingMediaIndex &&
          pending == selectedIndex.value) {
        if (currentIndex.value != pending) {
          _commitTab(pending!);
        }
        resumeMediaTabAfterCleanup(pending!);
      } else if (pending != null &&
          pending == selectedIndex.value &&
          pending != currentIndex.value) {
        unawaited(_switchTabContent(pending));
      }
    }
  }

  Future<void> prepareToLeaveMediaTab(int index) async {
    if (app.isReviewing.isTrue) return;
    if (tabIdAt(index) == RootTabId.live &&
        Get.isRegistered<LiveController>()) {
      await Get.find<LiveController>().prepareToLeaveTab();
    }
  }

  void resumeMediaTabAfterCleanup(int index) {
    if (tabIdAt(index) == RootTabId.live &&
        Get.isRegistered<LiveController>()) {
      Get.find<LiveController>().resumeAfterTabCleanup();
    }
  }

  void _commitTab(int index) {
    final didSwitchTab = currentIndex.value != index;
    if (!isMediaTab(index)) {
      visitedNonMediaTabs.add(index);
    }
    currentIndex.value = index;
    if (pendingMediaIndex.value == index) pendingMediaIndex.value = null;

    if (didSwitchTab && tabIdAt(index) == RootTabId.profile) {
      unawaited(refreshProfileTab());
    }
  }

  Future<void> refreshProfileTab() async {
    final existingRefresh = _profileTabRefreshFuture;
    if (existingRefresh != null) {
      await existingRefresh;
      return;
    }

    final refresh = _refreshProfileTabNow();
    _profileTabRefreshFuture = refresh;
    try {
      await refresh;
    } finally {
      if (identical(_profileTabRefreshFuture, refresh)) {
        _profileTabRefreshFuture = null;
      }
    }
  }

  Future<void> _refreshProfileTabNow() async {
    if (!canRefreshProfileTab) return;

    final wasVip = app.isVipUser.value;
    final isVip = await refreshVipStatusForProfileTab();

    await refreshProfileStateForProfileTab();

    if (isVip || wasVip != isVip) {
      await refreshResourcesForProfileTab();
    }
  }

  /// 以下方法保留为独立步骤，便于验证 Tab 刷新的调用顺序和资源刷新条件。
  bool get canRefreshProfileTab => app.isLogin();

  Future<bool> refreshVipStatusForProfileTab() async {
    await app.refreshVipStatus();
    return app.isVipUser.value;
  }

  Future<void> refreshProfileStateForProfileTab() async {
    if (!Get.isRegistered<ProfileController>()) return;

    final profileController = Get.find<ProfileController>();
    await profileController.getProfile();
    await profileController.refreshProfileSummary();
  }

  Future<void> refreshResourcesForProfileTab() {
    return app.refreshResources(force: true);
  }

  void onTapNotice() {
    app.showNotice(isAuto: false);
  }

  void onLongPressLogo() {
    final email = app.getCurrentUserEmail().toLowerCase();
    if (email != AppConstants.vipAdminEmail) return;
    Get.toNamed(Routes.VIP_ADMIN);
  }
}
