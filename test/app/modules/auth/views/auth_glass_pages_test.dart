import 'package:zhenhe/app/modules/auth/controllers/auth_controller.dart';
import 'package:zhenhe/app/modules/auth/views/forgot_password_page.dart';
import 'package:zhenhe/app/modules/auth/views/login_page.dart';
import 'package:zhenhe/app/modules/auth/views/register_page.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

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

    final segments = tester.getRect(
      find.byWidgetPredicate((w) => w is ZhSegmented),
    );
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

  /// 认证二级页面在 App 中由登录页压入，按同样方式打开才有返回按钮。
  Future<void> pushPage(WidgetTester tester, Widget page) async {
    await tester.pumpWidget(
      GetMaterialApp(
        // 用 Navigator 而非 Get.to，避免 GetX 全局路由在用例间残留。
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: (_) => page)),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
  }

  testWidgets('注册页面保留三项输入与返回操作', (tester) async {
    await pushPage(tester, const RegisterPage());

    expect(find.text('创建账号'), findsOneWidget);
    expect(find.text('邮箱地址'), findsOneWidget);
    expect(find.text('确认密码'), findsOneWidget);
    expect(find.byType(ZhNavigationBar), findsOneWidget);
    expect(find.byTooltip('返回'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final entry in {
    '注册': const RegisterPage(),
    '找回密码': const ForgotPasswordPage(),
  }.entries) {
    testWidgets('${entry.key}页使用 64 高 ZhNavigationBar', (tester) async {
      await pushPage(tester, entry.value);
      expect(tester.getSize(find.byType(ZhNavigationBar)).height, 64);
      expect(find.byTooltip('返回'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('登录页品牌区为 logo 与欢迎语，无 Lottie 与旧装饰', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const GetMaterialApp(home: LoginPage()));
    await tester.pump();
    expect(
      find.byWidgetPredicate(
        (w) => w.runtimeType.toString().contains('Lottie'),
      ),
      findsNothing,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('app_logo'),
      ),
      findsOneWidget,
    );
    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.text('登录您的账号继续使用'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('${brightness.name} 登录页背景为 bg，320 宽 2 倍字体无溢出', (tester) async {
      final original = ThemeManager.currentBrightness.value;
      addTearDown(() => ThemeManager.currentBrightness.value = original);
      ThemeManager.currentBrightness.value = brightness;
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final colors = brightness == Brightness.dark
          ? ZhColors.dark
          : ZhColors.light;
      for (final page in [
        const LoginPage(),
        const RegisterPage(),
        const ForgotPasswordPage(),
      ]) {
        await tester.pumpWidget(
          GetMaterialApp(
            theme: ThemeData(brightness: brightness, extensions: [colors]),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: page,
          ),
        );
        await tester.pump();
        expect(
          tester.widget<Scaffold>(find.byType(Scaffold).first).backgroundColor,
          colors.bg,
          reason: '$page',
        );
        expect(tester.takeException(), isNull, reason: '$page');
      }
    });
  }

  testWidgets('找回密码第二步可通过返回按钮回到邮箱步骤', (tester) async {
    final controller = Get.find<AuthController>();
    controller.forgotPasswordStep.value = 2;
    controller.forgotEmailController.text = 'test@example.com';
    await tester.pumpWidget(const GetMaterialApp(home: ForgotPasswordPage()));
    await tester.pump();

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(controller.forgotPasswordStep.value, 1);
    expect(find.text('发送验证码'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
