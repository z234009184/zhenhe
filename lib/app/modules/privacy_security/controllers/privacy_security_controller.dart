import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:get/get.dart';
import '../../../../app_session.dart';
import '../../../routes/app_pages.dart';
import 'package:zhenhe/app/utils/toast_util.dart';

class PrivacySecurityController extends GetxController {

  Future<void> togglePrivacyLock(bool isOn) async {
    final current = app.isPrivacyLockEnabled.value;
    if (isOn == current) return;
    // Keep UI state unchanged until verification succeeds.
    app.isPrivacyLockEnabled.refresh();
    if (isOn) {
      final hasPin =
          app.storage.read(AppConstants.privacyLockPinHashKey) != null;
      if (!hasPin) {
        final ok = await Get.toNamed(
          Routes.APP_LOCK,
          arguments: {'mode': 'set'},
        );
        if (ok == true) {
          app.isPrivacyLockEnabled.value = true;
          app.storage.write(AppConstants.privacyLockEnabledKey, true);
        } else {
          app.isPrivacyLockEnabled.refresh();
        }
        return;
      }
      app.isPrivacyLockEnabled.value = true;
      app.storage.write(AppConstants.privacyLockEnabledKey, true);
    } else {
      final hasPin =
          app.storage.read(AppConstants.privacyLockPinHashKey) != null;
      if (hasPin) {
        final ok = await Get.toNamed(
          Routes.APP_LOCK,
          arguments: {'mode': 'unlock', 'canPop': true},
        );
        if (ok != true) {
          app.isPrivacyLockEnabled.refresh();
          return;
        }
      }
      app.isPrivacyLockEnabled.value = false;
      app.storage.write(AppConstants.privacyLockEnabledKey, false);
    }
  }

  Future<void> toggleRequireOnLaunch(bool isOn) async {
    if (!app.isPrivacyLockEnabled.value) return;
    app.isRequireLockOnLaunch.value = isOn;
    app.storage.write(AppConstants.privacyLockRequireOnLaunchKey, isOn);
  }

  Future<void> toggleRequireOnHistory(bool isOn) async {
    if (!app.isPrivacyLockEnabled.value) return;
    app.isRequireLockOnHistory.value = isOn;
    app.storage.write(AppConstants.privacyLockRequireOnHistoryKey, isOn);
  }

  Future<void> onChangePin() async {
    if (!app.isPrivacyLockEnabled.value) {
      ToastUtil.show('请先开启密码保护');
      return;
    }
    final hasPin = app.storage.read(AppConstants.privacyLockPinHashKey) != null;
    final mode = hasPin ? 'change' : 'set';
    await Get.toNamed(Routes.APP_LOCK, arguments: {'mode': mode});
  }
}
