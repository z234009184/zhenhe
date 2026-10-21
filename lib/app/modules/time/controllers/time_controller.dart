import 'dart:async';

import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../services/screen_awake_service.dart';

class TimeController extends GetxController {
  static const String _screenAwakeOwnerId = 'time';

  Timer? timer;
  RxBool isDigit = true.obs; // 默认显示数字时钟
  RxBool isShowNavBar = true.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(
      Get.find<ScreenAwakeService>().setOwner(
        _screenAwakeOwnerId,
        enabled: true,
      ),
    );

    // 强制横屏显示
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void onClose() {
    unawaited(
      Get.find<ScreenAwakeService>().setOwner(
        _screenAwakeOwnerId,
        enabled: false,
      ),
    );
    timer?.cancel();

    SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    super.onClose();
  }

  void onSwitchClock() {
    print('onSwitchClock called, current isDigit: ${isDigit.value}');
    isDigit.value = !isDigit.value;
    print('onSwitchClock updated, new isDigit: ${isDigit.value}');
  }

  void onTapShowNavBar() {
    print(
      'onTapShowNavBar called, current isShowNavBar: ${isShowNavBar.value}',
    );
    isShowNavBar.value = !isShowNavBar.value;
    print('onTapShowNavBar updated, new isShowNavBar: ${isShowNavBar.value}');
  }
}
