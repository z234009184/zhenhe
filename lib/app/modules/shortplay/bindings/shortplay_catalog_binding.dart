import 'package:get/get.dart';
import '../controllers/shortplay_catalog_controller.dart';

class ShortplayCatalogBinding extends Bindings {
  @override
  void dependencies() {
    if (!Get.isRegistered<ShortplayCatalogController>()) {
      Get.lazyPut<ShortplayCatalogController>(ShortplayCatalogController.new);
    }
  }
}
