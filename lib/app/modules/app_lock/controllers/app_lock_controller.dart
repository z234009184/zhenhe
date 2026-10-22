import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:vibration/vibration.dart';
import 'package:get/get.dart';
import '../../../../app_session.dart';
import '../../../utils/app_constants.dart';
import 'package:zhenhe/app/utils/toast_util.dart';

enum AppLockMode { unlock, set, change }

class AppLockController extends GetxController {
  AppLockMode mode = AppLockMode.unlock;
  var step = ''.obs; // for set/change flow
  var pin = ''.obs;
  String? firstPin;
  var errorTick = 0.obs;
  bool canPop = false;

  @override
  void onInit() {
    super.onInit();
    final arg = Get.arguments;
    final m = arg is Map ? arg['mode'] as String? : null;
    canPop = arg is Map ? arg['canPop'] ?? false : false;
    if (m == 'set') {
      mode = AppLockMode.set;
      step.value = 'enter_new';
    } else if (m == 'change') {
      mode = AppLockMode.change;
      step.value = 'verify_old';
    } else {
      mode = AppLockMode.unlock;
      step.value = 'unlock';
    }
  }

  void onDigit(String d) {
    if (pin.value.length >= 4) return;
    pin.value += d;
    HapticFeedback.selectionClick();
    if (pin.value.length == 4) {
      _onComplete(pin.value);
    }
  }

  void onBackspace() {
    if (pin.value.isNotEmpty) {
      pin.value = pin.value.substring(0, pin.value.length - 1);
      HapticFeedback.selectionClick();
    }
  }

  Future<void> _onComplete(String value) async {
    if (mode == AppLockMode.unlock) {
      final ok = _verify(value);
      if (ok) {
        HapticFeedback.lightImpact();
        Get.back(result: true);
      } else {
        Vibration.vibrate(duration: 200);
        ToastUtil.show('密码错误');
        pin.value = '';
        errorTick.value++;
      }
      return;
    }
    if (mode == AppLockMode.set) {
      if (step.value == 'enter_new') {
        firstPin = value;
        pin.value = '';
        step.value = 'confirm_new';
        return;
      }
      if (step.value == 'confirm_new') {
        if (firstPin == value) {
          HapticFeedback.lightImpact();
          _savePin(value);
          Get.back(result: true);
        } else {
          Vibration.vibrate(duration: 200);
          ToastUtil.show('两次输入不一致');
          pin.value = '';
          errorTick.value++;
        }
        return;
      }
    }
    if (mode == AppLockMode.change) {
      if (step.value == 'verify_old') {
        final ok = _verify(value);
        if (ok) {
          HapticFeedback.lightImpact();
          pin.value = '';
          step.value = 'enter_new';
        } else {
          Vibration.vibrate(duration: 200);
          ToastUtil.show('旧密码错误');
          pin.value = '';
          errorTick.value++;
        }
        return;
      }
      if (step.value == 'enter_new') {
        firstPin = value;
        pin.value = '';
        step.value = 'confirm_new';
        return;
      }
      if (step.value == 'confirm_new') {
        if (firstPin == value) {
          HapticFeedback.lightImpact();
          _savePin(value);
          Get.back(result: true);
        } else {
          Vibration.vibrate(duration: 200);
          ToastUtil.show('两次输入不一致');
          pin.value = '';
          errorTick.value++;
        }
        return;
      }
    }
  }

  bool _verify(String value) {
    final salt = app.storage.read(AppConstants.privacyLockSaltKey);
    final hash = app.storage.read(AppConstants.privacyLockPinHashKey);
    if (salt == null || hash == null) return false;
    final digest = sha256.convert(utf8.encode(value + salt)).toString();
    return digest == hash;
  }

  void _savePin(String value) {
    final salt = DateTime.now().millisecondsSinceEpoch.toString();
    final digest = sha256.convert(utf8.encode(value + salt)).toString();
    app.storage.write(AppConstants.privacyLockSaltKey, salt);
    app.storage.write(AppConstants.privacyLockPinHashKey, digest);
    app.isPrivacyLockEnabled.value = true;
    app.storage.write(AppConstants.privacyLockEnabledKey, true);
  }
}
