import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/auth_button.dart';
import '../widgets/step_indicator.dart';
import '../widgets/password_strength_indicator.dart';

/// 忘记密码页面
class ForgotPasswordPage extends GetView<AuthController> {
  const ForgotPasswordPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 1024;
    final isTablet = size.width >= 600 && size.width < 1024;

    return AuthGlassPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(
            children: [
              AppBar(
                backgroundColor: Colors.transparent,
                elevation: 0,
                toolbarHeight: 72,
                leadingWidth: 72,
                leading: Center(
                  child: AppGlassBackButton(
                    onTap: () {
                      if (controller.forgotPasswordStep.value == 2) {
                        controller.backToEmailStep();
                      } else {
                        Get.back();
                      }
                    },
                  ),
                ),
              ),
              Expanded(
                child: _buildResponsiveLayout(context, isDesktop, isTablet),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResponsiveLayout(
    BuildContext context,
    bool isDesktop,
    bool isTablet,
  ) {
    final form = _buildForgotPasswordForm(context);

    if (isDesktop || isTablet) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          child: form,
        ),
      );
    } else {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: form,
      );
    }
  }

  Widget _buildForgotPasswordForm(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          // LOGO
          Center(
            child: Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.2),
                    blurRadius: 15,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  width: 45,
                  height: 45,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 标题
          Text(
            '重置密码',
            style: AppTextStyle.displaySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '通过验证码重置您的密码',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 15),

          // 步骤指示器
          Obx(
            () => StepIndicator(
              currentStep: controller.forgotPasswordStep.value,
              totalSteps: 2,
              stepLabels: const ['输入邮箱', '重置密码'],
            ),
          ),
          const SizedBox(height: 40),

          // 根据步骤显示不同内容
          Obx(
            () => AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, animation) {
                return SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(1.0, 0.0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: FadeTransition(opacity: animation, child: child),
                );
              },
              child: controller.forgotPasswordStep.value == 1
                  ? _buildEmailStep()
                  : _buildOTPAndPasswordStep(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep() {
    return Column(
      key: const ValueKey('email_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 说明文字
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: AppColors.primary, size: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '我们将向您的邮箱发送一个6位验证码',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 邮箱输入框
        Obx(
          () => AuthTextField(
            controller: controller.forgotEmailController,
            label: '邮箱地址',
            hint: '请输入您的邮箱',
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icon(
              Icons.email_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            errorText: controller.forgotEmailError.value,
            onChanged: (_) => controller.forgotEmailError.value = null,
            onSubmitted: controller.sendOTP,
          ),
        ),
        const SizedBox(height: 32),

        // 发送验证码按钮
        Obx(
          () => AuthButton(
            text: '发送验证码',
            onPressed: controller.sendOTP,
            isLoading: controller.isForgotPasswordLoading.value,
          ),
        ),
      ],
    );
  }

  Widget _buildOTPAndPasswordStep() {
    return Column(
      key: const ValueKey('otp_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 邮箱提示
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.success.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Icon(
                Icons.mark_email_read_outlined,
                color: AppColors.success,
                size: 20,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Obx(
                  () => Text(
                    '验证码已发送到 ${controller.forgotEmailController.text}',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),

        // 验证码输入框
        Obx(
          () => AuthTextField(
            controller: controller.otpController,
            label: '验证码',
            hint: '请输入6位验证码',
            keyboardType: TextInputType.number,
            maxLines: 1,
            prefixIcon: Icon(
              Icons.vpn_key_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
            errorText: controller.otpError.value,
            onChanged: (_) => controller.otpError.value = null,
          ),
        ),
        const SizedBox(height: 12),

        // 重新发送
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Obx(() {
              final countdown = controller.otpCountdown.value;
              return Text(
                countdown > 0 ? '$countdown 秒后可重新发送' : '没收到验证码?',
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              );
            }),
            Obx(
              () => TextButton(
                onPressed: controller.otpCountdown.value > 0
                    ? null
                    : controller.resendOTP,
                child: Text(
                  '重新发送',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: controller.otpCountdown.value > 0
                        ? AppColors.textSecondary
                        : AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),

        // 新密码
        Obx(
          () => AuthTextField(
            controller: controller.newPasswordController,
            label: '新密码',
            hint: '请输入新密码(至少6位)',
            obscureText: !controller.isPasswordVisible.value,
            prefixIcon: Icon(
              Icons.lock_outline,
              color: AppColors.textSecondary,
            ),
            suffixIcon: IconButton(
              tooltip: controller.isPasswordVisible.value ? '隐藏新密码' : '显示新密码',
              icon: Icon(
                controller.isPasswordVisible.value
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              onPressed: controller.togglePasswordVisibility,
            ),
            errorText: controller.newPasswordError.value,
            onChanged: (value) {
              controller.newPasswordError.value = null;
              controller.forgotPasswordText.value = value;
            },
          ),
        ),
        const SizedBox(height: 12),

        // 密码强度
        Obx(
          () => PasswordStrengthIndicator(
            password: controller.forgotPasswordText.value,
          ),
        ),
        const SizedBox(height: 20),

        // 确认新密码
        Obx(
          () => AuthTextField(
            controller: controller.confirmNewPasswordController,
            label: '确认新密码',
            hint: '请再次输入新密码',
            obscureText: !controller.isConfirmPasswordVisible.value,
            prefixIcon: Icon(
              Icons.lock_outline,
              color: AppColors.textSecondary,
            ),
            suffixIcon: IconButton(
              tooltip: controller.isConfirmPasswordVisible.value
                  ? '隐藏确认密码'
                  : '显示确认密码',
              icon: Icon(
                controller.isConfirmPasswordVisible.value
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              onPressed: controller.toggleConfirmPasswordVisibility,
            ),
            onSubmitted: controller.verifyOTPAndResetPassword,
          ),
        ),
        const SizedBox(height: 32),

        // 重置密码按钮
        Obx(
          () => AuthButton(
            text: '重置密码',
            onPressed: controller.verifyOTPAndResetPassword,
            isLoading: controller.isForgotPasswordLoading.value,
          ),
        ),
      ],
    );
  }
}
