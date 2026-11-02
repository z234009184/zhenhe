import 'package:zhenhe/app/common/ios26_dialog.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/components/zh_nav_action.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/glass/app_glass_navigation_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('共用标题栏可返回上一页', (tester) async {
    await tester.pumpWidget(
      GetMaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => Get.to(
                () => const AppGlassNavigationScaffold(
                  title: '隐私与安全',
                  backgroundColor: Colors.black,
                  body: Center(child: Text('内容')),
                ),
              ),
              child: const Text('打开'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('打开'));
    await tester.pumpAndSettle();
    expect(find.text('隐私与安全'), findsOneWidget);
    expect(find.text('内容'), findsOneWidget);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('打开'), findsOneWidget);
  });

  testWidgets('共用标题栏外壳使用 64 高 ZhNavigationBar 与图标操作', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      GetMaterialApp(
        home: AppGlassNavigationScaffold(
          title: '缓存管理',
          backgroundColor: Colors.black,
          trailingAction: ZhNavAction(
            icon: Icons.delete_outline,
            label: '清空',
            onPressed: () => tapped++,
          ),
          body: const Center(child: Text('内容')),
        ),
      ),
    );
    expect(find.byType(ZhNavigationBar), findsOneWidget);
    expect(tester.getSize(find.byType(ZhNavigationBar)).height, 64);
    expect(find.byType(AppBar), findsNothing);
    expect(
      find.widgetWithIcon(ZhIconButton, Icons.delete_outline),
      findsOneWidget,
    );
    expect(find.byTooltip('清空'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.delete_outline));
    expect(tapped, 1);
  });

  testWidgets('共用确认弹层保持取消与确认结果', (tester) async {
    BuildContext? hostContext;
    await tester.pumpWidget(
      GetMaterialApp(
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const Scaffold(body: Text('底页'));
          },
        ),
      ),
    );
    final cancel = showIOS26ConfirmDialog(context: hostContext!, title: '删除记录');
    await tester.pumpAndSettle();
    // 便捷方法统一委托给 Zh 弹层。
    expect(find.widgetWithText(ZhButton, '确定'), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(await cancel, isFalse);

    final confirm = showIOS26ConfirmDialog(
      context: hostContext!,
      title: '删除记录',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(await confirm, isTrue);
    expect(find.text('底页'), findsOneWidget);
  });

  testWidgets('共用输入弹层提交文本后恢复底页与焦点', (tester) async {
    BuildContext? hostContext;
    await tester.pumpWidget(
      GetMaterialApp(
        home: Builder(
          builder: (context) {
            hostContext = context;
            return const Scaffold(body: Text('底页'));
          },
        ),
      ),
    );
    final result = showIOS26InputDialog(
      context: hostContext!,
      title: '输入名称',
      placeholder: '名称',
    );
    await tester.pumpAndSettle();
    expect(find.byType(ZhTextField), findsOneWidget);
    await tester.enterText(find.byType(TextField), '测试名称');
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(await result, '测试名称');
    expect(find.text('底页'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });
}
