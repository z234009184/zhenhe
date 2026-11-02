import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import '../../media/bindings/media_binding.dart';
import '../../shortplay/bindings/shortplay_catalog_binding.dart';
import '../controllers/root_controller.dart';

class RootBinding extends Bindings {
  @override
  void dependencies() {
    if (ShortplayPlatformPolicy.isEnabled()) {
      ShortplayCatalogBinding().dependencies();
    }
    MediaBinding().dependencies();
    if (!Get.isRegistered<RootController>()) {
      Get.put(RootController());
    }
  }
}
