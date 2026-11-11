import 'package:get/get.dart';

import '../../profile/bindings/profile_binding.dart';
import 'root_binding.dart';

/// 根页面依赖：只注册当前能力面真正会用到的模块。
///
/// 审核面不注册影视与直播控制器，避免它们在首帧发起内容请求。
class RootShellBinding extends Bindings {
  @override
  void dependencies() {
    RootBinding().dependencies();
    ProfileBinding().dependencies();
  }
}
