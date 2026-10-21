import 'package:get/get.dart';

import '../controllers/device_support_controller.dart';

class DeviceSupportBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DeviceSupportController>(
      () => DeviceSupportController(),
    );
  }
}
