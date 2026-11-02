import 'package:zhenhe/app/modules/auth/widgets/auth_button.dart';
import 'package:zhenhe/app/modules/auth/widgets/auth_text_field.dart';
import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('主按钮禁用时不提交，启用后可点击', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: AuthButton(
                text: '登录',
                isLoading: true,
                onPressed: () => taps++,
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(ZhButton), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.tap(find.byType(AuthButton), warnIfMissed: false);
    expect(taps, 0);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: 280,
              child: AuthButton(text: '登录', onPressed: () => taps++),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('登录'));
    expect(taps, 1);
  });

  testWidgets('输入错误和提交动作保留', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    var submitted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AuthTextField(
            controller: controller,
            label: '邮箱地址',
            hint: '请输入邮箱',
            errorText: '邮箱格式错误',
            onSubmitted: () => submitted = true,
          ),
        ),
      ),
    );

    expect(find.text('邮箱格式错误'), findsOneWidget);
    expect(find.byType(ZhTextField), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'test@example.com');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    expect(controller.text, 'test@example.com');
    expect(submitted, isTrue);
  });
}
