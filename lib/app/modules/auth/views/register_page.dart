import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/auth_button.dart';
import '../widgets/password_strength_indicator.dart';

/// 注册页面
class RegisterPage extends GetView<AuthController> {
  const RegisterPage({super.key});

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
                leading: const Center(child: AppGlassBackButton()),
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
    final form = _buildRegisterForm(context);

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

  Widget _buildRegisterForm(BuildContext context) {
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
                  'assets/images/logo_egg.png',
                  width: 45,
                  height: 45,
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),

          // 标题
          Text(
            '创建账号',
            style: AppTextStyle.displaySmall.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '填写信息开始使用',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),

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
                color: AppColors.textSecondary,
                size: 20,
              ),
              errorText: controller.registerEmailError.value,
              onChanged: (_) => controller.registerEmailError.value = null,
              onSubmitted: () =>
                  controller.registerPasswordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: 20),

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
                color: AppColors.textSecondary,
                size: 20,
              ),
              suffixIcon: IconButton(
                tooltip: controller.isPasswordVisible.value ? '隐藏密码' : '显示密码',
                icon: Icon(
                  controller.isPasswordVisible.value
                      ? Icons.visibility_rounded
                      : Icons.visibility_off_rounded,
                  color: AppColors.textSecondary,
                  size: 20,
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
          const SizedBox(height: 12),

          // 密码强度指示器
          Obx(
            () => PasswordStrengthIndicator(
              password: controller.registerPasswordText.value,
            ),
          ),
          const SizedBox(height: 20),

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
                color: AppColors.textSecondary,
                size: 20,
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
              errorText: controller.registerConfirmPasswordError.value,
              onChanged: (_) =>
                  controller.registerConfirmPasswordError.value = null,
              onSubmitted: controller.register,
            ),
          ),
          const SizedBox(height: 32),

          // 注册按钮
          Obx(
            () => AuthButton(
              text: '注册',
              onPressed: controller.register,
              isLoading: controller.isRegisterLoading.value,
            ),
          ),
          const SizedBox(height: 24),

          // 登录链接
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '已有账号? ',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              TextButton(
                onPressed: () => Get.back(),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '立即登录',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
