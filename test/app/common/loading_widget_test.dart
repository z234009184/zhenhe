import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/common/error_widget.dart';
import 'package:zhenhe/app/common/loading_widget.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';

/// T30 验收：加载与错误组件不再使用 Lottie。
Widget _wrap(Widget child) => MaterialApp(
  theme: ThemeData(extensions: const [ZhColors.dark]),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('LoadingWidget 与 LoadingCircleWidget 使用 ZhLoading', (
    tester,
  ) async {
    for (final widget in const [LoadingWidget(), LoadingCircleWidget()]) {
      await tester.pumpWidget(_wrap(widget));
      expect(find.byType(ZhLoading), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    }
  });

  testWidgets('ErrorAnimateWidget 显示错误提示并可重试', (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _wrap(ErrorAnimateWidget(onPressed: () => retries++)),
    );
    expect(find.text('重试'), findsOneWidget);
    await tester.tap(find.text('重试'));
    expect(retries, 1);
  });
}
