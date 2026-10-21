import 'package:get/get.dart';
import '../../shortplay/bindings/shortplay_catalog_binding.dart';
import '../controllers/root_controller.dart';
import '../models/root_tab_destination.dart';

class RootBinding extends Bindings {
  @override
  void dependencies() {
    if (Get.isRegistered<RootController>()) return;
    final controller = RootController();
    if (controller.tabIds.contains(RootTabId.shortplay)) {
      ShortplayCatalogBinding().dependencies();
    }
    Get.put(controller);
  }
}
