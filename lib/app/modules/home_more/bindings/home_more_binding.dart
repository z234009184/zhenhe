import 'package:get/get.dart';

import '../controllers/home_more_controller.dart';

class HomeMoreBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<HomeMoreController>(
      () => HomeMoreController(),
    );
  }
}
