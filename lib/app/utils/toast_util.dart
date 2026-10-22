import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

class ToastUtil {
  static Future<void> show(String msg, {Duration? duration}) async {
    if (msg.isEmpty) return;
    try {
      SmartDialog.showToast(
        msg,
        maskColor: AppColors.black,
        animationType: SmartAnimationType.centerScale_otherSlide,
        displayTime: Duration(seconds: 3),
      );
      logger.w(msg);
    } catch (e) {
      logger.e('Toast 显示失败: $e, 消息: $msg');
    }
  }
}
