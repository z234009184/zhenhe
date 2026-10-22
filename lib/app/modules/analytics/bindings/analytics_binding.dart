import 'package:zhenhe/app/services/watch_analytics_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:get/get.dart';

import '../../../routes/app_pages.dart';
import '../controllers/analytics_controller.dart';

class AnalyticsBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<WatchAnalyticsService>(() => WatchAnalyticsService());
    final arguments = Get.arguments;
    final accessAlreadyGranted =
        arguments is Map && arguments['historyAccessGranted'] == true;
    Get.lazyPut<AnalyticsController>(
      () => AnalyticsController(
        analyticsService: Get.find(),
        historyService: app.historyService,
        isLoggedIn: app.isLogin,
        requiresPrivacyUnlock: () =>
            app.isPrivacyLockEnabled.value && app.isRequireLockOnHistory.value,
        requestPrivacyUnlock: () async {
          final result = await Get.toNamed(
            Routes.APP_LOCK,
            arguments: {'mode': 'unlock', 'canPop': true},
          );
          return result == true;
        },
        closePage: () => Get.back(),
        navigate: (route, {arguments}) async =>
            await Get.toNamed(route, arguments: arguments),
        accessAlreadyGranted: accessAlreadyGranted,
      ),
    );
  }
}
