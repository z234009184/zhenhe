import 'package:get/get.dart';

import '../controllers/shortplay_validation_controller.dart';

class ShortplayValidationBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ShortplayValidationController>()) {
      Get.lazyPut<ShortplayValidationController>(
        ShortplayValidationController.new,
      );
    }
  }
}
