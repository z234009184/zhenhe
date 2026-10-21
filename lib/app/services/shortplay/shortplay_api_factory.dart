import '../../utils/network/http_manager.dart';
import 'hongguo/hongguo_shortplay_api.dart';

/// 短剧模块的数据源构造入口。
///
/// 控制器只通过这里拿实现，方便测试注入；后续若需要多源，可在此做选择，
/// 不影响页面与播放链路。
HongguoShortplayApi createShortplayApi() =>
    HongguoShortplayApi(dio: Http.createSensitiveClient());
