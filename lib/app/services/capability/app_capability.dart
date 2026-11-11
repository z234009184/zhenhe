/// 业务能力枚举：决定某个业务面在本构建中是否对用户可见。
///
/// 能力是「后台可改、客户端只读」的唯一真相；页面不得再用审核标志
/// 自行判断业务可见性。
enum AppCapability {
  /// 影视聚合首页（第三方片源与豆瓣元数据）。
  moviesHome('movies_home'),

  /// 直播。
  live('live'),

  /// 短剧。
  shortplay('shortplay'),

  /// 文音 - 阅读。
  mediaReading('media_reading'),

  /// 文音 - 音乐。
  mediaMusic('media_music'),

  /// 播放器工具（本机视频与链接播放），审核面核心能力。
  localPlayer('local_player'),

  /// 工具集。
  tool('tool'),

  /// 下载中心。
  downloads('downloads'),

  /// 邀请好友。
  invite('invite'),

  /// 会员与金币。
  vip('vip');

  const AppCapability(this.key);

  /// 后台 JSON 使用的稳定标识，改名不影响数据库内容。
  final String key;

  static AppCapability? fromKey(String key) {
    for (final capability in values) {
      if (capability.key == key) return capability;
    }
    return null;
  }
}
