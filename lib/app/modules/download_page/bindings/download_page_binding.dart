import 'package:get/get.dart';

import '../controllers/download_page_controller.dart';
import '../../../utils/downloader/download_manager.dart';

/// 下载页面绑定
///
/// 负责依赖注入和控制器初始化
class DownloadPageBinding extends Bindings {
  @override
  void dependencies() {
    // 确保下载管理器已注册
    if (!Get.isRegistered<DownloadManager>()) {
      Get.put(DownloadManager(), permanent: true);
    }

    // 注册下载页面控制器
    Get.lazyPut<DownloadPageController>(() => DownloadPageController());
  }
}
