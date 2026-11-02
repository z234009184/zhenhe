import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/modules/auth/controllers/auth_controller.dart';
import 'package:zhenhe/app/modules/auth/views/register_page.dart';

/// 任务 3.1 验收：注册页选填邀请码，校验后随注册请求提交。
class _TestAuthController extends AuthController {
  _TestAuthController({super.inviteCodeChecker});

  @override
  // 测试不读取真实用户存储。
  // ignore: must_call_super
  void onInit() {}

  @override
  void scheduleQrLogin() {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late List<String> checked;
  late bool throwOnCheck;

  _TestAuthController build() => _TestAuthController(
    inviteCodeChecker: (code) async {
      checked.add(code);
      if (throwOnCheck) throw Exception('网络错误');
      return code == 'AB23CD';
    },
  );

  setUp(() {
    Get.testMode = true;
    checked = [];
    throwOnCheck = false;
  });

  tearDown(Get.reset);

  test('留空视为通过，不调用校验，注册数据为空', () async {
    final c = build();
    expect(await c.validateRegisterInviteCode(), isTrue);
    expect(checked, isEmpty);
    expect(c.registerInviteCodeError.value, isNull);
    expect(c.registerSignUpData, isNull);
  });

  test('有效邀请码：规范化后校验，并写入注册数据', () async {
    final c = build();
    c.registerInviteCodeController.text = ' ab23cd ';
    expect(await c.validateRegisterInviteCode(), isTrue);
    expect(checked, ['AB23CD']);
    expect(c.registerInviteCodeError.value, isNull);
    expect(c.registerSignUpData, {'invite_code': 'AB23CD'});
  });

  test('无效邀请码：提示且返回 false，清空后可继续', () async {
    final c = build();
    c.registerInviteCodeController.text = 'ZZZZZZ';
    expect(await c.validateRegisterInviteCode(), isFalse);
    expect(c.registerInviteCodeError.value, '邀请码无效');

    c.registerInviteCodeController.clear();
    expect(await c.validateRegisterInviteCode(), isTrue);
    expect(c.registerInviteCodeError.value, isNull);
    expect(c.registerSignUpData, isNull);
  });

  test('校验接口异常：提示稍后重试且返回 false', () async {
    throwOnCheck = true;
    final c = build();
    c.registerInviteCodeController.text = 'AB23CD';
    expect(await c.validateRegisterInviteCode(), isFalse);
    expect(c.registerInviteCodeError.value, '邀请码校验失败，请稍后重试');
  });

  testWidgets('注册页显示选填邀请码，失焦后提示无效', (tester) async {
    final c = build();
    Get.put<AuthController>(c);
    await tester.pumpWidget(
      GetMaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const RegisterPage()),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();

    expect(find.text('邀请码（选填）'), findsOneWidget);
    final inviteField = find.byWidgetPredicate(
      (w) => w is TextField && w.controller == c.registerInviteCodeController,
    );
    expect(inviteField, findsOneWidget);
    await tester.ensureVisible(inviteField);
    await tester.tap(inviteField);
    await tester.enterText(inviteField, 'zzzzzz');
    // 失去焦点触发校验
    c.registerInviteCodeFocus.unfocus();
    await tester.pumpAndSettle();
    expect(checked, ['ZZZZZZ']);
    expect(find.text('邀请码无效'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
