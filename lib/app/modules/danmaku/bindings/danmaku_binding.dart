import 'package:get/get.dart';

import '../controllers/danmaku_controller.dart';

class DanmakuBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<DanmakuController>(() => DanmakuController());
  }
}
