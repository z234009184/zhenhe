import 'package:zhenhe/app/data/voice_intent_entity.dart';

class VoiceIntentParser {
  /// 使用本地规则解析用户语音文本,识别意图 (AI 功能已移除)
  Future<VoiceIntent> parseIntent(String text) async {
    // 统一改用本地规则匹配,不再调用大模型 API
    return _fallbackParse(text);
  }

  /// 规则匹配作为后备方案
  VoiceIntent _fallbackParse(String text) {
    final lowerText = text.toLowerCase();

    // 搜索意图
    if (lowerText.contains('找') ||
        lowerText.contains('搜索') ||
        lowerText.contains('查找') ||
        lowerText.contains('有没有') ||
        lowerText.contains('推荐') ||
        lowerText.contains('想看')) {
      return VoiceIntent(
        type: VoiceIntentType.search,
        confidence: 0.7,
        params: {'keyword': text},
        originalText: text,
      );
    }

    // 播放控制意图
    if (lowerText.contains('播放') ||
        lowerText.contains('暂停') ||
        lowerText.contains('继续') ||
        lowerText.contains('快进') ||
        lowerText.contains('快退') ||
        lowerText.contains('音量') ||
        lowerText.contains('亮度') ||
        lowerText.contains('倍速')) {
      String action = 'play';
      if (lowerText.contains('暂停')) action = 'pause';
      if (lowerText.contains('继续')) action = 'resume';
      if (lowerText.contains('快进')) action = 'forward';
      if (lowerText.contains('快退')) action = 'backward';
      if (lowerText.contains('音量') || lowerText.contains('声音')) {
        action = 'volume';
      }
      if (lowerText.contains('亮度') || lowerText.contains('屏幕')) {
        action = 'brightness';
      }

      return VoiceIntent(
        type: VoiceIntentType.playback,
        confidence: 0.7,
        params: {'action': action},
        originalText: text,
      );
    }

    // 导航意图
    if (lowerText.contains('打开') ||
        lowerText.contains('进入') ||
        lowerText.contains('返回') ||
        lowerText.contains('首页') ||
        lowerText.contains('收藏') ||
        lowerText.contains('历史') ||
        lowerText.contains('设置')) {
      String target = 'home';
      if (lowerText.contains('收藏')) target = 'favorite';
      if (lowerText.contains('历史')) target = 'history';
      if (lowerText.contains('设置')) target = 'settings';
      if (lowerText.contains('返回')) target = 'back';

      return VoiceIntent(
        type: VoiceIntentType.navigation,
        confidence: 0.7,
        params: {'target': target},
        originalText: text,
      );
    }

    // 未知意图
    return VoiceIntent(
      type: VoiceIntentType.unknown,
      confidence: 0.0,
      params: {},
      originalText: text,
    );
  }
}
