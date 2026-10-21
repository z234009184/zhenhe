import 'package:get/get.dart';
import 'package:flutter/widgets.dart';
import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../controllers/shortplay_history_controller.dart';

class ShortplayHistoryBinding extends Bindings {
  @override
  void dependencies() {
    ShortplayLibraryService.register();
    Get.lazyPut<ShortplayHistoryController>(
      () => ShortplayHistoryController(
        library: Get.find(),
        unlock: () async {
          if (!app.isPrivacyLockEnabled.value ||
              !app.isRequireLockOnHistory.value) {
            return true;
          }
          final result = Get.toNamed(
            Routes.APP_LOCK,
            arguments: {'mode': 'unlock', 'canPop': true},
          );
          await WidgetsBinding.instance.endOfFrame;
          final route = Get.rawRoute;
          final allowed = await result;
          // pop Future 早于退出动画，等待绑定与 Overlay 完全释放。
          if (route is TransitionRoute &&
              route.settings.name == Routes.APP_LOCK) {
            await route.completed;
          }
          return allowed == true;
        },
        onDenied: () {
          if (Get.currentRoute == Routes.SHORTPLAY_HISTORY) Get.back();
        },
      ),
    );
  }
}
