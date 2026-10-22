import 'dart:async';
import 'dart:io';

import 'package:zhenhe/app/modules/reading/views/reading_tts_panel.dart';
import 'package:zhenhe/app/modules/reading/views/reading_style.dart';
import 'package:zhenhe/app/data/reading/reading_speech.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:zhenhe/app/services/reading/reading_tts_engine.dart';
import 'package:zhenhe/app/services/reading/reading_tts_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('系统声音菜单跟随阅读浅色与深色配色', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 700);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final root = Directory.systemTemp.createTempSync('speech_voice_menu_');
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    await coordinator.initialize();
    final service = _PanelService(root, coordinator);
    service.settings.value = const ReadingSpeechSettings(
      mode: ReadingSpeechMode.system,
    );
    addTearDown(() async {
      await service.stop();
      service.onClose();
      root.deleteSync(recursive: true);
    });

    for (final palette in ['light', 'dark']) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(),
          home: Scaffold(
            body: ReadingTtsPanel(service: service, palette: palette),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final colors = ReadingColors.of(
        tester.element(find.byType(ReadingTtsPanel)),
        palette: palette,
      );
      final dropdown = tester.widget<DropdownButton<String>>(
        find.descendant(
          of: find.byType(DropdownButtonFormField<String>),
          matching: find.byType(DropdownButton<String>),
        ),
      );
      expect(dropdown.dropdownColor, colors.surface);
      expect(dropdown.style?.color, colors.foreground);
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      expect(find.text('Tingting · zh-CN').last, findsOneWidget);
      expect(
        tester
            .widgetList<Material>(
              find.ancestor(
                of: find.text('Tingting · zh-CN').last,
                matching: find.byType(Material),
              ),
            )
            .any((material) => material.textStyle?.color == colors.foreground),
        isTrue,
      );
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('在线模式、缓冲、错误重试和手动切换', (tester) async {
    final root = Directory.systemTemp.createTempSync('online_panel_');
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    await coordinator.initialize();
    final service = _PanelService(root, coordinator)..attached = true;
    addTearDown(() async {
      service.attached = false;
      await service.stop();
      service.onClose();
      root.deleteSync(recursive: true);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReadingTtsPanel(service: service)),
      ),
    );
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '在线云泽'))
          .selected,
      isTrue,
    );
    expect(tester.widget<Slider>(find.byType(Slider)).value, 1);
    service.loading.value = true;
    await tester.pump();
    expect(find.text('正在合成…'), findsOneWidget);
    service.loading.value = false;
    service.error.value = '在线合成失败';
    await tester.pump();
    await tester.ensureVisible(find.text('重试朗读'));
    await tester.tap(find.text('重试朗读'));
    await tester.pump();
    expect(service.retryCount, 1);
    await tester.ensureVisible(find.text('系统朗读'));
    await tester.tap(find.text('系统朗读'));
    await tester.pumpAndSettle();
    expect(service.settings.value.mode, ReadingSpeechMode.system);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '在线云泽'))
          .selected,
      isFalse,
    );
    expect(tester.widget<Slider>(find.byType(Slider)).value, .5);
  });

  testWidgets('朗读面板在浅色和深色下显示开始与设置控制', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final root = Directory.systemTemp.createTempSync('speech_panel_');
    final coordinator = MediaPlaybackCoordinator(isMobilePlatform: false);
    await coordinator.initialize();
    final service = _PanelService(root, coordinator);
    addTearDown(() async {
      await service.stop();
      service.onClose();
      root.deleteSync(recursive: true);
    });

    for (final size in [const Size(320, 568), const Size(1100, 800)]) {
      tester.view.physicalSize = size;
      for (final palette in ['light', 'dark']) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ReadingTtsPanel(
                service: service,
                bookId: 'book',
                palette: palette,
                onStartHere: () async {},
                onContinue: () async {},
              ),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        expect(find.text('朗读文字'), findsOneWidget);
        expect(find.text('从当前位置朗读'), findsOneWidget);
        expect(find.text('继续上次朗读'), findsOneWidget);
        final first = tester.getSize(
          find.widgetWithText(FilledButton, '从当前位置朗读'),
        );
        final second = tester.getSize(
          find.widgetWithText(FilledButton, '继续上次朗读'),
        );
        expect(first.height, second.height);
        expect(first.height, 48);
        if (size.width > 440) expect(first.width, second.width);
        expect(find.text('语速'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    }
  });
}

class _PanelService extends ReadingTtsService {
  _PanelService(Directory root, MediaPlaybackCoordinator coordinator)
    : super(
        currentUserId: () => 'user',
        identities: const Stream<String?>.empty(),
        openStore: (id) => ReadingStore.open(root, id),
        coordinator: coordinator,
        engine: _SilentEngine(),
      );

  bool attached = false;
  int retryCount = 0;
  @override
  bool get hasBook => attached;
  @override
  Future<void> resume() async {
    retryCount++;
  }

  @override
  Future<void> setMode(ReadingSpeechMode mode) async {
    settings.value = settings.value.copyWith(mode: mode);
  }

  @override
  Future<void> loadSettings() async {}

  @override
  Future<ReadingSpeechPosition?> savedPositionFor(String bookId) async =>
      ReadingSpeechPosition(bookId: bookId, chapterUrl: 'chapter');
}

class _SilentEngine implements ReadingTtsEngine {
  @override
  Future<void> configure(double rate, Map<String, String> voice) async {}
  @override
  Future<void> speak(String text) async {}
  @override
  Future<void> stop() async {}
  @override
  Future<List<Map<String, String>>> voices() async => [
    {'name': 'Tingting', 'locale': 'zh-CN'},
  ];
}
