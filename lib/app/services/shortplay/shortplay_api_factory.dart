import '../../utils/network/http_manager.dart';
import 'hongguo/hongguo_js_playback_resolver.dart';
import 'hongguo/hongguo_shortplay_api.dart';
import 'hongguo/hongguo_signed_media.dart';
import 'resolver/shortplay_resolver_api.dart';
import 'resolver/shortplay_resolver_client.dart';
import 'resolver/shortplay_resolver_config.dart';
import 'shortplay_api.dart';

/// 短剧模块的数据源构造入口。
///
/// - 默认行为（开关关闭或 `base_url` 缺失/非法）：直接返回 [HongguoShortplayApi]，
///   对象图与接入前完全一致，不构造取址客户端、零网络请求；
/// - 开关开启且 `base_url` 有效：外层包 [ResolverShortplayApi]（裁剪版，一期只接入
///   取流 resolve 与独立开关控制的分集 episodes），失败自动回落 [HongguoShortplayApi]。
ShortplaySource createShortplayApi({
  ShortplayResolverConfig? resolverConfig,
  Dio Function()? dioFactory,
}) {
  final createClient = dioFactory ?? Http.createSensitiveClient;
  final dio = createClient();
  final jsResolver = HongguoJsPlaybackResolver(dio: dio);
  final inner = HongguoShortplayApi(
    dio: dio,
    jsResolver: jsResolver,
    signedMedia: HongguoSignedMedia(dio: dio, jsResolver: jsResolver),
  );

  final resolver = resolverConfig ?? ShortplayResolverConfig.shared;
  if (!resolver.enabled || resolver.baseUrl == null) {
    resolver.warnIfMisconfigured();
    return inner;
  }
  return ResolverShortplayApi(
    inner: inner,
    config: resolver,
    client: ShortplayResolverClient(dio: createClient(), config: resolver),
  );
}
