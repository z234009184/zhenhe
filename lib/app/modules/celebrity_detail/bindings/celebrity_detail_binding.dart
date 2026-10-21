import 'package:get/get.dart';

import '../controllers/celebrity_detail_controller.dart';

class CelebrityDetailBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<CelebrityDetailController>(() => CelebrityDetailController());
  }
}
