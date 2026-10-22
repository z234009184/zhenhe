import 'package:zhenhe/app/common/ios26_dialog.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/supabase_error_util.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../app_session.dart';

/// 账号安全控制器
class AccountSecurityController extends GetxController {
  // 加载状态
  final isLoading = false.obs;

  /// 修改登录密码
  void onTapChangePassword() {
    _showCurrentPasswordDialog();
  }

  /// 验证当前密码
  void _showCurrentPasswordDialog() {
    final currentPasswordController = TextEditingController();
    final isDarkMode = Get.isDarkMode;

    showIOS26Dialog(
      context: Get.context!,
      title: '验证身份',
      content: '请输入当前密码以验证身份',
      textController: currentPasswordController,
      inputPlaceholder: '当前密码',
      inputField: Container(
        decoration: BoxDecoration(
          color: isDarkMode
              ? Colors.white.withOpacity(0.08)
              : Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextField(
          controller: currentPasswordController,
          obscureText: true,
          style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
          decoration: InputDecoration(
            hintText: '请输入当前密码',
            hintStyle: TextStyle(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.4)
                  : Colors.black.withOpacity(0.3),
            ),
            border: InputBorder.none,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
          ),
        ),
      ),
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '下一步',
          isPrimary: true,
          onPressed: () async {
            final currentPassword = currentPasswordController.text.trim();
            if (currentPassword.isEmpty) {
              ToastUtil.show('请输入当前密码');
              return;
            }
            // Get.back();
            await _verifyCurrentPassword(currentPassword);
          },
        ),
      ],
    );
  }

  /// 验证当前密码是否正确
  Future<void> _verifyCurrentPassword(String currentPassword) async {
    isLoading.value = true;
    // 设置密码验证标记，防止触发登录状态监听器的页面跳转
    app.isVerifyingPassword = true;

    try {
      final email = app.supabase.client.auth.currentUser?.email;
      if (email == null) {
        ToastUtil.show('获取用户信息失败');
        return;
      }

      // 尝试使用当前密码重新登录来验证
      await app.supabase.client.auth.signInWithPassword(
        email: email,
        password: currentPassword,
      );

      // 验证成功，关闭当前对话框并显示新密码输入对话框
      Get.back();
      _showNewPasswordDialog();
    } on AuthException catch (e) {
      ToastUtil.show(SupabaseErrorUtil.translate(e.message));
    } catch (e) {
      ToastUtil.show('验证失败，请重试');
    } finally {
      isLoading.value = false;
      // 重置密码验证标记
      app.isVerifyingPassword = false;
    }
  }

  /// 显示新密码输入对话框
  void _showNewPasswordDialog() {
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final isDarkMode = Get.isDarkMode;

    showIOS26Dialog(
      context: Get.context!,
      title: '设置新密码',
      content: '密码至少需要6位字符',
      inputField: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.08)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: newPasswordController,
              obscureText: true,
              style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
              decoration: InputDecoration(
                hintText: '请输入新密码',
                hintStyle: TextStyle(
                  color: isDarkMode
                      ? Colors.white.withOpacity(0.4)
                      : Colors.black.withOpacity(0.3),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: isDarkMode
                  ? Colors.white.withOpacity(0.08)
                  : Colors.grey.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TextField(
              controller: confirmPasswordController,
              obscureText: true,
              style: TextStyle(color: isDarkMode ? Colors.white : Colors.black),
              decoration: InputDecoration(
                hintText: '请确认新密码',
                hintStyle: TextStyle(
                  color: isDarkMode
                      ? Colors.white.withOpacity(0.4)
                      : Colors.black.withOpacity(0.3),
                ),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
              ),
            ),
          ),
        ],
      ),
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '确认修改',
          isPrimary: true,
          onPressed: () async {
            final newPassword = newPasswordController.text;
            final confirmPassword = confirmPasswordController.text;

            if (newPassword.isEmpty || confirmPassword.isEmpty) {
              ToastUtil.show('请填写完整');
              return;
            }

            if (newPassword.length < 6) {
              ToastUtil.show('密码至少需要6位');
              return;
            }

            if (newPassword != confirmPassword) {
              ToastUtil.show('两次输入的密码不一致');
              return;
            }

            Get.back();
            await _updatePassword(newPassword);
          },
        ),
      ],
    );
  }

  /// 更新密码
  Future<void> _updatePassword(String newPassword) async {
    isLoading.value = true;

    try {
      await app.supabase.client.auth.updateUser(
        UserAttributes(password: newPassword),
      );

      ToastUtil.show('密码修改成功');

      // 提示用户需要重新登录
      showIOS26Dialog(
        context: Get.context!,
        title: '修改成功',
        content: '密码已修改，请使用新密码重新登录',
        actions: [
          iOS26DialogAction(
            label: '好的',
            isPrimary: true,
            onPressed: () {
              Get.back();
              app.signOut();
            },
          ),
        ],
      );
    } on AuthException catch (e) {
      ToastUtil.show(SupabaseErrorUtil.translate(e.message));
    } catch (e) {
      ToastUtil.show('修改失败，请重试');
    } finally {
      isLoading.value = false;
    }
  }
}
