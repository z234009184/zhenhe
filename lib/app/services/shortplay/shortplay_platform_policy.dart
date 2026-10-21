import 'package:flutter/foundation.dart';

/// 短剧各项能力分别判断，避免桌面调用移动专用通道。
abstract final class ShortplayPlatformPolicy {
  static bool isDesktop({
    required TargetPlatform platform,
    required bool isWeb,
  }) =>
      !isWeb &&
      (platform == TargetPlatform.macOS ||
          platform == TargetPlatform.windows ||
          platform == TargetPlatform.linux);
  static bool supportsNativePlayback({
    required TargetPlatform platform,
    required bool isWeb,
  }) =>
      !isWeb &&
      (platform == TargetPlatform.android || platform == TargetPlatform.iOS);
  static bool supportsOnlinePlayback({
    required TargetPlatform platform,
    required bool isWeb,
  }) =>
      supportsNativePlayback(platform: platform, isWeb: isWeb) ||
      isDesktop(platform: platform, isWeb: isWeb);
  static bool supportsDownloads({
    required TargetPlatform platform,
    required bool isWeb,
  }) => supportsNativePlayback(platform: platform, isWeb: isWeb);
  static bool supportsNativePrewarm({
    required TargetPlatform platform,
    required bool isWeb,
  }) => supportsNativePlayback(platform: platform, isWeb: isWeb);
  static bool isEnabled() =>
      showTab(platform: defaultTargetPlatform, isWeb: kIsWeb);
  static bool showTab({
    required TargetPlatform platform,
    required bool isWeb,
  }) => supportsOnlinePlayback(platform: platform, isWeb: isWeb);
}
