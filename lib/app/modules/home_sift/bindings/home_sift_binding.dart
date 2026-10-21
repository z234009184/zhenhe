import 'package:get/get.dart';

import '../controllers/home_sift_controller.dart';

class HomeSiftBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeSiftController>(
      () => HomeSiftController(),
    );
  }
}
