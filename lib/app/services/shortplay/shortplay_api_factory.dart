import '../../utils/network/http_manager.dart';
import 'hongguo/hongguo_js_playback_resolver.dart';
import 'hongguo/hongguo_shortplay_api.dart';
import 'hongguo/hongguo_signed_media.dart';

/// 短剧模块的数据源构造入口。
///
/// 控制器只通过这里拿实现，方便测试注入；播放取流优先走 JS 热更新引擎（`third_party/jsf`），
/// 异常时按策略回退内置/Dart 链路，目录、搜索与分集列表保持不变。
HongguoShortplayApi createShortplayApi() {
  final dio = Http.createSensitiveClient();
  return HongguoShortplayApi(
    dio: dio,
    signedMedia: HongguoSignedMedia(
      dio: dio,
      jsResolver: HongguoJsPlaybackResolver(dio: dio),
    ),
  );
}
