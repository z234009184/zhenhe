import 'package:get/get.dart';
import '../controllers/auth_controller.dart';

/// 认证模块绑定
class AuthBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AuthController>(() => AuthController());
  }
}
