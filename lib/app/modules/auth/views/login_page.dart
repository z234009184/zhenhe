import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:zhenhe/app/common/power_aware_lottie.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/auth_button.dart';

/// 登录页面
class LoginPage extends GetView<AuthController> {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 1024;
    final isTablet = size.width >= 600 && size.width < 1024;

    return AuthGlassPage(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: _buildResponsiveLayout(context, isDesktop, isTablet),
        ),
      ),
    );
  }

  Widget _buildResponsiveLayout(
    BuildContext context,
    bool isDesktop,
    bool isTablet,
  ) {
    if (isDesktop) {
      return Row(
        children: [
          Expanded(child: _buildBrandSection()),
          Container(
            width: 500,
            padding: const EdgeInsets.all(48),
            child: _buildLoginContent(context),
          ),
        ],
      );
    } else if (isTablet) {
      return Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          padding: const EdgeInsets.all(24),
          child: _buildLoginContent(context),
        ),
      );
    } else {
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: _buildLoginForm(context),
      );
    }
  }

  /// 构建登录内容区域（包含切换按钮和表单/二维码）
  Widget _buildLoginContent(BuildContext context) {
    return Obx(() {
      final isQrMode = controller.loginMode.value == 'qrcode';

      return Column(
        children: [
          // 切换按钮
          _buildModeToggleButton(isQrMode),
          const SizedBox(height: 24),

          // 根据模式显示不同内容
          Expanded(
            child: isQrMode
                ? _buildQrLoginSection()
                : SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    child: _buildLoginForm(context),
                  ),
          ),
        ],
      );
    });
  }

  /// 构建模式切换按钮
  Widget _buildModeToggleButton(bool isQrMode) {
    return AppGlassSegmentedControl(
      labels: const ['账号登录', '扫码登录'],
      selectedIndex: isQrMode ? 1 : 0,
      onSelected: (index) {
        if ((index == 1) != isQrMode) controller.toggleLoginMode();
      },
    );
  }

  Widget _buildBrandSection() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppColors.primaryGradient,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildWelcomeLottie(size: 160),
            const SizedBox(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset('assets/images/ear_left.png', width: 30),
                Text(
                  '🐣',
                  style: AppTextStyle.displayLarge.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Image.asset('assets/images/ear_right.png', width: 30),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'It’s okay to start over.',
              style: AppTextStyle.headlineSmall.copyWith(
                color: AppColors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          _buildLoginTitle(),
          const SizedBox(height: 8),
          Text(
            '登录您的账号继续使用',
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),

          // 邮箱输入框
          Obx(
            () => AuthTextField(
              controller: controller.loginEmailController,
              label: '邮箱地址',
              hint: '请输入您的邮箱',
              keyboardType: TextInputType.emailAddress,
              focusNode: controller.loginEmailFocus,
              prefixIcon: Icon(
                Icons.email_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              errorText: controller.loginEmailError.value,
              onChanged: (_) => controller.loginEmailError.value = null,
              onSubmitted: () => controller.loginPasswordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: 20),

          // 密码输入框
          Obx(
            () => AuthTextField(
              controller: controller.loginPasswordController,
              label: '密码',
              hint: '请输入您的密码',
              obscureText: !controller.isPasswordVisible.value,
              focusNode: controller.loginPasswordFocus,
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
              errorText: controller.loginPasswordError.value,
              onChanged: (_) => controller.loginPasswordError.value = null,
              onSubmitted: controller.login,
            ),
          ),
          const SizedBox(height: 16),

          // 记住我和忘记密码
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Obx(
                    () => Checkbox(
                      value: controller.rememberMe.value,
                      onChanged: (value) =>
                          controller.rememberMe.value = value ?? false,
                      activeColor: AppColors.primary,
                    ),
                  ),
                  Text(
                    '记住我',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => Get.toNamed('/auth/forgot-password'),
                child: Text(
                  '忘记密码?',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // 登录按钮
          Obx(
            () => AuthButton(
              text: '登录',
              onPressed: controller.login,
              isLoading: controller.isLoginLoading.value,
            ),
          ),
          const SizedBox(height: 24),

          // 注册链接
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '还没有账号? ',
                style: AppTextStyle.bodyMedium.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              TextButton(
                onPressed: () => Get.toNamed('/auth/register'),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  minimumSize: const Size(0, 0),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '立即注册',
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

  Widget _buildLoginTitle() {
    final titleStyle = AppTextStyle.displaySmall.copyWith(
      color: AppColors.textPrimary,
      fontWeight: FontWeight.bold,
    );

    return Center(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildLoginLogo(size: 28),
          const SizedBox(width: 8),
          Text('欢迎回来', style: titleStyle),
          const SizedBox(width: 8),
          _buildWelcomeLottie(size: 96),
        ],
      ),
    );
  }

  Widget _buildLoginLogo({required double size}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(6),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.18),
        child: Image.asset('assets/images/logo_egg.png'),
      ),
    );
  }

  Widget _buildWelcomeLottie({required double size}) {
    return RepaintBoundary(
      child: PowerAwareLottie.asset(
        'assets/other/welcome.json',
        width: size,
        height: 50,
        fit: BoxFit.contain,
      ),
    );
  }

  /// 构建扫码登录区域（宽屏设备显示）
  Widget _buildQrLoginSection() {
    return Obx(() {
      final status = controller.qrLoginStatus.value;

      // 如果还未初始化，自动开始
      if (status == 'idle') {
        // 使用 post-frame callback 避免在 build 中调用
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (controller.qrLoginStatus.value == 'idle') {
            controller.scheduleQrLogin();
          }
        });
      }

      return Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 说明文字
              Text(
                '使用手机 App 扫描二维码快速登录',
                style: AppTextStyle.bodyLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 32),

              // 二维码区域
              _buildQrCodeWidget(status),

              const SizedBox(height: 32),

              // 状态提示和操作按钮
              _buildQrStatusAndActions(status),
            ],
          ),
        ),
      );
    });
  }

  /// 构建二维码组件
  Widget _buildQrCodeWidget(String status) {
    final token = controller.qrLoginToken.value;

    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 二维码
          if (token.isNotEmpty && status != 'expired')
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: Colors.white,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.circle,
                  color: AppColors.primary,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.circle,
                  color: Colors.black87,
                ),
              ),
            ),

          // 加载状态
          if (token.isEmpty || status == 'waiting' && token.isEmpty)
            CircularProgressIndicator(color: AppColors.primary),

          // 扫码中遮罩
          if (status == 'scanning')
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 40,
                    height: 40,
                    child: CircularProgressIndicator(
                      color: AppColors.primary,
                      strokeWidth: 3,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '正在登录...',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          // 成功状态
          if (status == 'success')
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.success,
                    size: 48,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '登录成功',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.success,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          // 过期状态
          if (status == 'expired')
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    color: AppColors.textSecondary,
                    size: 48,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '二维码已过期',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          // 错误状态
          if (status == 'error')
            Container(
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: AppColors.error,
                    size: 48,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '登录失败',
                    style: AppTextStyle.bodyMedium.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 构建状态提示和操作按钮
  Widget _buildQrStatusAndActions(String status) {
    // 等待扫码状态
    if (status == 'waiting') {
      return Obx(() {
        final countdown = controller.qrCountdown.value;
        final minutes = countdown ~/ 60;
        final seconds = countdown % 60;
        return Column(
          children: [
            Text(
              '请使用手机 App 扫码',
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} 后过期',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );
      });
    }

    // 扫码中状态
    if (status == 'scanning') {
      return Text(
        '正在验证登录信息...',
        style: AppTextStyle.bodyMedium.copyWith(color: AppColors.primary),
      );
    }

    // 成功状态
    if (status == 'success') {
      return Text(
        '即将进入应用...',
        style: AppTextStyle.bodyMedium.copyWith(color: AppColors.success),
      );
    }

    // 过期或错误状态 - 显示刷新按钮
    return Obx(() {
      final errorMessage = controller.qrLoginErrorMessage.value;
      final message = status == 'expired'
          ? '二维码已过期'
          : errorMessage.isNotEmpty
          ? errorMessage
          : '登录失败，请重试';

      return Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          AuthButton(
            text: '刷新二维码',
            width: 180,
            height: 44,
            onPressed: controller.refreshQrLogin,
          ),
        ],
      );
    });
  }
}
