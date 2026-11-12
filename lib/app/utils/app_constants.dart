/// 应用常量管理类
///
/// 统一管理应用中的硬编码常量和配置值，提高代码可维护性。
/// 将分散在各个文件中的魔法数字、字符串等提取到此处，
/// 便于统一修改和管理。
///
/// 使用方式：
/// ```dart
/// AppConstants.supabaseUrl
/// AppConstants.playbackSpeeds
/// AppConstants.minPasswordLength
/// ```
class AppConstants {
  // 私有构造函数，防止实例化
  AppConstants._();

  // ==================== 网络相关 ====================
  /// 官网入口，邀请注册与客户端下载共用此域名。
  static const String officialWebsiteUrl = 'https://zhenhewenyin.top/';

  /// Supabase 服务器地址
  static const String supabaseUrl = 'https://supabase.zhenhewenyin.top/';

  /// 会员管理入口的管理员邮箱（服务端另以 admin_users 表校验权限）。
  static const String vipAdminEmail = '1533727663@qq.com';

  /// Supabase 匿名密钥
  static const String supabaseAnonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJyb2xlIjoiYW5vbiIsImlzcyI6InN1cGFiYXNlIiwiaWF0IjoxNzg1NjY4MjcyLCJleHAiOjE5NDMzNDgyNzJ9.A4jaTTpK20G2IlA7r7TA7k25MT-4avPx5GCrknXmGzo';

  // ==================== 播放器相关 ====================
  /// 播放速度选项
  static const List<double> playbackSpeeds = [
    0.5,
    1.0,
    1.25,
    1.5,
    1.75,
    2.0,
    2.5,
    3.0,
  ];

  /// 视频填充模式
  static const List<String> fillModes = ['原始', '拉伸', '等比'];

  /// 默认播放速度索引
  static const int defaultSpeedIndex = 1;

  /// 默认填充模式索引
  static const int defaultFillModeIndex = 0;

  // ==================== 播放器类型 ====================
  /// 播放器类型：0-标准播放器, 1-FVP播放器, 2-MediaKit播放器
  static const int playerTypeStandard = 0; // 原 playerTypeSystem
  static const int playerTypeFVP = 1; // 原 playerTypeEnhanced
  static const int playerTypeMediaKit = 2; // 原 playerTypeNative

  // 保持向后兼容的别名
  static const int playerTypeSystem = playerTypeStandard;
  static const int playerTypeEnhanced = playerTypeFVP;
  static const int playerTypeNative = playerTypeMediaKit;

  /// 播放器类型默认值（FVP播放器）
  static const int defaultPlayerType = playerTypeFVP;

  /// 播放器名称列表
  static const List<String> playerTypeNames = ['系统自带', 'FVP', 'MediaKit'];

  /// 播放器描述列表
  static const List<String> playerTypeDescriptions = [
    '使用系统原生播放器，稳定性最好',
    '使用 FVP 全平台后端，兼容性强',
    '使用 MediaKit 后端，功能丰富',
  ];

  static const int failoverErrorWindowSeconds = 20;
  static const int failoverCooldownSeconds = 30;
  static const int maxErrorsBeforeFailover = 2;
  static const int longPressBoostThresholdMs = 300;

  /// 影视播放器长按屏幕时使用的临时倍速。
  static const double longPressBoostSpeed = 2.0;

  // ==================== 验证相关 ====================
  /// 最小密码长度
  static const int minPasswordLength = 6;

  /// 最小验证码长度
  static const int minOtpLength = 6;

  /// 最大重试次数
  static const int maxRetryCount = 3;

  /// 重试延迟时间
  static const Duration retryDelay = Duration(seconds: 1);

  // ==================== 缓存相关 ====================
  /// 缓存最大过期时间
  static const Duration cacheMaxStale = Duration(days: 3);

  /// 缓存目录名称
  static const String cachePath = 'zhenheCache';

  /// 下载缓存目录名称
  static const String downloadCachePath = 'DownloadBox';

  /// 本地 M3U8 文件名
  static const String localM3u8Name = 'index.m3u8';

  // ==================== 时间相关 ====================
  /// 控制条自动隐藏延迟时间
  static const Duration controlBarHideDelay = Duration(seconds: 3);

  /// 定时器更新间隔
  static const Duration timerInterval = Duration(milliseconds: 1000);

  /// 翻页动画持续时间
  static const Duration flipAnimationDuration = Duration(milliseconds: 450);

  // ==================== 界面相关 ====================
  /// 大屏设备最小宽度
  static const double largeScreenMinWidth = 600.0;

  /// 侧边栏最小宽度
  static const double sideNavMinWidth = 150.0;

  /// 默认间距
  static const double defaultSpacing = 2.0;

  /// 默认圆角半径
  static const double defaultBorderRadius = 3.0;

  // ==================== 网络请求相关 ====================
  /// 连接超时时间
  static const Duration connectTimeout = Duration(seconds: 30);

  /// 接收超时时间
  static const Duration receiveTimeout = Duration(seconds: 60);

  /// 发送超时时间
  static const Duration sendTimeout = Duration(seconds: 30);

  // ==================== 其他常量 ====================
  /// 默认网站地址
  static const String defaultWebsite = '';

  /// 赞助入口，未配置时不跳转。
  static const String sponsorUrl = '';

  /// 默认直播源，未配置时显示无直播源。
  static const String defaultLiveM3uUrl = '';

