import 'package:zhenhe/app/modules/auth/controllers/auth_controller.dart';
import 'package:zhenhe/app/modules/auth/views/forgot_password_page.dart';
import 'package:zhenhe/app/modules/auth/views/login_page.dart';
import 'package:zhenhe/app/modules/auth/views/register_page.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

class _AuthControllerWithoutStorage extends AuthController {
  @override
  // 测试不读取真实用户存储。
  // ignore: must_call_super
  void onInit() {}

  @override
  void scheduleQrLogin() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => Get.put<AuthController>(_AuthControllerWithoutStorage()));
  tearDown(Get.reset);

  testWidgets('窄屏登录表单显示输入与主操作，无布局异常', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const GetMaterialApp(home: LoginPage()));
    await tester.pump();

    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.text('邮箱地址'), findsOneWidget);
    expect(find.text('密码'), findsOneWidget);
    expect(find.text('登录'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏登录可切换扫码及账号模式', (tester) async {
    tester.view.physicalSize = const Size(1200, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final controller = Get.find<AuthController>();
    controller.qrLoginStatus.value = 'expired';
    await tester.pumpWidget(const GetMaterialApp(home: LoginPage()));
    await tester.pump();

    final segments = tester.getRect(find.byType(AppGlassSegmentedControl));
    await tester.tapAt(
      Offset(segments.left + segments.width * 0.75, segments.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.loginMode.value, 'qrcode');
    expect(find.text('使用手机 App 扫描二维码快速登录'), findsOneWidget);

    await tester.tapAt(
      Offset(segments.left + segments.width * 0.25, segments.center.dy),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(controller.loginMode.value, 'password');
    expect(find.text('邮箱地址'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('注册页面保留三项输入与返回操作', (tester) async {
    await tester.pumpWidget(const GetMaterialApp(home: RegisterPage()));
    await tester.pump();

    expect(find.text('创建账号'), findsOneWidget);
    expect(find.text('邮箱地址'), findsOneWidget);
    expect(find.text('确认密码'), findsOneWidget);
    expect(find.byType(AppGlassBackButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('认证页导航栏为返回按钮的按压膨胀留出空间', (tester) async {
    for (final page in [const RegisterPage(), const ForgotPasswordPage()]) {
      await tester.pumpWidget(GetMaterialApp(home: page));
      await tester.pump();

      final bar = tester.getRect(find.byType(AppBar));
      final button = tester.getRect(find.byType(AppGlassBackButton));
      expect(button.height, 44);
      expect(button.top - bar.top, greaterThanOrEqualTo(9));
      expect(bar.bottom - button.bottom, greaterThanOrEqualTo(9));

      final glassButton = tester.widget<GlassButton>(
        find.descendant(
          of: find.byType(AppGlassBackButton),
          matching: find.byType(GlassButton),
        ),
      );
      expect(glassButton.useOwnLayer, isTrue);
      final gesture = await tester.startGesture(button.center);
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.takeException(), isNull);
      await gesture.cancel();
      await tester.pump(const Duration(milliseconds: 200));
    }
  });

  testWidgets('找回密码第二步可通过返回按钮回到邮箱步骤', (tester) async {
    final controller = Get.find<AuthController>();
    controller.forgotPasswordStep.value = 2;
    controller.forgotEmailController.text = 'test@example.com';
    await tester.pumpWidget(const GetMaterialApp(home: ForgotPasswordPage()));
    await tester.pump();

    await tester.tap(find.byType(AppGlassBackButton));
    await tester.pumpAndSettle();
    expect(controller.forgotPasswordStep.value, 1);
    expect(find.text('发送验证码'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
