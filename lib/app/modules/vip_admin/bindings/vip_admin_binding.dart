import 'package:get/get.dart';

import '../controllers/vip_admin_controller.dart';

class VipAdminBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(() => VipAdminController());
  }
}
