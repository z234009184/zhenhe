enum VoiceIntentType {
  search, // 搜索影片
  playback, // 播放控制
  navigation, // 页面导航
  query, // 信息查询
  unknown, // 未知意图
}

enum PlaybackAction {
  play, // 播放
  pause, // 暂停
  resume, // 继续
  seek, // 跳转到指定位置
  forward, // 快进
  backward, // 快退
  volume, // 音量控制
  brightness, // 亮度控制
  speed, // 播放速度
  next, // 下一集
  previous, // 上一集
}

enum NavigationTarget {
  home, // 首页
  search, // 搜索页
  favorite, // 收藏夹
  history, // 观看历史
  analytics, // 观影分析
  settings, // 设置
  profile, // 个人中心
  back, // 返回
}

class VoiceIntent {
  final VoiceIntentType type;
  final double confidence;
  final Map<String, dynamic> params;
  final String originalText;

  VoiceIntent({
    required this.type,
    required this.confidence,
    required this.params,
    required this.originalText,
  });

  factory VoiceIntent.fromJson(Map<String, dynamic> json, String originalText) {
    return VoiceIntent(
      type: _parseIntentType(json['intent'] as String?),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0.0,
      params: json['params'] as Map<String, dynamic>? ?? {},
      originalText: originalText,
    );
  }

  static VoiceIntentType _parseIntentType(String? type) {
    switch (type?.toUpperCase()) {
      case 'SEARCH':
        return VoiceIntentType.search;
      case 'PLAYBACK':
        return VoiceIntentType.playback;
      case 'NAVIGATION':
        return VoiceIntentType.navigation;
      case 'QUERY':
        return VoiceIntentType.query;
      default:
        return VoiceIntentType.unknown;
    }
  }

  // 获取搜索关键词
  String? get searchKeyword => params['keyword'] as String?;

  // 获取播放控制动作
  PlaybackAction? get playbackAction {
    final action = params['action'] as String?;
    switch (action?.toLowerCase()) {
      case 'play':
        return PlaybackAction.play;
      case 'pause':
        return PlaybackAction.pause;
      case 'resume':
      case 'continue':
        return PlaybackAction.resume;
      case 'seek':
        return PlaybackAction.seek;
      case 'forward':
        return PlaybackAction.forward;
      case 'backward':
        return PlaybackAction.backward;
      case 'volume':
        return PlaybackAction.volume;
      case 'brightness':
        return PlaybackAction.brightness;
      case 'speed':
        return PlaybackAction.speed;
      case 'next':
        return PlaybackAction.next;
      case 'previous':
        return PlaybackAction.previous;
      default:
        return null;
    }
  }

  // 获取数值参数
  double? get numericValue {
    final value = params['value'];
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  // 获取单位
  String? get unit => params['unit'] as String?;

  // 获取导航目标
  NavigationTarget? get navigationTarget {
    final target = params['target'] as String?;
    switch (target?.toLowerCase()) {
      case 'home':
      case '首页':
        return NavigationTarget.home;
      case 'search':
      case '搜索':
        return NavigationTarget.search;
      case 'favorite':
      case '收藏':
      case '收藏夹':
        return NavigationTarget.favorite;
      case 'history':
      case '历史':
      case '观看历史':
        return NavigationTarget.history;
      case 'analytics':
      case '分析':
      case '观影分析':
        return NavigationTarget.analytics;
      case 'settings':
      case '设置':
        return NavigationTarget.settings;
      case 'profile':
      case '个人中心':
      case '我的':
        return NavigationTarget.profile;
      case 'back':
      case '返回':
        return NavigationTarget.back;
      default:
        return null;
    }
  }

  @override
  String toString() {
    return 'VoiceIntent(type: $type, confidence: $confidence, params: $params)';
  }
}

class VoiceCommandResult {
  final bool success;
  final String message;
  final dynamic data;

  VoiceCommandResult({required this.success, required this.message, this.data});

  factory VoiceCommandResult.success(String message, {dynamic data}) {
    return VoiceCommandResult(success: true, message: message, data: data);
  }

  factory VoiceCommandResult.failure(String message) {
    return VoiceCommandResult(success: false, message: message);
  }

  @override
  String toString() {
    return 'VoiceCommandResult(success: $success, message: $message)';
  }
}
