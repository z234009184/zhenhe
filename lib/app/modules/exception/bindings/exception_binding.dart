import 'package:get/get.dart';

import '../controllers/exception_controller.dart';

class ExceptionBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ExceptionController>(
      () => ExceptionController(),
    );
  }
}
