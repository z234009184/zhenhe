import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../controllers/shortplay_search_controller.dart';

class ShortplaySearchBinding extends Bindings {
  @override
  void dependencies() {
    ShortplayLibraryService.register();
    Get.lazyPut<ShortplaySearchController>(
      () => ShortplaySearchController(library: Get.find()),
    );
  }
}
