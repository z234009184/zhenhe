import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/utils/qr_login_payload.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../../app_session.dart';

class QrcodeController extends GetxController {
  final MobileScannerController scannerController = MobileScannerController();
  var barcode = ''.obs;
  var isScanning = true.obs;

  Future<void> onDetect(BarcodeCapture capture) async {
    if (!isScanning.value) return;

    final value = capture.barcodes.first.rawValue;
    if (value == null) return;

    barcode.value = value;
    isScanning.value = false;
    scannerController.stop();

    AppUtil.vibrateShort();

    final qrLoginPayload = QrLoginPayload.tryParse(value);
    if (qrLoginPayload != null) {
      final currentUser = app.supabase.client.auth.currentUser;
      final credentials = currentUser == null
          ? null
          : app.readQrLoginCredentials(userId: currentUser.id);
      final email = app.getCurrentUserEmail(fallback: credentials?.email ?? '');
      final pwd = credentials?.password ?? '';
      _showAuthLoginDialog(email: email, pwd: pwd, payload: qrLoginPayload);
      return;
    }

    if (value.contains('http') == true) {
      openWebView(value);
      return;
    }

    if (value.contains('login_')) {
      ToastUtil.show('旧版扫码登录二维码已失效，请在桌面端刷新二维码');
      restartScan(closeDialog: false);
      return;
    }

    _showScanResultDialog(value);
  }

  /// 扫码授权登录弹窗
  void _showAuthLoginDialog({
    required String email,
    required String pwd,
    required QrLoginPayload payload,
  }) {
    final isExpired = payload.isExpired;
    final needsLogin = email.isEmpty || pwd.isEmpty;
    final requiresAction = isExpired || needsLogin;
    final title = isExpired
        ? '二维码已过期'
        : needsLogin
        ? '需要重新登录'
        : '确认授权登录';
    final description = isExpired
        ? '请在待登录设备刷新二维码后重新扫描'
        : needsLogin
        ? '首次使用新版扫码登录，请先用账号密码重新登录一次'
        : '即将授权其他设备登录你的账号';

    Get.dialog<void>(
      Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: requiresAction
                  ? AppColors.error.withValues(alpha: 0.3)
                  : AppColors.primary.withValues(alpha: 0.3),
            ),
            boxShadow: [
              BoxShadow(
                color: (requiresAction ? AppColors.error : AppColors.primary)
                    .withValues(alpha: 0.15),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: requiresAction
                        ? [
                            AppColors.error,
                            AppColors.error.withValues(alpha: 0.65),
                          ]
                        : [
                            AppColors.primary,
                            AppColors.primary.withValues(alpha: 0.65),
                          ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  requiresAction
                      ? Icons.login_rounded
                      : Icons.verified_user_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              // 标题
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              // 描述
              Text(
                description,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              // 账号信息卡片（仅登录有效时显示）
              if (!requiresAction) ...[
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.primary.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.account_circle_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          email,
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              // 按钮组
              Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: restartScan,
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: GestureDetector(
                      onTap: () async {
                        if (isExpired) {
                          restartScan();
                        } else if (needsLogin) {
                          await app.signOut();
                        } else {
                          final ok = await authLogin(email, pwd, payload);
                          if (ok) restartScan();
                        }
                      },
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: requiresAction
                              ? AppColors.error
                              : AppColors.primary,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          isExpired
                              ? '重新扫描'
                              : needsLogin
                              ? '重新登录'
                              : '确认授权',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  /// 扫码结果弹窗
  void _showScanResultDialog(String value) {
    Get.dialog<void>(
      Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.15),
                blurRadius: 28,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppColors.success,
                      AppColors.success.withValues(alpha: 0.65),
                    ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.qr_code_rounded,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                '扫码成功',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SelectableText(
                  value,
                  maxLines: 4,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.textSecondary,
                        side: BorderSide(color: AppColors.divider),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () {
                        copyTextToClipboard(value);
                        restartScan();
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('复制'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: restartScan,
                      icon: const Icon(Icons.qr_code_scanner, size: 16),
                      label: const Text('重新扫描'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      barrierDismissible: true,
    );
  }

  Future<bool> authLogin(
    String email,
    String pwd,
    QrLoginPayload payload,
  ) async {
    try {
      if (payload.isExpired) {
        ToastUtil.show('二维码已过期，请在桌面端刷新后重试');
        return false;
      }

      final response = await Dio().post(
        payload.url,
        data: {'token': payload.token, 'email': email, 'pwd': pwd},
        options: Options(
          contentType: Headers.jsonContentType,
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 20),
          validateStatus: (_) => true,
        ),
      );

      final data = response.data;
      final message = data is Map ? data['message']?.toString() : null;
      if (response.statusCode == 200 && data is Map && data['ok'] == true) {
        ToastUtil.show('授权成功');
        return true;
      }

      ToastUtil.show(message ?? '授权失败，请重试');
      return false;
    } catch (e) {
      logger.e(e.toString());
      ToastUtil.show('授权连接失败，请确认两台设备在同一网络');
      return false;
    }
  }

  void restartScan({bool closeDialog = true}) {
    barcode.value = '';
    isScanning.value = true;
    scannerController.start();
    if (closeDialog) Get.back();
  }

  @override
  void onClose() {
    scannerController.dispose();
    super.onClose();
  }

  // 复制二维码结果
  void copyTextToClipboard(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    ToastUtil.show("复制成功");
  }

  // 打开地址
  void openWebView(String text) async {
    Get.offNamed(Routes.SUPER_WEBVIEW, arguments: text);
  }
}
