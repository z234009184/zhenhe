import 'package:zhenhe/app/modules/shortplay/views/shortplay_settings_panel.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_settings_controller.dart';
import 'package:zhenhe/app/modules/shortplay/controllers/shortplay_playback_controller.dart';
import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:flutter_test/flutter_test.dart';
import 'controllers/shortplay_playback_controller_test.dart'
    show FakePlayer, source;

Future<void> drain(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
}

void main() {
  for (final size in [const Size(320, 700), const Size(740, 350)]) {
    for (final brightness in Brightness.values) {
      testWidgets('设置面板 $size $brightness 大字体紧凑单行定时选择90分钟可关闭', (tester) async {
        final originalBrightness = ThemeManager.currentBrightness.value;
        ThemeManager.currentBrightness.value = brightness;
        addTearDown(
          () => ThemeManager.currentBrightness.value = originalBrightness,
        );
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        final native = FakePlayer();
        late ShortplayPlaybackController player;
        late ShortplayPlaybackSettingsController settings;
        await tester.runAsync(() async {
          player = ShortplayPlaybackController(
            native: native,
            acquire: () async => true,
            release: () async {},
            awake: (_) async {},
          );
          await player.start(source, episodeId: 'v1');
          settings = ShortplayPlaybackSettingsController(
            player: () => player,
            stop: player.stop,
            changeQuality: (_) async {},
          );
        });
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  textScaler: TextScaler.linear(1.4),
                ),
                child: ShortplaySettingsPanel(
                  settings: settings,
                  mobilePrewarm: true,
                  onMobilePrewarmChanged: (_) {},
                  cacheLabel: '不要显示的缓存描述',
                  canCache: true,
                  onAction: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('shortplay-mobile-prewarm')),
        );
        expect(
          tester
              .widget<Switch>(
                find.byKey(const ValueKey('shortplay-mobile-prewarm')),
              )
              .value,
          true,
        );
        expect(tester.takeException(), isNull);
        await tester.ensureVisible(
          find.byKey(const ValueKey('shortplay-speed-1.5')),
        );
        await tester.tap(find.byKey(const ValueKey('shortplay-speed-1.5')));
        await tester.pumpAndSettle();
        await drain(tester);
        expect(settings.speed.value, 1.5);
        await tester.ensureVisible(
          find.byKey(const ValueKey('shortplay-sleep-90')),
        );
        await tester.tap(find.byKey(const ValueKey('shortplay-sleep-90')));
        await tester.pumpAndSettle();
        expect(settings.sleepTimer.isDeadline, true);
        expect(
          settings.sleepTimer.remaining.inMinutes,
          inInclusiveRange(89, 90),
        );
        expect(find.text('不要显示的缓存描述'), findsNothing);
        expect(find.text('本集结束'), findsNothing);
        expect(find.text('自定义'), findsNothing);
        expect(find.text('重播本集'), findsNothing);
        expect(find.text('返回目录'), findsNothing);
        final positions = [
          for (final minutes in [15, 30, 60, 90])
            tester.getRect(find.byKey(ValueKey('shortplay-sleep-$minutes'))),
        ];
        expect(
          positions.every((r) => (r.top - positions.first.top).abs() < 1),
          true,
        );
        expect(positions.first.height, lessThanOrEqualTo(40));
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        var cleaned = false;
        () async {
          await settings.close();
          await player.stop();
          await native.stream.close();
          cleaned = true;
        }();
        await drain(tester);
        expect(cleaned, true);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
    }
  }
}
