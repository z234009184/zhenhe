import 'package:zhenhe/app/modules/profile/widgets/music_mode_entry_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('VIP 用户显示进入音乐文案', (tester) async {
    await _pumpCard(tester, isVip: true);

    expect(find.text('VIP 尊享'), findsOneWidget);
    expect(find.text('进入音乐世界'), findsOneWidget);
    expect(find.text('解锁音乐'), findsNothing);
  });

  testWidgets('非 VIP 用户显示解锁音乐文案', (tester) async {
    await _pumpCard(tester, isVip: false);

    expect(find.text('VIP 专属'), findsOneWidget);
    expect(find.text('解锁音乐'), findsOneWidget);
    expect(find.text('进入音乐世界'), findsNothing);
  });

  testWidgets('点击卡片任意区域只触发一次回调', (tester) async {
    var tapCount = 0;
    await _pumpCard(tester, isVip: true, onTap: () => tapCount += 1);

    await tester.tap(find.byType(MusicModeEntryCard));
    await tester.pump();

    expect(tapCount, 1);
  });

  testWidgets('窄屏、高对比度和减少动态效果下不溢出', (tester) async {
    await _pumpCard(
      tester,
      isVip: false,
      size: const Size(320, 640),
      highContrast: true,
      disableAnimations: true,
    );

    expect(find.text('打开音乐模式'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('平板宽度和浅色模式下不溢出', (tester) async {
    await _pumpCard(
      tester,
      isVip: true,
      size: const Size(840, 900),
      brightness: Brightness.light,
    );

    expect(find.text('ZHENHE MUSIC'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

Future<void> _pumpCard(
  WidgetTester tester, {
  required bool isVip,
  VoidCallback? onTap,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.dark,
  bool highContrast = false,
  bool disableAnimations = false,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(brightness: brightness),
      home: MediaQuery(
        data: MediaQueryData(
          size: size,
          highContrast: highContrast,
          disableAnimations: disableAnimations,
        ),
        child: Scaffold(
          body: Align(
            alignment: Alignment.topCenter,
            child: SizedBox(
              width: size.width,
              child: MusicModeEntryCard(isVip: isVip, onTap: onTap ?? () {}),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}