  /// 默认用户昵称
  static const String defaultUserName = '我是小白';

  /// 默认头像地址
  static const String defaultAvatarUrl =
      'https://api.dicebear.com/7.x/adventurer/png?seed=zhenhe_default';

  /// 默认描述
  static const String defaultDescription = '今天天气真好,我有点想你了.';

  // ==================== 存储键名 ====================
  /// 敏感内容开关键名
  static const String sensitiveKey = 'sensitiveKey';

  /// 默认影视资源缓存键名
  static const String defaultSourcesKey = 'defaultSourcesKey';

  /// 普通影视资源缓存键名（不包含 VIP 专属源）
  static const String regularDefaultSourcesKey = 'regularDefaultSourcesKey';

  /// 自定义源开关键名
  static const String isEnableCustomSourceKey = 'isEnableCustomSourceKey';

  /// 默认源开关键名
  static const String isEnableDefaultSourceKey = 'isEnableDefaultSourceKey';

  /// 历史记录开关键名
  static const String isEnableHistoryKey = 'isEnableHistoryKey';

  /// 自动播放下一集开关键名
  static const String isAutoPlayNextKey = 'isAutoPlayNextKey';

  /// 系统播放器开关键名（已废弃，保留用于迁移）
  static const String isSystemPlayerKey = 'isSystemPlayerKey';

  /// 播放器类型键名
  static const String playerTypeKey = 'playerTypeKey';

  /// 隐私锁开关键名
  static const String privacyLockEnabledKey = 'privacyLockEnabledKey';

  /// 启动时要求密码开关键名
  static const String privacyLockRequireOnLaunchKey =
      'privacy_lock_require_on_launch';
  static const String privacyLockRequireOnHistoryKey =
      'privacy_lock_require_on_history';

  /// 隐私锁PIN哈希键名
  static const String privacyLockPinHashKey = 'privacyLockPinHashKey';

  /// 隐私锁盐值键名
  static const String privacyLockSaltKey = 'privacyLockSaltKey';

  /// 设备唯一标识键名（用于多设备会话管理）
  static const String deviceIdKey = 'device_unique_id';

  /// 上次通知日期键名
  static const String lastNoticeDateKey = 'lastNoticeDate';

  /// 音乐播放列表键名
  static const String musicPlaylistKey = 'music_playlist';

  /// 当前播放索引键名
  static const String currentIndexKey = 'current_index';

  // ==================== 错误信息 ====================
  /// 网络相关错误信息
  static const String networkError = '网络连接失败，请检查网络设置';
  static const String networkTimeout = '网络请求超时，请稍后重试';
  static const String networkUnavailable = '网络不可用，请检查网络连接';
  static const String serverError = '服务器暂时无法响应，请稍后重试';
  static const String serverMaintenance = '服务器维护中，请稍后再试';

  /// 认证相关错误信息
  static const String loginFailed = '登录失败，请检查邮箱和密码';
  static const String registerFailed = '注册失败，请稍后重试';
  static const String authExpired = '登录已过期，请重新登录';
  static const String authInvalid = '认证信息无效，请重新登录';
  static const String otpError = '验证码错误，请重新输入';
  static const String otpExpired = '验证码已过期，请重新获取';
  static const String passwordLengthError = '密码最少 6 位';
  static const String emailFormatError = '请输入正确的邮箱地址';
  static const String emailNotVerified = '邮箱未验证，请检查邮箱并点击验证链接';

  /// 播放器相关错误信息
  static const String playerLoadFailed = '视频加载失败，请尝试切换播放源';
  static const String playerNetworkError = '网络不稳定，视频播放中断';
  static const String playerFormatNotSupported = '视频格式不支持，请尝试其他播放源';
  static const String playerDecodeError = '视频解码失败，请尝试其他播放源';
  static const String playerTimeout = '视频加载超时，请检查网络连接';

  /// 文件操作相关错误信息
  static const String fileNotFound = '文件不存在，请重新下载';
  static const String filePermissionDenied = '文件权限不足，请检查存储权限';
  static const String fileWriteError = '文件写入失败，请检查存储空间';
  static const String fileReadError = '文件读取失败，请重新下载';
  static const String fileCorrupted = '文件已损坏，请重新下载';

  /// 数据库相关错误信息
  static const String databaseError = '数据操作失败，请稍后重试';
  static const String databaseCorrupted = '数据已损坏，正在尝试修复';
  static const String databaseFull = '存储空间不足，请清理缓存';

  /// 下载相关错误信息
  static const String downloadFailed = '下载失败，请检查网络连接';
  static const String downloadPaused = '下载已暂停，点击继续下载';
  static const String downloadInsufficientSpace = '存储空间不足，无法下载';
  static const String downloadNetworkError = '网络中断，下载已暂停';

  /// 通用错误信息
  static const String unknownError = '发生未知错误，请稍后重试';
  static const String operationFailed = '操作失败，请稍后重试';
  static const String permissionDenied = '权限不足，请在设置中开启相关权限';
  static const String resourceNotFound = '资源不存在，请刷新页面';
  static const String serviceUnavailable = '服务暂时不可用，请稍后重试';

  /// 用户友好的提示信息
  static const String retrySuggestion = '点击重试或更换其他选项';
  static const String checkNetworkSuggestion = '请检查网络连接后重试';
  static const String contactSupportSuggestion = '如问题持续存在，请联系客服';
  static const String clearCacheSuggestion = '尝试清理应用缓存后重试';
}
