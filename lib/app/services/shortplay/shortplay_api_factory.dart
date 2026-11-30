import '../../utils/network/http_manager.dart';
import 'hongguo/hongguo_js_playback_resolver.dart';
import 'hongguo/hongguo_shortplay_api.dart';
import 'hongguo/hongguo_signed_media.dart';

/// 短剧模块的数据源构造入口。
///
/// 控制器只通过这里拿实现，方便测试注入；分集列表（`fetchEpisodeList`）与播放取流（`resolve`）
/// 共享同一个 `HongguoJsPlaybackResolver`（统一 `ShortplayBundleManager` 与 `ShortplayJsRuntime`），
/// 异常时按策略回退内置双入口保底包或备用链路。
HongguoShortplayApi createShortplayApi() {
  final dio = Http.createSensitiveClient();
  final jsResolver = HongguoJsPlaybackResolver(dio: dio);
  return HongguoShortplayApi(
    dio: dio,
    jsResolver: jsResolver,
    signedMedia: HongguoSignedMedia(dio: dio, jsResolver: jsResolver),
  );
}
