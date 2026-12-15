import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:internet_connection_checker_plus/internet_connection_checker_plus.dart';
import 'package:uuid/uuid.dart';
import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:zhenhe/app/utils/downloader/download_manager.dart';
import 'package:zhenhe/app/services/favorite_service.dart';
import 'package:zhenhe/app/services/history_service.dart';
import 'package:zhenhe/app/utils/network/dio_http_client.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dartx/dartx.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:logger/logger.dart' as log;
import 'package:m3u_parser_nullsafe/m3u_parser_nullsafe.dart';
import 'package:media_kit/media_kit.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:fvp/fvp.dart' as fvp;
import 'package:video_player_android/video_player_android.dart';
import 'package:video_player_avfoundation/video_player_avfoundation.dart';
import 'package:video_player_media_kit/video_player_media_kit.dart';
import 'app/data/app_config_entity.dart';
import 'app/data/json_parse_rule_entity.dart';
import 'app/data/user_profile_entity.dart';
import 'app/services/capability/app_capability.dart';
import 'app/services/capability/capability_resolver.dart';
import 'app/services/capability/capability_service.dart';
import 'app/modules/profile/controllers/profile_controller.dart';
import 'app/services/vip_service.dart';
import 'app/services/coin_service.dart';
import 'app/services/update_service.dart';
import 'app/services/media_playback_coordinator.dart';
import 'app/services/screen_awake_service.dart';
import 'app/services/shortplay/resolver/shortplay_resolver_config.dart';
import 'app/services/shortplay/shortplay_library_service.dart';
import 'app/services/shortplay/shortplay_resume_navigation.dart';
import 'app/services/shortplay/shortplay_cache_service.dart';
import 'app/services/casting/cast_service.dart';
import 'app/services/douban_content_cache.dart';
import 'app/services/douban_page_client.dart';
import 'app/modules/music_player/services/music_download_service.dart';
import 'app/modules/root/controllers/root_controller.dart';
import 'app/design/colors/color_font.dart';
import 'app/utils/network/http_manager.dart';
import 'app/utils/upgrade_manager.dart';
import 'app/utils/skip_time_manager.dart';
import 'app/utils/tv_remote_manager.dart';
import 'package:window_manager/window_manager.dart';

import 'app/utils/network/http_overrides.dart';
import 'app/utils/app_constants.dart';
import 'app/utils/random_user_info.dart';

export 'package:logger/logger.dart';
export 'app/utils/network/http_api.dart';

Future<void> initServices() async {
  logger.i('starting services ...');
  WidgetsFlutterBinding.ensureInitialized();
  if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
    await windowManager.ensureInitialized();
  }
  app = AppSession();
  await app.initService();
  logger.i('All services started...');
}

/// 关于 Logger 的说明：
/// 正常情况下log自己用作记录测试，没有任何其他目的的用 logger.v 注意：Release 模式下会忽略
/// 自己测试检查代码情况的比如：打印当前数组长度 这时候用 logger.d 注意：Release 模式下会忽略
/// 当你希望记录用户行为并上报到日志系统时 使用 logger.i 注意：Release 模式下会打印并记录
/// 当有需求打印警告的log时 使用 logger.w 注意：Release 模式下会打印并记录
/// 当有严重错误抛出时 使用 logger.e 注意：Release 模式下会打印并记录
/// 当有个严重的bug 怎么也验证不出来时（偶发），希望通过迭代让用户来帮住复现这种问题时，使用logger.wtf 注意：Release 模式下会打印并记录
/// logger 拦截器， 默认情况下为了性能考虑 logger.i 和 logger.d 在release模式下会被忽略
final log.Logger logger = log.Logger(
  printer: log.PrettyPrinter(
    methodCount: 4, // Number of method calls to be displayed
    errorMethodCount: 8, // Number of method calls if stacktrace is provided
    lineLength: 120, // Width of the output
    colors: true, // Colorful log messages
    printEmojis: true, // Print an emoji for each log message
    dateTimeFormat: log.DateTimeFormat.none,
  ),
  level: kDebugMode ? log.Level.all : log.Level.off,
);
late AppSession app;

// 存储键名常量已移至 AppConstants 类中

/// 应用会话管理服务
///
/// 全局单例服务，管理应用的核心状态和配置。
/// 负责初始化各种服务、管理用户状态、处理网络请求等。
///
/// 主要职责：
/// - 应用初始化（网络、存储、认证等）
/// - 用户状态管理（登录/登出）
/// - 全局配置管理（视频源、设置等）
/// - 网络请求管理（Dio配置、缓存等）
/// - 下载和历史记录管理
/// - 实时通信管理
class AppSession extends GetxService with WidgetsBindingObserver {
  static const Duration _deviceSessionCheckInterval = Duration(minutes: 5);
  static const Duration _foregroundSessionFreshness = Duration(seconds: 30);
  static const Duration _connectivityRefreshFreshness = Duration(seconds: 30);
  static const String _qrLoginCredentialsKey = 'qr_login_credentials';

  bool isLargeScreenDevice = false;

  /// 网络连接检查器
  final InternetConnection _connectionChecker = InternetConnection();
  DateTime? _lastConnectivityCheckAt;
  Future<bool>? _connectivityRefreshFuture;
  bool _isAppForeground = true;
  bool _hasInitializedSupabase = false;

  /// 是否有网
  var isNetworkOK = true.obs;

  /// 是否是蜂窝网络（internet_connection_checker_plus 不直接提供此信息，保持兼容性）
  var isCellularNet = false.obs;

  /// http 请求
  late Http http = Http();

  /// 后端云服务
  late Supabase supabase;

  /// 存储
  late GetStorage storage = GetStorage();

  /// 下载
  late GetStorage downloadBox = GetStorage('DownloadBox');

  /// 路径
  late Directory documentDir;

  /// 软件包信息
  late PackageInfo packageInfo;

  /// 后台配置
  AppConfigEntity? config;

  /// 历史观看记录服务
  HistoryService historyService = HistoryService();

  /// 下载管理

  /// 新的下载管理器
  late DownloadManager downloadManager;

  /// 收藏管理
  FavoriteService favoriteService = Get.put(FavoriteService());

  /// 影视源
  List<VideoSourceEntity> sources = [];
  Future<void>? _videoSourcesReadyFuture;
  bool? _defaultSourcesLoadedForVipAccess;

  /// 官方源
  List<VideoSourceEntity> defaultSources = [];

