import 'package:zhenhe/app/modules/profile/widgets/reading_entry_card.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('阅读入口在${brightness.name}模式可点击且不溢出', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: const Scaffold(body: SizedBox()),
          builder: (context, child) => MediaQuery(
            data: const MediaQueryData(
              size: Size(320, 640),
              highContrast: true,
              disableAnimations: true,
            ),
            child: Scaffold(
              body: SizedBox(
                width: 320,
                child: ReadingEntryCard(onTap: () => taps++),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('打开阅读世界'), findsOneWidget);
      expect(find.text('开始阅读'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byType(ReadingEntryCard));
      await tester.pump();
      expect(taps, 1);
    });
  }

  testWidgets('桌面宽度下卡片悬停保持圆角裁剪', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(width: 840, child: ReadingEntryCard(onTap: () {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final material = tester.widget<Material>(
      find
          .descendant(
            of: find.byType(ReadingEntryCard),
            matching: find.byType(Material),
          )
          .first,
    );
    expect(material.clipBehavior, Clip.antiAlias);
    expect(material.borderRadius, BorderRadius.circular(22));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer();
    await mouse.moveTo(tester.getCenter(find.byType(ReadingEntryCard)));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await mouse.removePointer();
  });
}
