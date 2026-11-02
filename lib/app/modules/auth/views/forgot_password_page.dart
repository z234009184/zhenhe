import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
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
    final c = ZhColors.of(context);
    final padding = MediaQuery.sizeOf(context).width >= 600
        ? ZhSpace.pageWide
        : ZhSpace.pagePhone;
    return Scaffold(
      backgroundColor: c.bg,
      appBar: ZhNavigationBar(
        onBack: () {
          if (controller.forgotPasswordStep.value == 2) {
            controller.backToEmailStep();
          } else {
            Get.back<void>();
          }
        },
      ),
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(padding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
              child: _buildForgotPasswordForm(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildForgotPasswordForm(BuildContext context) {
    final c = ZhColors.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        children: [
          Image.asset('assets/images/app_logo.png', width: 56, height: 56),
          const SizedBox(height: ZhSpace.xl),

          // 标题
          Text(
            '重置密码',
            style: ZhTypography.display(
              c,
            ).copyWith(color: c.textPrimary, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: ZhSpace.sm),
          Text(
            '通过验证码重置您的密码',
            style: ZhTypography.body(c).copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: ZhSpace.lg),

          // 步骤指示器
          Obx(
            () => StepIndicator(
              currentStep: controller.forgotPasswordStep.value,
              totalSteps: 2,
              stepLabels: const ['输入邮箱', '重置密码'],
            ),
          ),
          const SizedBox(height: ZhSpace.xxl),

          // 根据步骤显示不同内容
          Obx(
            () => AnimatedSwitcher(
              duration: ZhMotion.normal,
              switchInCurve: ZhMotion.curve,
              switchOutCurve: ZhMotion.curve,
              child: controller.forgotPasswordStep.value == 1
                  ? _buildEmailStep(context)
                  : _buildOTPAndPasswordStep(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmailStep(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      key: const ValueKey('email_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 说明文字
        Container(
          padding: const EdgeInsets.all(ZhSpace.lg),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(ZhRadius.card),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline, color: c.brand, size: ZhSpace.xl),
              const SizedBox(width: ZhSpace.md),
              Expanded(
                child: Text(
                  '我们将向您的邮箱发送一个6位验证码',
                  style: ZhTypography.body(c).copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZhSpace.xl),

        // 邮箱输入框
        Obx(
          () => AuthTextField(
            controller: controller.forgotEmailController,
            label: '邮箱地址',
            hint: '请输入您的邮箱',
            keyboardType: TextInputType.emailAddress,
            prefixIcon: Icon(
              Icons.email_rounded,
              color: c.textSecondary,
              size: ZhSpace.xl,
            ),
            errorText: controller.forgotEmailError.value,
            onChanged: (_) => controller.forgotEmailError.value = null,
            onSubmitted: controller.sendOTP,
          ),
        ),
        const SizedBox(height: ZhSpace.xxl),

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

  Widget _buildOTPAndPasswordStep(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      key: const ValueKey('otp_step'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 邮箱提示
        Container(
          padding: const EdgeInsets.all(ZhSpace.lg),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(ZhRadius.card),
          ),
          child: Row(
            children: [
              Icon(
                Icons.mark_email_read_outlined,
                color: c.success,
                size: ZhSpace.xl,
              ),
              const SizedBox(width: ZhSpace.md),
              Expanded(
                child: Text(
                  '验证码已发送到 ${controller.forgotEmailController.text}',
                  style: ZhTypography.body(c),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ZhSpace.xl),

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
              color: c.textSecondary,
              size: ZhSpace.xl,
            ),
            errorText: controller.otpError.value,
            onChanged: (_) => controller.otpError.value = null,
          ),
        ),
        const SizedBox(height: ZhSpace.md),

        // 重新发送
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: ZhSpace.sm,
          children: [
            Obx(() {
              final countdown = controller.otpCountdown.value;
              return Text(
                countdown > 0 ? '$countdown 秒后可重新发送' : '没收到验证码?',
                style: ZhTypography.caption(c).copyWith(color: c.textSecondary),
              );
            }),
            Obx(
              () => TextButton(
                onPressed: controller.otpCountdown.value > 0
                    ? null
                    : controller.resendOTP,
                child: Text(
                  '重新发送',
                  style: ZhTypography.body(c).copyWith(
                    color: controller.otpCountdown.value > 0
                        ? c.textSecondary
                        : c.brand,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: ZhSpace.xl),

        // 新密码
        Obx(
          () => AuthTextField(
            controller: controller.newPasswordController,
            label: '新密码',
            hint: '请输入新密码(至少6位)',
            obscureText: !controller.isPasswordVisible.value,
            prefixIcon: Icon(Icons.lock_outline, color: c.textSecondary),
            suffixIcon: IconButton(
              tooltip: controller.isPasswordVisible.value ? '隐藏新密码' : '显示新密码',
              icon: Icon(
                controller.isPasswordVisible.value
                    ? Icons.visibility_rounded
                    : Icons.visibility_off_rounded,
                color: c.textSecondary,
                size: ZhSpace.xl,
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
        const SizedBox(height: ZhSpace.md),

        // 密码强度
        Obx(
          () => PasswordStrengthIndicator(
            password: controller.forgotPasswordText.value,
          ),
        ),
        const SizedBox(height: ZhSpace.xl),

        // 确认新密码
        Obx(
          () => AuthTextField(
            controller: controller.confirmNewPasswordController,
            label: '确认新密码',
            hint: '请再次输入新密码',
            obscureText: !controller.isConfirmPasswordVisible.value,
            prefixIcon: Icon(Icons.lock_outline, color: c.textSecondary),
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
            onSubmitted: controller.verifyOTPAndResetPassword,
          ),
        ),
        const SizedBox(height: ZhSpace.xxl),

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
