import 'package:zhenhe/app/common/video_player/player_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const screenshotKey = ValueKey('testScreenshotButton');
  const lockKey = ValueKey('testLockButton');

  Widget buildSubject({required bool visible, required bool isLocked}) {
    return MaterialApp(
      home: Scaffold(
        body: Center(
          child: PlayerSideControlLayout(
            visible: visible,
            isLocked: isLocked,
            screenshotButton: const SizedBox(
              key: screenshotKey,
              width: 42,
              height: 34,
            ),
            lockButton: const SizedBox(key: lockKey, width: 42, height: 34),
          ),
        ),
      ),
    );
  }

  testWidgets('全屏侧边控制可见时截图按钮排列在锁屏按钮上方', (tester) async {
    await tester.pumpWidget(buildSubject(visible: true, isLocked: false));

    expect(find.byKey(screenshotKey), findsOneWidget);
    expect(find.byKey(lockKey), findsOneWidget);
    expect(
      tester.getTopLeft(find.byKey(screenshotKey)).dy,
      lessThan(tester.getTopLeft(find.byKey(lockKey)).dy),
    );
  });

  testWidgets('锁定后隐藏截图按钮并保留解锁位置', (tester) async {
    await tester.pumpWidget(buildSubject(visible: true, isLocked: true));

    expect(find.byKey(screenshotKey), findsNothing);
    expect(find.byKey(lockKey), findsOneWidget);
  });

  testWidgets('非全屏或侧边控制不可见时不显示按钮', (tester) async {
    await tester.pumpWidget(buildSubject(visible: false, isLocked: false));

    expect(find.byKey(screenshotKey), findsNothing);
    expect(find.byKey(lockKey), findsNothing);
  });
}
