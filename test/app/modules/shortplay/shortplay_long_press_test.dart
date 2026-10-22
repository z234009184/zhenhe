import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_interaction_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_settings_controller.dart';
import 'package:zhenhe/app/modules/shortplay/views/shortplay_gesture_layer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'controllers/shortplay_playback_controller_test.dart'
    show FakePlayer, source;
import 'controllers/shortplay_interaction_controller_test.dart'
    show FakeEnvironment;

Future<void> drain(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  testWidgets('画面长按顶部纯文字倍速提示，松手恢复且不误暂停', (tester) async {
    final native = FakePlayer();
    late ShortplayPlaybackController player;
    late ShortplayInteractionController interactions;
    late ShortplayPlaybackSettingsController settings;
    await tester.runAsync(() async {
      player = ShortplayPlaybackController(
        native: native,
        acquire: () async => true,
        release: () async {},
        awake: (_) async {},
      );
      await player.start(source, episodeId: 'v1');
      interactions = ShortplayInteractionController(
        environment: FakeEnvironment(),
        player: () => player,
        episodeId: () => 'v1',
      );
      settings = ShortplayPlaybackSettingsController(
        player: () => player,
        stop: player.stop,
        changeQuality: (_) async {},
      );
    });
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ShortplayGestureLayer(
            interactions: interactions,
            settings: settings,
            enabled: true,
            child: GestureDetector(
              onTap: () => taps++,
              child: const ColoredBox(color: Colors.black),
            ),
          ),
        ),
      ),
    );
    final gesture = await tester.startGesture(const Offset(400, 250));
    await tester.pump(const Duration(milliseconds: 700));
    await drain(tester);
    expect(settings.temporarySpeed.value, true);
    expect(player.speed, 2);
    expect(find.text('2 倍速播放'), findsOneWidget);
    final bounds = tester.getRect(find.byType(ShortplayGestureLayer));
    final hint = tester.getRect(find.text('2 倍速播放'));
    expect(hint.center.dy, lessThan(bounds.top + bounds.height * .3));
    expect(hint.bottom, lessThan(bounds.top + 68));
    expect(find.byType(Icon), findsNothing);
    await gesture.up();
    await tester.pump();
    await drain(tester);
    expect(settings.temporarySpeed.value, false);
    expect(player.speed, 1);
    expect(taps, 0);
    expect(player.playing.value, true);
    await tester.pumpWidget(const SizedBox());
    var cleaned = false;
    () async {
      await settings.close();
      await interactions.close();
      await player.stop();
      await native.stream.close();
      cleaned = true;
    }();
    await drain(tester);
    expect(cleaned, true);
  });
}
