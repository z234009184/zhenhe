import 'package:get/get.dart';
import '../controllers/shortplay_share_controller.dart';

class ShortplayShareBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<ShortplayShareController>(() => ShortplayShareController());
  }
}
