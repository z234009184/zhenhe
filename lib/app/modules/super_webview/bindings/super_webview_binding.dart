import 'package:get/get.dart';

import '../controllers/super_webview_controller.dart';

/// 超级WebView绑定
class SuperWebviewBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SuperWebviewController>(() => SuperWebviewController());
  }
}
