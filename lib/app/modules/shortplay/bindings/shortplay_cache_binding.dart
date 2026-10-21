import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';
import '../controllers/shortplay_cache_controller.dart';

class ShortplayCacheBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut(
      () => ShortplayCacheController(Get.find<ShortplayCacheService>()),
    );
  }
}