  /// 自定义源
  List<VideoSourceEntity> customSources = [];

  /// 直播数据
  Map<String, List<M3uItem>> liveMapList = {};

  /// 当前页面的路由 name
  var currentRoute = Routes.ROOT.obs;

  /// 是否显示启用自定义源
  var isEnableCustomSource = true.obs;

  /// 是否启用系统默认源
  var isEnableDefaultSource = true.obs;

  /// 是否开启敏感资源开关
  var sensitiveIsOn = false.obs;

  /// 是否本地纪录观看纪录
  var isOpenHistory = true.obs;

  /// 是否播放器自动播放下一集
  var isAutoPlayNext = true.obs;

  /// 播放器类型：0-系统播放器, 1-增强播放器, 2-原生播放器
  var playerType = AppConstants.defaultPlayerType.obs;

  var isPrivacyLockEnabled = false.obs;
  var isRequireLockOnLaunch = false.obs;
  var isRequireLockOnHistory = false.obs;

  /// 当前用户是否是 VIP 用户（替代旧 isCDKUser）
  var isVipUser = false.obs;

  /// 当前用户是否是cdk用户（已废弃，保留兼容，请使用 isVipUser）
  @Deprecated('使用 isVipUser 替代')
  bool get isCDKUser => isVipUser.value;
  @Deprecated('使用 isVipUser 替代')
  set isCDKUser(bool val) => isVipUser.value = val;

  /// 是否处于审核面。
  ///
  /// 只由 [CapabilityService] 写入，用于兼容既有调用点；
  /// 业务可见性一律读 [capability] 的能力结果，不要用本字段判断。
  var isReviewing = false.obs;

  /// 能力开关服务：后台可改、客户端只读的唯一可见性真相。
  late CapabilityService capability;

  /// 审核面镜像 Worker。
  Worker? _capabilityWorker;

  /// 当前是否为审核面。
  ///
  /// 服务未注册时（例如单元测试或初始化早期）按完整面处理。
  bool get isReviewSurface =>
      Get.isRegistered<CapabilityService>() &&
      Get.find<CapabilityService>().isReviewSurface;

  /// 能力是否可见；服务未注册时按可见处理。
  bool capabilityAllows(AppCapability capability) =>
      !Get.isRegistered<CapabilityService>() ||
      Get.find<CapabilityService>().allows(capability);

  /// 是否正在验证密码流程中（用于跳过登录状态监听的页面跳转）
  bool isVerifyingPassword = false;

  /// 退出登录进行中：避免监听器与调用方重复清理和重复跳转。
  bool _isSigningOut = false;

  /// 升级管理器
  UpgradeManager upgradeManager = UpgradeManager();
  SkipTimeManager skipTimeManager = SkipTimeManager();
  TVRemoteManager tvRemoteManager = TVRemoteManager();
  late MediaPlaybackCoordinator mediaPlaybackCoordinator;
  late CastService castService;

  /// 当前设备唯一标识（UUID，持久化在 GetStorage 中）
  String? _deviceId;

  /// 当前设备类型：phone / tablet / desktop
  String? _deviceType;

  Timer? _deviceSessionCheckTimer;
  DateTime? _lastDeviceSessionCheckAt;
  bool _isCheckingDeviceSession = false;

  /// 初始化应用
  ///
  /// 应用启动时的核心初始化方法，按顺序初始化各种服务：
  /// 1. 网络服务（Dio配置、缓存设置）
  /// 2. 存储服务（GetStorage）
  /// 3. 认证服务（Supabase）
  /// 4. 下载服务（M3U8下载器）
  /// 5. 历史记录和收藏管理
  /// 6. 视频源配置
  /// 7. 实时通信服务
  /// 8. 网络状态监听
  /// 9. 全局设置加载
  Future<void> initService() async {
    WidgetsBinding.instance.addObserver(this);
    _isAppForeground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    Http.enableSupabaseLogs = false; // 禁用 Supabase 日志
    Http.enableBinaryLogs = false; // 禁用二进制响应日志

    await http.setup();
    // 保持 Debug 和 Release 的 HTTPS 证书处理一致。
    HttpOverrides.global = MyHttpOverrides();

    await GetStorage.init();
    ShortplayResolverConfig.shared.restoreCache(storage);
    await GetStorage.init('DownloadBox');
    await GetStorage.init(MusicDownloadService.storageBoxName);
    await GetStorage.init('SearchHistory');
    await GetStorage.init('SourceFilter');
    await GetStorage.init('DanmakuCache'); // 弹幕缓存
    await GetStorage.init(DoubanContentCache.boxName);
    await GetStorage.init(DoubanContentCache.legacyPhotoBoxName);
    documentDir = await getApplicationDocumentsDirectory();
    if (GetPlatform.isDesktop) {
      Directory? downloadDir = await getDownloadsDirectory();
      if (downloadDir != null) {
        documentDir = downloadDir;
      }
    }

    supabase = await Supabase.initialize(
      url: AppConstants.supabaseUrl,
      publishableKey: AppConstants.supabaseAnonKey,
      httpClient: DioHttpClient.forSupabase(),
    );
    _hasInitializedSupabase = true;
    unawaited(refreshShortplayResolverConfig());

    // 能力开关必须在首帧前就绪：有缓存时同步生效，无缓存时有界等待一次。
    capability = await CapabilityService.register();
    isReviewing.value = capability.snapshot.value.isReviewSurface;
    _capabilityWorker = ever<CapabilitySnapshot>(
      capability.snapshot,
      (snapshot) => isReviewing.value = snapshot.isReviewSurface,
    );

    // 记录与隐私入口在 UI 创建前就需要这些值，不能等待后台联网任务。
    restoreHistoryPreferences();
    if (!kIsWeb && (GetPlatform.isMobile || GetPlatform.isDesktop)) {
      ShortplayLibraryService.register();
    }
    await ShortplayCacheService.register();

    // VIP 服务必须在首页首帧前完成注册。对外开关的远程查询仍在服务内
    // 异步执行，非会员默认隐藏，不会阻塞应用启动。
    await VipService.register(foregroundActive: _isAppForeground);
    await CoinService.register();

    mediaPlaybackCoordinator = Get.put(
      MediaPlaybackCoordinator(),
      permanent: true,
    );
    await mediaPlaybackCoordinator.initialize();
    await ShortplayResumeNavigation.register();

    Get.put(ScreenAwakeService(), permanent: true);

    castService = Get.put(CastService(), permanent: true);
    await castService.initialize();

    unawaited(initOtherService());
  }

