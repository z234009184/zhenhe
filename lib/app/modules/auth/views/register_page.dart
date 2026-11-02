import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/auth_button.dart';
import '../widgets/password_strength_indicator.dart';

/// 注册页面
class RegisterPage extends GetView<AuthController> {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final padding = MediaQuery.sizeOf(context).width >= 600
        ? ZhSpace.pageWide
        : ZhSpace.pagePhone;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: ZhNavigationBar(),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
              child: _buildRegisterForm(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRegisterForm(BuildContext context) {
    final c = ZhColors.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          Image.asset('assets/images/app_logo.png', width: 56, height: 56),
          const SizedBox(height: ZhSpace.xl),

          // 标题
          Text(
            '创建账号',
            style: ZhTypography.display(
              c,
            ).copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: ZhSpace.sm),
          Text(
            '填写信息开始使用',
            style: ZhTypography.body(c).copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 邮箱
          Obx(
            () => AuthTextField(
              controller: controller.registerEmailController,
              label: '邮箱地址',
              hint: '请输入您的邮箱',
              keyboardType: TextInputType.emailAddress,
              focusNode: controller.registerEmailFocus,
              prefixIcon: Icon(
                Icons.email_rounded,
                color: c.textSecondary,
                size: ZhSpace.xl,
              ),
              errorText: controller.registerEmailError.value,
              onChanged: (_) => controller.registerEmailError.value = null,
              onSubmitted: () =>
                  controller.registerPasswordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 密码
          Obx(
            () => AuthTextField(
              controller: controller.registerPasswordController,
              label: '密码',
              hint: '请输入密码(至少6位)',
              obscureText: !controller.isPasswordVisible.value,
              focusNode: controller.registerPasswordFocus,
              prefixIcon: Icon(
                Icons.lock_rounded,
                color: c.textSecondary,
                size: ZhSpace.xl,
              ),
              suffixIcon: IconButton(
                tooltip: controller.isPasswordVisible.value ? '隐藏密码' : '显示密码',
                icon: Icon(
                  controller.isPasswordVisible.value
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: c.textSecondary,
                  size: ZhSpace.xl,
                ),
                onPressed: controller.togglePasswordVisibility,
              ),
              errorText: controller.registerPasswordError.value,
              onChanged: (value) {
                controller.registerPasswordError.value = null;
                controller.registerPasswordText.value = value;
              },
              onSubmitted: () =>
                  controller.registerConfirmPasswordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: ZhSpace.md),

          // 密码强度指示器
          Obx(
            () => PasswordStrengthIndicator(
              password: controller.registerPasswordText.value,
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 确认密码
          Obx(
            () => AuthTextField(
              controller: controller.registerConfirmPasswordController,
              label: '确认密码',
              hint: '请再次输入密码',
              obscureText: !controller.isConfirmPasswordVisible.value,
              focusNode: controller.registerConfirmPasswordFocus,
              prefixIcon: Icon(
                Icons.lock_rounded,
                color: c.textSecondary,
                size: ZhSpace.xl,
              ),
              suffixIcon: IconButton(
                tooltip: controller.isConfirmPasswordVisible.value
                    ? '隐藏确认密码'
                    : '显示确认密码',
                icon: Icon(
                  controller.isConfirmPasswordVisible.value
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: c.textSecondary,
                  size: ZhSpace.xl,
                ),
                onPressed: controller.toggleConfirmPasswordVisibility,
              ),
              errorText: controller.registerConfirmPasswordError.value,
              onChanged: (_) =>
                  controller.registerConfirmPasswordError.value = null,
              onSubmitted: () =>
                  controller.registerInviteCodeFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 邀请码
          Obx(
            () => AuthTextField(
              controller: controller.registerInviteCodeController,
              focusNode: controller.registerInviteCodeFocus,
              label: '邀请码（选填）',
              hint: '填写好友的邀请码',
              errorText: controller.registerInviteCodeError.value,
              onSubmitted: controller.register,
            ),
          ),
          const SizedBox(height: ZhSpace.xxl),

          // 注册按钮
          Obx(
            () => AuthButton(
              text: '注册',
              onPressed: controller.register,
              isLoading: controller.isRegisterLoading.value,
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 登录链接
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '已有账号? ',
                style: ZhTypography.body(c).copyWith(color: c.textSecondary),
              ),
              TextButton(
                onPressed: () => Get.back(),
                child: Text(
                  '立即登录',
                  style: ZhTypography.body(
                    c,
                  ).copyWith(color: c.brand, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
