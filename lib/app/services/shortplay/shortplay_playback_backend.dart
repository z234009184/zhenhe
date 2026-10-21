import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:flutter/foundation.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'shortplay_desktop_backend.dart';
import 'shortplay_platform_policy.dart';

/// 渲染描述与首帧状态分离，桌面 Video 必须在等待首帧期间挂载。
class ShortplayRenderSurface {
  const ShortplayRenderSurface({this.textureId, this.video});
  final int? textureId;
  final VideoController? video;
}

abstract interface class ShortplayPlaybackBackend implements ShortplayPlayback {
  ShortplayRenderSurface? surfaceFor(int playerId);
  Future<void> setVolume(int playerId, double volume);
}

class NativeShortplayPlayback extends MethodChannelShortplayPlayback
    implements ShortplayPlaybackBackend {
  @override
  ShortplayRenderSurface? surfaceFor(int playerId) => null;
  @override
  Future<void> setVolume(int playerId, double volume) async {
    // 移动端音量沿用 ShortplayPlayerEnvironment 的系统音量链路。
  }
}

ShortplayPlayback createShortplayPlayback() =>
    ShortplayPlatformPolicy.isDesktop(
      platform: defaultTargetPlatform,
      isWeb: kIsWeb,
    )
    ? DesktopShortplayPlayback()
    : NativeShortplayPlayback();
