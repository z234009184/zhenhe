import 'package:get/get.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../controllers/shortplay_search_controller.dart';

class ShortplaySearchBinding extends Bindings {
  @override
  void dependencies() {
    ShortplayLibraryService.register();
    // 旧短剧历史仅携带剧名，不能把旧源 ID 或播放进度套用到新版内容。
    final arguments = Get.arguments;
    final initialKeyword = arguments is String ? arguments.trim() : '';
    Get.lazyPut<ShortplaySearchController>(
      () => ShortplaySearchController(
        library: Get.find(),
        initialKeyword: initialKeyword,
      ),
    );
  }
}
