import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import '../controllers/auth_controller.dart';
import '../widgets/auth_text_field.dart';
import '../widgets/auth_button.dart';

/// 登录页面
class LoginPage extends GetView<AuthController> {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 1024;
    final content = Center(
      child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.all(
          width >= 600 ? ZhSpace.pageWide : ZhSpace.pagePhone,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!isDesktop) ...[
                _buildBrandSection(context),
                const SizedBox(height: ZhSpace.xl),
              ],
              if (width >= 600)
                Obx(() {
                  final mode = controller.loginMode.value;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: ZhSegmented<String>(
                          segments: const [
                            ('password', '账号登录'),
                            ('qrcode', '扫码登录'),
                          ],
                          selected: mode,
                          onChanged: (value) {
                            if (value != mode) controller.toggleLoginMode();
                          },
                        ),
                      ),
                      const SizedBox(height: ZhSpace.xl),
                      mode == 'qrcode'
                          ? _buildQrLoginSection(context)
                          : _buildLoginForm(context),
                    ],
                  );
                })
              else
                _buildLoginForm(context),
            ],
          ),
        ),
      ),
    );
    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: isDesktop
            ? Row(
                children: [
                  Expanded(
                    child: ColoredBox(
                      color: c.surface,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(ZhSpace.pageWide),
                          child: _buildBrandSection(context),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
      ),
    );
  }

  Widget _buildBrandSection(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/images/app_logo.png', width: 56, height: 56),
        const SizedBox(height: ZhSpace.xl),
        Text(
          '欢迎回来',
          style: ZhTypography.display(c),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: ZhSpace.sm),
        Text(
          '登录您的账号继续使用',
          style: ZhTypography.callout(c),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildLoginForm(BuildContext context) {
    final c = ZhColors.of(context);
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
                color: c.textSecondary,
                size: ZhSpace.xl,
              ),
              errorText: controller.loginEmailError.value,
              onChanged: (_) => controller.loginEmailError.value = null,
              onSubmitted: () => controller.loginPasswordFocus.requestFocus(),
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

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
              errorText: controller.loginPasswordError.value,
              onChanged: (_) => controller.loginPasswordError.value = null,
              onSubmitted: controller.login,
            ),
          ),
          const SizedBox(height: ZhSpace.lg),

          // 记住我和忘记密码
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Obx(
                    () => Checkbox(
                      value: controller.rememberMe.value,
                      onChanged: (value) =>
                          controller.rememberMe.value = value ?? false,
                      activeColor: c.brand,
                      checkColor: c.onBrand,
                    ),
                  ),
                  Text(
                    '记住我',
                    style: ZhTypography.body(c).copyWith(color: c.textPrimary),
                  ),
                ],
              ),
              TextButton(
                onPressed: () => Get.toNamed('/auth/forgot-password'),
                child: Text(
                  '忘记密码?',
                  style: ZhTypography.body(
                    c,
                  ).copyWith(color: c.brand, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: ZhSpace.xxl),

          // 登录按钮
          Obx(
            () => AuthButton(
              text: '登录',
              onPressed: controller.login,
              isLoading: controller.isLoginLoading.value,
            ),
          ),
          const SizedBox(height: ZhSpace.xl),

          // 注册链接
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '还没有账号? ',
                style: ZhTypography.body(c).copyWith(color: c.textSecondary),
              ),
              TextButton(
                onPressed: () => Get.toNamed('/auth/register'),
                child: Text(
                  '立即注册',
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

  /// 构建扫码登录区域（宽屏设备显示）
  Widget _buildQrLoginSection(BuildContext context) {
    final c = ZhColors.of(context);
    return Obx(() {
      final status = controller.qrLoginStatus.value;

      // 如果还未初始化，自动开始
      if (status == 'idle') {
        // 使用 post-frame callback 避免在 build 中调用
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!controller.isClosed &&
              controller.loginMode.value == 'qrcode' &&
              controller.qrLoginStatus.value == 'idle') {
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
                style: ZhTypography.body(c).copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: ZhSpace.xxl),

              // 二维码区域
              _buildQrCodeWidget(context, status),

              const SizedBox(height: ZhSpace.xxl),

              // 状态提示和操作按钮
              _buildQrStatusAndActions(context, status),
            ],
          ),
        ),
      );
    });
  }

  /// 构建二维码组件
  Widget _buildQrCodeWidget(BuildContext context, String status) {
    // 扫码区域固定使用浅色令牌，确保二维码白底和状态文字对比度。
    const c = ZhColors.light;
    final token = controller.qrLoginToken.value;

    return Container(
      width: 240,
      height: 240,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(ZhRadius.sheet),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 二维码
          if (token.isNotEmpty && status != 'expired')
            ClipRRect(
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
              child: QrImageView(
                data: token,
                version: QrVersions.auto,
                size: 220,
                backgroundColor: c.surface,
                eyeStyle: QrEyeStyle(
                  eyeShape: QrEyeShape.circle,
                  color: c.brand,
                ),
                dataModuleStyle: QrDataModuleStyle(
                  dataModuleShape: QrDataModuleShape.circle,
                  color: c.textPrimary,
                ),
              ),
            ),

          // 加载状态
          if (token.isEmpty || status == 'waiting' && token.isEmpty)
            CircularProgressIndicator(color: c.brand),

          // 扫码中遮罩
          if (status == 'scanning')
            Container(
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.9),
                borderRadius: BorderRadius.circular(ZhRadius.sheet),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: ZhSpace.xxl,
                    height: ZhSpace.xxl,
                    child: CircularProgressIndicator(
                      color: c.brand,
                      strokeWidth: 3,
                    ),
                  ),
                  const SizedBox(height: ZhSpace.md),
                  Text(
                    '正在登录...',
                    style: ZhTypography.body(
                      c,
                    ).copyWith(color: c.brand, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

          // 成功状态
          if (status == 'success')
            Container(
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(ZhRadius.sheet),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: c.success,
                    size: ZhSize.button,
                  ),
                  const SizedBox(height: ZhSpace.sm),
                  Text(
                    '登录成功',
                    style: ZhTypography.body(
                      c,
                    ).copyWith(color: c.success, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),

          // 过期状态
          if (status == 'expired')
            Container(
              decoration: BoxDecoration(
                color: c.surface.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(ZhRadius.sheet),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.refresh_rounded,
                    color: c.textSecondary,
                    size: ZhSize.button,
                  ),
                  const SizedBox(height: ZhSpace.sm),
                  Text(
                    '二维码已过期',
                    style: ZhTypography.body(c).copyWith(
                      color: c.textSecondary,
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
                color: c.surface.withValues(alpha: 0.95),
                borderRadius: BorderRadius.circular(ZhRadius.sheet),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    color: c.error,
                    size: ZhSize.button,
                  ),
                  const SizedBox(height: ZhSpace.sm),
                  Text(
                    '登录失败',
                    style: ZhTypography.body(
                      c,
                    ).copyWith(color: c.error, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  /// 构建状态提示和操作按钮
  Widget _buildQrStatusAndActions(BuildContext context, String status) {
    final c = ZhColors.of(context);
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
              style: ZhTypography.body(c).copyWith(color: c.textPrimary),
            ),
            const SizedBox(height: ZhSpace.xs),
            Text(
              '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')} 后过期',
              style: ZhTypography.caption(c).copyWith(color: c.textSecondary),
            ),
          ],
        );
      });
    }

    // 扫码中状态
    if (status == 'scanning') {
      return Text(
        '正在验证登录信息...',
        style: ZhTypography.body(c).copyWith(color: c.brand),
      );
    }

    // 成功状态
    if (status == 'success') {
      return Text(
        '即将进入应用...',
        style: ZhTypography.body(c).copyWith(color: c.success),
      );
    }

    if (status == 'idle') return const SizedBox.shrink();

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
            style: ZhTypography.body(c).copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: ZhSpace.md),
          AuthButton(
            text: '刷新二维码',
            width: 180,
            height: ZhSize.minTap,
            onPressed: controller.refreshQrLogin,
          ),
        ],
      );
    });
  }
}