  void restoreHistoryPreferences() {
    isOpenHistory.value = storage.read(AppConstants.isEnableHistoryKey) ?? true;
    isPrivacyLockEnabled.value =
        storage.read(AppConstants.privacyLockEnabledKey) ?? false;
    isRequireLockOnHistory.value =
        storage.read(AppConstants.privacyLockRequireOnHistoryKey) ?? false;
  }

  Future<void> initOtherService() async {
    packageInfo = await PackageInfo.fromPlatform();

    await refreshConnectivity(force: true, showOfflineToast: true);

    isLargeScreenDevice = AppUtil.isLargeScreenDevice();

    // 全局设置 从存储中获取
    // 敏感内容开关已移除，始终默认隐藏
    sensitiveIsOn.value = false;
    isEnableCustomSource.value =
        storage.read(AppConstants.isEnableCustomSourceKey) ?? true;
    isEnableDefaultSource.value =
        storage.read(AppConstants.isEnableDefaultSourceKey) ?? true;
    isAutoPlayNext.value = storage.read(AppConstants.isAutoPlayNextKey) ?? true;

    // 播放器类型
    final storedPlayerType = storage.read(AppConstants.playerTypeKey);
    if (storedPlayerType != null) {
      playerType.value = storedPlayerType;
    } else {
      // 所有平台默认使用 FVP，对 m3u8 源兼容性更好。
      playerType.value = AppConstants.playerTypeFVP;
    }

    isRequireLockOnLaunch.value =
        storage.read(AppConstants.privacyLockRequireOnLaunchKey) ?? false;

    switchPlayer();

    if (!kIsWeb) {
      // 设置屏幕方向为自动旋转
      if (isLargeScreenDevice) {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
          DeviceOrientation.portraitDown,
          DeviceOrientation.landscapeLeft,
          DeviceOrientation.landscapeRight,
        ]);
      } else {
        await SystemChrome.setPreferredOrientations([
          DeviceOrientation.portraitUp,
        ]);
      }
    }
    onListenAuthState();

    if (isLogin()) {
      unawaited(historyService.syncAfterLogin());
      unawaited(_registerDeviceSession());
    }

    // 初始化跳过时间管理器
    await skipTimeManager.init();

    // 初始化TV遥控器管理器
    Get.put(tvRemoteManager);

    // 初始化更新服务
    Get.put(UpdateService(), permanent: true);

    // 初始化升级管理器
    upgradeManager.init();

    // 初始化新的下载管理器（在AppSession注册之后）
    downloadManager = Get.put(DownloadManager(), permanent: true);

    await refreshResources();
  }

  Future<void> refreshResources({bool force = false}) async {
    logger.i('开始刷新资源... force: $force, isLogin: ${isLogin()}');
    if (!force && !isLogin()) {
      logger.w('由于未登录，跳过资源刷新');
      return;
    }

    try {
      await _ensureVideoSourcesRefresh();
      logger.i('正在检查VIP状态...');
      await refreshVipStatus();
      logger.i('正在拉取全局配置...');
      unawaited(fetchConfig());
      logger.i('资源刷新完成，共加载 ${sources.length} 个源');
    } catch (e) {
      logger.e('刷新资源失败: $e');
    }
  }

  Future<void> _ensureVideoSourcesRefresh({bool? allowVipAccess}) async {
    while (true) {
      final existing = _videoSourcesReadyFuture;
      if (existing != null) {
        await existing;
        if (allowVipAccess != true ||
            _defaultSourcesLoadedForVipAccess == true) {
          return;
        }
        continue;
      }

      final refreshFuture = _refreshVideoSourcesNow(
        allowVipAccess: allowVipAccess,
      );
      _videoSourcesReadyFuture = refreshFuture;
      try {
        await refreshFuture;
      } finally {
        if (identical(_videoSourcesReadyFuture, refreshFuture)) {
          _videoSourcesReadyFuture = null;
        }
      }
      return;
    }
  }

  Future<void> _refreshVideoSourcesNow({bool? allowVipAccess}) async {
    logger.i('正在获取默认资源...');
    if (allowVipAccess != null) {
      await fetchDefaultResourceForAccess(allowVip: allowVipAccess);
    } else {
      await fetchDefaultResource();
    }
    logger.i('正在获取自定义资源...');
    await fetchCustomResource();
    combineResources();
  }

  /// 确保搜索等前台流程可以复用同一轮影视源加载。
  Future<List<VideoSourceEntity>> ensureVideoSourcesReady() async {
    if (!isEnableDefaultSource.value && !isEnableCustomSource.value) {
      return const <VideoSourceEntity>[];
    }
    if (sources.isEmpty &&
        (defaultSources.isNotEmpty || customSources.isNotEmpty)) {
      combineResources();
    }
    if (sources.isEmpty) {
      await _ensureVideoSourcesRefresh();
    }
    return List<VideoSourceEntity>.unmodifiable(sources);
  }

  /// 返回当前搜索会话允许使用的影视源。
  ///
  /// VIP 决策来自搜索前的服务端 RPC；普通或校验不可用时只返回明确标记为
  /// 非会员的源，不读取会员缓存。VIP 首次生效时才补拉一次完整资源列表。
  Future<List<VideoSourceEntity>> ensureVideoSourcesForSearch({
    required bool allowVip,
  }) async {
    if (allowVip && _defaultSourcesLoadedForVipAccess != true) {
      await _ensureVideoSourcesRefresh(allowVipAccess: true);
    } else if (!allowVip && sources.isEmpty) {
      await _ensureVideoSourcesRefresh(allowVipAccess: false);
    } else {
      await ensureVideoSourcesReady();
    }

    if (!allowVip) {
      defaultSources.removeWhere((source) => source.vipOnly);
      sources.removeWhere((source) => source.vipOnly);
      _defaultSourcesLoadedForVipAccess = false;
    }

    return List<VideoSourceEntity>.unmodifiable(sources);
  }

  void onListenAuthState() {
    String? coinUserId = supabase.client.auth.currentUser?.id;
    supabase.client.auth.onAuthStateChange.listen((data) async {
      final event = data.event; // 获取事件类型
      if (Get.isRegistered<CoinService>()) {
        final coins = Get.find<CoinService>();
        final userId = data.session?.user.id;
        if (event == AuthChangeEvent.signedOut || userId != coinUserId) {
          coins.clear();
        }
        coinUserId = userId;
        if (userId != null &&
            (event == AuthChangeEvent.signedIn ||
                event == AuthChangeEvent.initialSession ||
                event == AuthChangeEvent.tokenRefreshed)) {
          unawaited(coins.refresh());
        }
      }
      if (Get.context == null) return;

      if (event == AuthChangeEvent.signedIn) {
        // 注册当前设备会话（每次登录都执行）
        unawaited(_registerDeviceSession());

        // 如果是在验证密码流程中（通过标记或当前在账号安全页面），跳过跳转
        final currentRoute = Get.currentRoute;
        if (isVerifyingPassword || currentRoute == Routes.ACCOUNT_SECURITY) {
          logger.i('密码验证中或在账号安全页面，跳过登录跳转');
          return;
        }

        // 如果当前已经在根页面，也跳过（说明用户已经登录状态）
        if (currentRoute == Routes.ROOT ||
            currentRoute == Routes.SETTING ||
            currentRoute == Routes.PROFILE) {
          logger.i('用户已在主页面，跳过登录跳转');
          return;
        }

        logger.i('用户已登录，先跳转到首页，资源刷新转为后台执行');
        Get.offAllNamed(Routes.ROOT);
        unawaited(refreshResources(force: true));
        unawaited(historyService.syncAfterLogin());
      } else if (event == AuthChangeEvent.signedOut) {
        logger.i('用户已登出');
        unawaited(
          clearQrLoginCredentials().catchError((Object error) {
            logger.w('清除扫码登录凭据失败: ${error.runtimeType}');
          }),
        );
        _stopDeviceSessionChecks();
        historyService.onSignedOut();
        // signOut() 自身已完成设备记录清理与跳转，这里只兜底服务端强制失效。
        if (!_isSigningOut) {
          _resetAfterSignOut();
        }
      }
    });
  }

  /// 单次刷新公网连通性。
  ///
  /// 默认 30 秒内复用缓存结果，不启动常驻监听。仅在启动、回到前台或用户
  /// 主动刷新且缓存为离线时调用，避免空闲期间持续唤醒网络。
  Future<bool> refreshConnectivity({
    bool force = false,
    bool showOfflineToast = false,
    @visibleForTesting Future<bool> Function()? probe,
  }) async {
    final lastCheckAt = _lastConnectivityCheckAt;
    final isFresh =
        lastCheckAt != null &&
        DateTime.now().difference(lastCheckAt) < _connectivityRefreshFreshness;
    if (!force && isFresh) return isNetworkOK.value;

    final activeRefresh = _connectivityRefreshFuture;
    if (activeRefresh != null) return activeRefresh;

    final refresh = _performConnectivityRefresh(
      probe: probe,
      showOfflineToast: showOfflineToast,
    );
    _connectivityRefreshFuture = refresh;
    try {
      return await refresh;
    } finally {
      if (identical(_connectivityRefreshFuture, refresh)) {
        _connectivityRefreshFuture = null;
      }
    }
  }

  Future<bool> _performConnectivityRefresh({
    Future<bool> Function()? probe,
    required bool showOfflineToast,
  }) async {
    try {
      final hasInternet = probe == null
          ? await _connectionChecker.hasInternetAccess
          : await probe();
      final wasOnline = isNetworkOK.value;
      isNetworkOK.value = hasInternet;
      _lastConnectivityCheckAt = DateTime.now();
      if (!hasInternet && wasOnline && showOfflineToast) {
        ToastUtil.show('当前无网络,请检查网络连接');
      }
      return hasInternet;
    } catch (e) {
      logger.e('检查网络连接失败', error: e);
      return isNetworkOK.value;
    }
  }

  void switchPlayer() {
    // 根据播放器类型配置后端
    if (playerType.value == AppConstants.playerTypeStandard) {
      // 标准播放器：iOS/macOS 使用 AVPlayer，Android 使用 ExoPlayer；Windows/Linux 用 fvp 补齐实现。
      if (Platform.isAndroid) {
        AndroidVideoPlayer.registerWith();
      } else if (Platform.isIOS || Platform.isMacOS) {
        AVFoundationVideoPlayer.registerWith();
      } else {
        fvp.registerWith(
          options: {
            'platforms': ['windows', 'linux'],
          },
        );
      }
    } else if (playerType.value == AppConstants.playerTypeFVP) {
      // FVP 播放器：作为用户手动选择的兼容后端。
      fvp.registerWith(
        options: {
          'platforms': ['android', 'ios', 'macos', 'windows', 'linux'],
          // 缓冲不足时以 1 秒为恢复门槛，最多预读 60 秒。
          'player': <String, String>{'buffer': '1000+600000'},
        },
      );
    } else if (playerType.value == AppConstants.playerTypeMediaKit) {
      // MediaKit 播放器：主要用于桌面端，也保留用户手动在移动端启用的能力。
      if (Platform.isMacOS) {
        // 使用原生渲染插件链接的完整安装名。Debug 重建替换框架后，短路径
        // 会再次加载 MPV，跨库传递句柄会触发 m_config_cache_from_shadow 断言。
        MediaKit.ensureInitialized(
          libmpv: '@rpath/Mpv.framework/Versions/A/Mpv',
        );
      }
      VideoPlayerMediaKit.ensureInitialized(
        android: true,
        iOS: true,
        macOS: true,
        windows: true,
        linux: true,
      );
    }
  }

  bool isLogin() {
    final curUser = supabase.client.auth.currentUser;
    if (curUser == null) {
      return false;
    }
    return true;
  }

  String getCurrentUserEmail({String fallback = ''}) {
    final currentUser = supabase.client.auth.currentUser;
    final sessionUser = supabase.client.auth.currentSession?.user;
    final email = currentUser?.email ?? sessionUser?.email;
    if (email != null && email.trim().isNotEmpty) {
      return email.trim();
    }

    final currentMetadata = currentUser?.userMetadata;
    final sessionMetadata = sessionUser?.userMetadata;
    final metadataEmail =
        currentMetadata?['email']?.toString() ??
        sessionMetadata?['email']?.toString();
    if (metadataEmail != null && metadataEmail.trim().isNotEmpty) {
      return metadataEmail.trim();
    }

    return fallback;
  }

  /// 保存当前账号用于手机扫码授权的登录凭据。
  ///
  /// 凭据仅保存在当前设备，不会写入 Supabase `profiles` 表。
  Future<void> saveQrLoginCredentials({
    required String userId,
    required String email,
    required String password,
  }) async {
    final normalizedUserId = userId.trim();
    final normalizedEmail = email.trim();
    if (normalizedUserId.isEmpty ||
        normalizedEmail.isEmpty ||
        password.isEmpty) {
      return;
    }

    await storage.write(_qrLoginCredentialsKey, <String, String>{
      'user_id': normalizedUserId,
      'email': normalizedEmail,
      'password': password,
    });
  }

  ({String email, String password})? readQrLoginCredentials({
    required String userId,
  }) {
    final value = storage.read<dynamic>(_qrLoginCredentialsKey);
    if (value is! Map) return null;

    final storedUserId = value['user_id']?.toString().trim() ?? '';
    final email = value['email']?.toString().trim() ?? '';
    final password = value['password']?.toString() ?? '';
    if (storedUserId != userId.trim() || email.isEmpty || password.isEmpty) {
      return null;
    }

    return (email: email, password: password);
  }

  Future<void> clearQrLoginCredentials() {
    return storage.remove(_qrLoginCredentialsKey);
  }

  void unFocusGlobal() {
    FocusScope.of(Get.context!).requestFocus(FocusNode());
  }

  // 注册完成时首次调用
  Future<void> signUpProfile() async {
    logger.i('开始初始化用户资料...');

    // 🌟 本地毫秒级生成随机昵称和签名，永不失效
    final userName = RandomUserInfoGenerator.generateRandomNickname();
    final desc = RandomUserInfoGenerator.generateRandomSignature();

    // 使用当前时间戳作为种子，为新用户生成一个独一无二的随机头像
    final seed = DateTime.now().microsecondsSinceEpoch.toString();
    String avatar = 'https://api.dicebear.com/7.x/adventurer/png?seed=$seed';

    logger.i('提交用户资料: name=$userName, desc=$desc');
    await updateProfile(userName: userName, avatar: avatar, website: desc);
    logger.i('用户资料初始化尝试完成');
  }

  /// 更新用户信息
  Future<void> updateProfile({
    String? userName,
    String? website,
    String? avatar,
  }) async {
    final User? user = supabase.client.auth.currentUser;
    if (user == null) {
      logger.e('无法更新个人资料：用户未登录');
      return;
    }
    final updates = {
      'id': user.id,
      'updated_at': DateTime.now().toIso8601String(),
      'username': userName,
      'avatar_url': avatar,
      'website': website,
    };
    logger.i('准备 upsert profile: $updates');
    try {
      await supabase.client.from('profiles').upsert(updates);
      logger.i('upsert profile 成功');
    } on PostgrestException catch (e) {
      logger.e(
        'PostgrestException updating profile: ${e.message}, code: ${e.code}, details: ${e.details}',
      );
      ToastUtil.show(e.message);
    } catch (e) {
      logger.e('Unexpected error updating profile: $e');
      ToastUtil.show(e.toString());
    }
  }

  /// 更新用户密码
  Future<void> updateProfileAccount({String? email, String? pwd}) async {
    if (email?.isBlank == true || pwd?.isBlank == true) return;
    final User? user = supabase.client.auth.currentUser;
    if (user == null) return;
    final updates = {'id': user.id, 'email': email};
    try {
      await supabase.client.from('profiles').upsert(updates);
    } on PostgrestException catch (e) {
      ToastUtil.show(e.message);
    } catch (e) {
      ToastUtil.show(e.toString());
    }
  }

  /// 刷新 VIP 状态
  Future<void> refreshVipStatus() async {
    if (Get.isRegistered<VipService>()) {
      await Get.find<VipService>().refreshVipStatusIfNeeded(
        force: true,
        showPrompt: false,
      );
      return;
    }

    try {
      final profile = await getProfile();
      if (profile == null) {
        isVipUser.value = false;
        return;
      }
      if (profile.vipStatus && profile.vipExpireAt != null) {
        final expireAt = DateTime.tryParse(profile.vipExpireAt!);
        isVipUser.value = expireAt != null && DateTime.now().isBefore(expireAt);
      } else {
        isVipUser.value = false;
      }
    } catch (e) {
      logger.e('刷新 VIP 状态失败: $e');
      isVipUser.value = false;
    }
  }

  /// 查询当前用户 VIP 是否有效
  Future<bool> isVipValid() async {
    try {
      final profile = await getProfile();
      if (profile?.vipStatus != true) return false;
      if (profile?.vipExpireAt == null) return false;
      final expireAt = DateTime.tryParse(profile!.vipExpireAt!);
      return expireAt != null && DateTime.now().isBefore(expireAt);
    } catch (e) {
      return false;
    }
  }

  Future<UserProfileEntity?> getProfile({String? userId}) async {
    try {
      userId ??= app.supabase.client.auth.currentUser!.id;
      final userProfileMap = await app.supabase.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .single();
      UserProfileEntity userProfile = UserProfileEntity.fromJson(
        userProfileMap,
      );
      return userProfile;
    } on PostgrestException catch (error) {
      logger.e(error.toString());
      if (error.message.contains('JWT')) {
        await signOut();
        ToastUtil.show('请重新登录');
      }
      return null;
    } catch (error) {
      logger.e(error.toString());
      return null;
    }
  }

  /// 登出后的落点：审核面回根页（游客可用），完整面回登录页。
  String get signOutLandingRoute {
    final isReviewSurface =
        Get.isRegistered<CapabilityService>() &&
        Get.find<CapabilityService>().isReviewSurface;
    return isReviewSurface ? Routes.ROOT : Routes.LOGIN;
  }

  /// 退出登录
  Future<void> signOut() async {
    if (_isSigningOut) return;
    _isSigningOut = true;
    if (Get.isRegistered<CoinService>()) {
      Get.find<CoinService>().clear();
    }
    logger.i('退出登录了');
    _stopDeviceSessionChecks();

    try {
      await clearQrLoginCredentials();
    } catch (error) {
      logger.w('清除扫码登录凭据失败: ${error.runtimeType}');
    }

    try {
      // 必须在仍持有会话时删除设备记录：登出后客户端变为 anon，
      // 对 user_sessions 没有 DELETE 权限，会稳定报 42501。
      await _removeDeviceSession();
      await supabase.client.auth.signOut();
    } on AuthException catch (error) {
      ToastUtil.show(error.message);
    } catch (error) {
      logger.e('退出登录失败: ${error.runtimeType}');
      ToastUtil.show('退出登录失败，请重试');
    } finally {
      _isSigningOut = false;
      // 只有会话确实失效才跳转；网络失败时留在原页面，允许用户重试。
      if (supabase.client.auth.currentSession == null) {
        _resetAfterSignOut();
      }
    }
  }

  /// 立即把导航与账号展示恢复到登出后的状态。
  void _resetAfterSignOut() {
    if (Get.isRegistered<ProfileController>()) {
      Get.find<ProfileController>().resetSignedOutState();
    }
    if (Get.isRegistered<RootController>()) {
      final rootController = Get.find<RootController>();
      rootController.currentIndex.value = 0;
      rootController.selectedIndex.value = 0;
    }
    Get.offAllNamed(signOutLandingRoute);
  }

  /// ===== 多设备会话管理 =====

  /// 获取或创建设备唯一标识（UUID v4，首次生成后持久化存储）
  String _getOrCreateDeviceId() {
    final stored = storage.read<String>(AppConstants.deviceIdKey);
    if (stored != null && stored.isNotEmpty) return stored;
    final newId = const Uuid().v4();
    storage.write(AppConstants.deviceIdKey, newId);
    return newId;
  }

  /// 检测当前设备类型（phone / tablet / desktop）
  Future<String> _detectDeviceType() async {
    try {
      if (GetPlatform.isIOS) {
        final ios = await DeviceInfoPlugin().iosInfo;
        final model = ios.model.toLowerCase();
        return model.contains('ipad') ? 'tablet' : 'phone';
      } else if (GetPlatform.isAndroid) {
        // 通过屏幕最短边判断平板（Material Design 标准：>600dp）
        final view = PlatformDispatcher.instance.views.first;
        final shortestSide =
            view.physicalSize.shortestSide / view.devicePixelRatio;
        return shortestSide > 600 ? 'tablet' : 'phone';
      }
    } catch (_) {}
    return 'desktop';
  }

  /// 注册当前设备会话（登录时调用）
  ///
  /// 同类设备最多允许两台同时登录，超额会话由服务端清理。
  /// 用户可在账号安全页面手动管理设备会话。
  Future<void> _registerDeviceSession() async {
    final userId = supabase.client.auth.currentUser?.id;
    if (userId == null) return;

    _deviceId ??= _getOrCreateDeviceId();
    _deviceType ??= await _detectDeviceType();

    try {
      await supabase.client.from('user_sessions').upsert({
        'user_id': userId,
        'device_type': _deviceType,
        'device_id': _deviceId,
        // 服务端按此时间保留同类设备中最近活跃的两台。
        'last_seen_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'user_id,device_id');
      _startDeviceSessionChecks();
      unawaited(checkCurrentDeviceSession(force: true));
      logger.i('设备会话已注册: $_deviceType ($_deviceId)');
    } catch (e) {
      logger.e('注册设备会话失败: $e');
    }
  }

  /// 移除当前设备会话（登出时调用）
  Future<void> _removeDeviceSession() async {
    _stopDeviceSessionChecks();

    if (_deviceId == null) return;
    try {
      await supabase.client
          .from('user_sessions')
          .delete()
          .eq('device_id', _deviceId!);
      logger.i('设备会话已移除: $_deviceId');
    } catch (e) {
      logger.e('移除设备会话失败: $e');
    }
  }

  void _startDeviceSessionChecks({bool? isLoggedInOverride}) {
    if (!_isAppForeground || !(isLoggedInOverride ?? isLogin())) return;
    _deviceSessionCheckTimer?.cancel();
    _deviceSessionCheckTimer = Timer.periodic(_deviceSessionCheckInterval, (_) {
      if (!_isAppForeground) return;
      unawaited(checkCurrentDeviceSession());
    });
  }

  void _stopDeviceSessionChecks({bool resetFreshness = true}) {
    _deviceSessionCheckTimer?.cancel();
    _deviceSessionCheckTimer = null;
    if (resetFreshness) {
      _lastDeviceSessionCheckAt = null;
      _isCheckingDeviceSession = false;
    }
  }

  @visibleForTesting
  void startDeviceSessionChecksForTesting() {
    _startDeviceSessionChecks(isLoggedInOverride: true);
  }

  @visibleForTesting
  bool get hasActiveDeviceSessionChecks =>
      _deviceSessionCheckTimer?.isActive ?? false;

  Future<void> checkCurrentDeviceSession({bool force = false}) async {
    if (!_isAppForeground) return;
    final userId = supabase.client.auth.currentUser?.id;
    if (userId == null || _deviceId == null) return;
    if (_isCheckingDeviceSession) return;

    final lastCheckAt = _lastDeviceSessionCheckAt;
    final isFresh =
        lastCheckAt != null &&
        DateTime.now().difference(lastCheckAt) < _foregroundSessionFreshness;
    if (!force && isFresh) return;

    _isCheckingDeviceSession = true;
    try {
      final rows = await supabase.client
          .from('user_sessions')
          .select('device_id')
          .eq('user_id', userId)
          .eq('device_id', _deviceId!)
          .limit(1);
      _lastDeviceSessionCheckAt = DateTime.now();

      if (rows.isEmpty) {
        logger.i('当前设备会话不存在，执行退出登录');
        ToastUtil.show('当前设备登录已被移除，即将退出');
        await signOut();
      }
    } catch (e) {
      logger.w('检查设备会话失败: $e');
    } finally {
      _isCheckingDeviceSession = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppForeground = true;
      unawaited(refreshConnectivity());
      if (Get.isRegistered<CapabilityService>()) {
        capability.setForegroundActive(true);
      }
      if (Get.isRegistered<VipService>()) {
        final vipService = Get.find<VipService>();
        vipService.setForegroundActive(true);
        unawaited(vipService.refreshVipStatusIfNeeded(showPrompt: false));
        unawaited(vipService.refreshVipPublicAccess());
      }
      if (_hasInitializedSupabase && isLogin()) {
        _startDeviceSessionChecks();
        unawaited(checkCurrentDeviceSession());
      }
      return;
    }

    _isAppForeground = false;
    _stopDeviceSessionChecks(resetFreshness: false);
    if (Get.isRegistered<CapabilityService>()) {
      capability.setForegroundActive(false);
    }
    if (Get.isRegistered<VipService>()) {
      Get.find<VipService>().setForegroundActive(false);
    }
  }

  @override
  void onClose() {
    _capabilityWorker?.dispose();
    _capabilityWorker = null;
    WidgetsBinding.instance.removeObserver(this);
    _stopDeviceSessionChecks();
    unawaited(DoubanPageClient.instance.dispose());
    unawaited(http.dispose());
    super.onClose();
  }

  /// 请求资源
  Future<List<VideoSourceEntity>> fetchDefaultResource() {
    return fetchDefaultResourceForAccess(allowVip: isVipUser.value);
  }

  Future<List<VideoSourceEntity>> fetchDefaultResourceForAccess({
    required bool allowVip,
  }) async {
    // 1. 默认降级资源（硬编码）
    final List staticSourcesList = [
      {
        "name": "极速资源",
        "url": "https://jszyapi.com/api.php/provide/vod/",
        "flag": 0,
        "jx_url": "https://dmplay.knowhub.vip/d?url=",
      },
      {
        "name": "量子",
        "url": "https://cj.lziapi.com/api.php/provide/vod/at/json/",
        "flag": 0,
        "jx_url": "https://dmplay.knowhub.vip/d?url=",
      },
      {
        "name": "暴风",
        "url": "https://bfzyapi.com/api.php/provide/vod/",
        "flag": 0,
        "jx_url": "https://jx.wolongzywcdn.com:65/m3u8.php?url=",
      },
    ];

    List? sourcesMapList;
    var loadedFromServer = false;

    // 2. 尝试从服务器拉取最新资源
    try {
      logger.i(
        allowVip ? '正在从服务器拉取全部影视资源（包含 VIP 专属源）...' : '正在从服务器拉取普通影视资源...',
      );
      final resourceTable = supabase.client.from('resource');
      sourcesMapList = allowVip
          ? await resourceTable.select()
          : await resourceTable.select().or(
              'vip_only.eq.false,vip_only.is.null',
            );
      loadedFromServer = true;

      // 请求成功，同步到本地缓存
      if (sourcesMapList.isNotEmpty) {
        logger.i('从服务器获取资源成功，正在更新本地缓存...');
        final regularSources = filterAccessibleDefaultSourceRows(
          sourcesMapList,
          isVip: false,
        );
        await storage.write(
          AppConstants.regularDefaultSourcesKey,
          regularSources,
        );
        await storage.write(
          AppConstants.defaultSourcesKey,
          allowVip ? sourcesMapList : regularSources,
        );
      }
    } on PostgrestException catch (e) {
      if (e.message.contains('JWT')) {
        signOut();
        return [];
      }
      logger.e('从服务器获取资源失败 (PostgrestException): ${e.message}');
    } catch (e) {
      logger.e('从服务器获取资源失败: $e');
    }

    // 3. 如果服务器请求失败，尝试从本地缓存读取
    if (sourcesMapList == null || sourcesMapList.isEmpty) {
      logger.w('正在尝试从本地缓存加载资源...');
      sourcesMapList = allowVip
          ? storage.read(AppConstants.defaultSourcesKey)
          : storage.read(AppConstants.regularDefaultSourcesKey) ??
                storage.read(AppConstants.defaultSourcesKey);

      if (sourcesMapList != null && sourcesMapList.isNotEmpty) {
        logger.i('已从本地缓存加载资源');
      } else {
        // 4. 如果本地缓存也没有，使用写死的默认资源
        logger.w('本地缓存为空，使用系统内置硬编码资源');
        sourcesMapList = staticSourcesList;
      }
    }

    sourcesMapList = filterAccessibleDefaultSourceRows(
      sourcesMapList,
      isVip: allowVip,
    );
    defaultSources = _parseVideoSources(sourcesMapList);
    if (defaultSources.isEmpty &&
        !identical(sourcesMapList, staticSourcesList)) {
      logger.w('远端或本地影视源均无法解析，使用系统内置资源');
      defaultSources = _parseVideoSources(staticSourcesList);
    }
    _defaultSourcesLoadedForVipAccess =
        allowVip &&
        (loadedFromServer || defaultSources.any((source) => source.vipOnly));

    return defaultSources;
  }

  @visibleForTesting
  static List<dynamic> filterAccessibleDefaultSourceRows(
    Iterable<dynamic> rawSources, {
    required bool isVip,
  }) {
    final regularSources = <dynamic>[];
    final vipSources = <dynamic>[];

    for (final source in rawSources) {
      final isVipOnly = source is Map && source['vip_only'] == true;
      if (isVipOnly) {
        if (isVip) {
          vipSources.add(source);
        }
      } else {
        regularSources.add(source);
      }
    }

    if (!isVip) return regularSources;
    return [...vipSources, ...regularSources];
  }

  List<VideoSourceEntity> _parseVideoSources(Iterable<dynamic> rawSources) {
    final parsedSources = <VideoSourceEntity>[];
    for (final rawSource in rawSources) {
      if (rawSource is! Map) continue;
      try {
        parsedSources.add(
          VideoSourceEntity.fromJson(Map<String, dynamic>.from(rawSource)),
        );
      } catch (e) {
        logger.w('跳过无法解析的影视源: ${e.runtimeType}');
      }
    }
    return parsedSources;
  }

  Future<List<VideoSourceEntity>> fetchCustomResource() async {
    // 查询自定义源
    try {
      final userId = supabase.client.auth.currentUser!.id;
      List res = await supabase.client
          .from('custom_vod_resource')
          .select()
          .eq('uid', userId);
      customSources = res.map((e) {
        return VideoSourceEntity.fromJson(Map<String, dynamic>.from(e as Map));
      }).toList();
    } on PostgrestException catch (e) {
      ToastUtil.show(e.message);
    } catch (e) {
      logger.e(e.toString());
    }
    return customSources;
  }

  void combineResources() {
    sources.clear();
    if (isEnableDefaultSource.value) {
      sources.addAll(defaultSources);
    }
    if (isEnableCustomSource.value) {
      sources.addAll(customSources);
    }
    logger.i(sources);
  }

  Future<String> getLiveM3uUrl() async {
    const defaultM3u = AppConstants.defaultLiveM3uUrl;
    try {
      Map<String, dynamic> resMap = await supabase.client
          .from('config2')
          .select()
          .single();
      String? m3uUrl = isVipUser.value
          ? resMap['live_m3u']
          : resMap['live_m3u_little'];
      return m3uUrl?.trim() ?? defaultM3u;
    } catch (e) {
      logger.e(e.toString());
      return defaultM3u;
    }
  }

  Future<Map<String, List<M3uItem>>> fetchLiveDetail({
    required String m3uUrl,
  }) async {
    if (m3uUrl.trim().isEmpty) return {};
    try {
      String m3uString = await http.get(
        m3uUrl,
        options: Options(
          responseType: ResponseType.plain,
          extra: {'skipIpHeader': true},
          connectTimeout: const Duration(seconds: 20),
          receiveTimeout: const Duration(seconds: 30),
        ),
      );
      final m3uList = M3uList.load(m3uString);
      liveMapList = _groupByType(m3uList.items);
      return liveMapList;
    } catch (e) {
      logger.e(e.toString());
      rethrow;
    }
  }

  Map<String, List<M3uItem>> _groupByType(List<M3uItem> list) {
    final Map<String, List<M3uItem>> grouped = {};
    for (var item in list) {
      if (item.groupTitle.isEmpty) item.groupTitle = '未知';
      grouped.putIfAbsent(item.groupTitle, () => []).add(item);
    }
    return grouped;
  }

  int _configRetryCount = 3;

  /// 应用远程 `config` 行里的短剧取址配置，并在提供 [storage] 时更新本地快照缓存。
  ///
  /// 抽成静态方法以便单元测试直接覆盖 `fetchConfig()` 接线路径。
  static void applyRemoteShortplayConfig(
    Map<String, dynamic>? data, {
    GetStorage? storage,
  }) {
    ShortplayResolverConfig.shared.applyRemoteConfig(data);
    if (storage != null) {
      unawaited(ShortplayResolverConfig.shared.persistCache(storage));
    }
  }

  /// 独立拉取短剧取址配置（游客首启也可执行），失败静默保留缓存或默认关闭。
  Future<void> refreshShortplayResolverConfig() async {
    if (!_hasInitializedSupabase) return;
    try {
      final data = await supabase.client
          .from('config')
          .select()
          .maybeSingle()
          .timeout(const Duration(seconds: 3));
      if (data == null) return;
      applyRemoteShortplayConfig(
        Map<String, dynamic>.from(data),
        storage: storage,
      );
    } catch (_) {
      // 远端不可用时静默保留本地快照或默认关闭，不阻塞启动与播放。
    }
  }

  /// 拉取配置
  /// type: 0表示所有， 1表示通知 2表示更新
  Future<void> fetchConfig({int type = 0}) async {
    try {
      final data = await supabase.client.from('config').select().single();
      applyRemoteShortplayConfig(
        Map<String, dynamic>.from(data),
        storage: storage,
      );
      config = AppConfigEntity.fromJson(data);
      _configRetryCount = 3;
      if (config != null) {
        if (type == 1) {
          showNotice();
        } else if (type == 2) {
          checkUpdate(showLatestToast: true);
        } else if (type == 0) {
          showNotice();
          checkUpdate();
        }
      }
    } on PostgrestException catch (e) {
      ToastUtil.show(e.message);
    } catch (e) {
      logger.e(e.toString());
      if (_configRetryCount <= 0) return;
      _configRetryCount--;
      Future.delayed(const Duration(seconds: 5)).then((_) {
        fetchConfig(type: type);
      });
    } finally {}
  }

  void showNotice({bool isAuto = true}) {
    if (isReviewing.isTrue) return;
    final today = DateTime.now().toString().split(' ')[0];
    if (isAuto) {
      final lastNoticeDate = storage.read(AppConstants.lastNoticeDateKey);
      if (lastNoticeDate == today) {
        return;
      }
    }

    final noticeContent = config?.notice ?? '';
    Get.dialog(
      AlertDialog(
        actionsPadding: EdgeInsets.only(bottom: 20),
        actionsAlignment: MainAxisAlignment.spaceEvenly,
        backgroundColor: AppColors.background,
        title: Text('帧盒文音📢', textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        content: SingleChildScrollView(
          child: noticeContent.isNotEmpty
              ? Html(
                  data: noticeContent,
                  onLinkTap: (url, attr, obj) {
                    if (url?.isNotEmpty == true) {
                      launchUrlString(url!);
                    }
                  },
                )
              : const Text('暂无新通知', style: TextStyle(fontSize: 15)),
        ),
        actions: [
          SizedBox(
            width: 200,
            height: 44,
            child: TextButton(
              autofocus: true,
              onPressed: () {
                storage.write(AppConstants.lastNoticeDateKey, today);
                Get.back();
              },
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                backgroundColor: AppColors.white,
                textStyle: AppTextStyle.xiBodyLarge,
              ),
              child: Text('好的'),
            ),
          ),
        ],
      ),
      barrierDismissible: false,
    );
  }

  void checkUpdate({bool showLatestToast = false}) {
    if (config != null) {
      upgradeManager.checkAndShowUpgrade(
        config!,
        packageInfo,
        showLatestToast: showLatestToast,
      );
    }
  }

  Future<void> openWebPageWithUrl(String url) async {
    Get.toNamed(Routes.SUPER_WEBVIEW, arguments: url);
  }

  /// 付费解析
  Future<String> jsonParseWithUrl(String originUrl, String? ruleUrl) async {
    try {
      if (ruleUrl == null) return originUrl;
      Map<String, dynamic>? ruleMap = jsonDecode(ruleUrl);
      if (ruleMap == null) return originUrl;
      JsonParseRuleEntity jsonParseRuleEntity = JsonParseRuleEntity.fromJson(
        ruleMap,
      );
      // String? jxUrl = jsonParseRuleEntity.jxUrl;
      // if (jxUrl?.isNotEmpty == true) {
      //   String? jxResultUrl = await VideoUrlExtractor.extractVideoUrl(('$jxUrl$originUrl'));
      //   if (jxResultUrl?.isNotEmpty == true) return jxResultUrl!;
      // }
      if (jsonParseRuleEntity.code == null) return originUrl;
      if (jsonParseRuleEntity.codeSuc == null) return originUrl;
      if (jsonParseRuleEntity.url == null) return originUrl;
      Map<String, dynamic> resMap = await http.get(
        '${jsonParseRuleEntity.parseUrl}$originUrl',
      );
      if (resMap[jsonParseRuleEntity.code].toString() ==
          jsonParseRuleEntity.codeSuc.toString()) {
        String resultUrl = resMap[jsonParseRuleEntity.url];
        logger.w('解析成功, \n 解析前地址:$originUrl \n 解析后地址:$resultUrl');
        return resultUrl;
      } else {
        return originUrl;
      }
    } catch (e) {
      return originUrl;
    }
  }
}
