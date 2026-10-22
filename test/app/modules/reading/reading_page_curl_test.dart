import 'dart:async';
import 'dart:ui' as ui;

import 'package:zhenhe/app/modules/reading/views/reading_page_transition.dart';
import 'package:zhenhe/app/modules/reading/views/reading_pagination.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('卷页画质只在一次翻页结束后逐级降级', () {
    final performance = ReadingCurlPerformance();
    expect(performance.quality, ReadingCurlQuality.high);
    performance.beginTurn();
    for (var i = 0; i < 6; i++) {
      performance.recordFrame(
        Duration(milliseconds: i.isEven ? 24 : 12),
        refreshRate: 60,
      );
    }
    expect(performance.quality, ReadingCurlQuality.high);
    performance.endTurn();
    expect(performance.quality, ReadingCurlQuality.medium);
    performance.beginTurn();
    for (var i = 0; i < 6; i++) {
      performance.recordFrame(
        const Duration(milliseconds: 25),
        refreshRate: 120,
      );
    }
    performance.endTurn();
    expect(performance.quality, ReadingCurlQuality.fallback);
  });

  test('卷页折线随触点高度变化，前后方向镜像', () {
    const size = Size(300, 400);
    final top = ReadingCurlGeometry.foldX(
      size: size,
      direction: 1,
      progress: .5,
      touchY: .1,
      rowY: 0,
    );
    final bottom = ReadingCurlGeometry.foldX(
      size: size,
      direction: 1,
      progress: .5,
      touchY: .1,
      rowY: 1,
    );
    expect(top, lessThan(bottom));
    final reverse = ReadingCurlGeometry.foldX(
      size: size,
      direction: -1,
      progress: .5,
      touchY: .1,
      rowY: 0,
    );
    expect(reverse, closeTo(size.width - top, .001));
    expect(
      ReadingCurlGeometry.curledWidth(size, size.width / 2, .5),
      greaterThan(size.width * .3),
    );
  });

  testWidgets('过期的异步页纹理会释放，当前页仍可绘制', (tester) async {
    final first = ReadingPage();
    final second = ReadingPage();
    final stale = Completer<ui.Image>();
    final current = Completer<ui.Image>();
    Future<ui.Image> capture(
      ReadingPage page,
      Size size,
      Color background,
      double scale,
    ) => page == first ? stale.future : current.future;

    Widget view(ReadingPage page) => MaterialApp(
      home: Scaffold(
        body: ReadingPageTransition(
          current: page,
          adjacent: null,
          mode: 'simulation',
          direction: 0,
          progress: 0,
          background: Colors.white,
          size: const Size(200, 300),
          capturePage: capture,
        ),
      ),
    );
    await tester.pumpWidget(view(first));
    await tester.pumpWidget(view(second));
    final oldImage = _image();
    stale.complete(oldImage);
    await tester.pump();
    expect(oldImage.debugDisposed, isTrue);
    current.complete(_image());
    await tester.pump();
    expect(
      tester
          .state<ReadingPageTransitionState>(find.byType(ReadingPageTransition))
          .cachedImageCount,
      1,
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('正反向卷页使用弯曲纹理，换配色释放旧纹理', (tester) async {
    final previous = ReadingPage();
    final current = ReadingPage();
    final next = ReadingPage();
    final captured = <ui.Image>[];
    Future<ui.Image> capture(
      ReadingPage page,
      Size size,
      Color background,
      double scale,
    ) async {
      final image = _image(background);
      captured.add(image);
      return image;
    }

    Widget view(
      int direction,
      double progress,
      Color background, [
      Rect? contentRect,
    ]) => MaterialApp(
      home: Scaffold(
        body: ReadingPageTransition(
          current: current,
          previous: previous,
          next: next,
          adjacent: direction > 0
              ? next
              : direction < 0
              ? previous
              : null,
          mode: 'simulation',
          direction: direction,
          progress: progress,
          touchY: .15,
          background: background,
          size: const Size(240, 360),
          contentRect: contentRect,
          capturePage: capture,
        ),
      ),
    );
    await tester.pumpWidget(view(0, 0, Colors.white));
    await tester.pumpAndSettle();
    final state = tester.state<ReadingPageTransitionState>(
      find.byType(ReadingPageTransition),
    );
    expect(state.cachedImageCount, 3);
    await tester.pumpWidget(view(1, .45, Colors.white));
    expect(state.turnUsesTexture, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(view(-1, .65, Colors.white));
    expect(state.turnUsesTexture, isTrue);
    expect(tester.takeException(), isNull);
    final oldImages = captured.toList();
    await tester.pumpWidget(view(0, 0, Colors.black));
    expect(oldImages.every((image) => image.debugDisposed), isTrue);
    await tester.pumpAndSettle();
    expect(state.cachedImageCount, 3);
    for (final progress in [.25, .5, .75]) {
      await tester.pumpWidget(view(1, progress, Colors.black));
      expect(state.turnUsesTexture, isTrue);
      expect(tester.takeException(), isNull);
    }
    final oldLayoutImages = captured.toList();
    await tester.pumpWidget(
      view(0, 0, Colors.black, const Rect.fromLTWH(24, 82, 192, 190)),
    );
    expect(oldLayoutImages.every((image) => image.debugDisposed), isTrue);
    await tester.pumpAndSettle();
    expect(state.cachedImageCount, 3);
    await tester.pumpWidget(const SizedBox());
    expect(captured.every((image) => image.debugDisposed), isTrue);
  });

  testWidgets('翻页开始时纹理未就绪，本次保持轻量效果，下次启用卷曲', (tester) async {
    final current = ReadingPage();
    final next = ReadingPage();
    final pending = <ReadingPage, Completer<ui.Image>>{
      current: Completer<ui.Image>(),
      next: Completer<ui.Image>(),
    };
    Future<ui.Image> capture(
      ReadingPage page,
      Size size,
      Color background,
      double scale,
    ) => pending[page]!.future;

    Widget view(int direction) => MaterialApp(
      home: Scaffold(
        body: ReadingPageTransition(
          current: current,
          next: next,
          adjacent: direction == 0 ? null : next,
          mode: 'simulation',
          direction: direction,
          progress: direction == 0 ? 0 : .5,
          background: Colors.white,
          size: const Size(240, 360),
          capturePage: capture,
        ),
      ),
    );
    await tester.pumpWidget(view(0));
    await tester.pumpWidget(view(1));
    final state = tester.state<ReadingPageTransitionState>(
      find.byType(ReadingPageTransition),
    );
    expect(state.turnUsesTexture, isFalse);
    final images = [_image(), _image()];
    pending[current]!.complete(images[0]);
    pending[next]!.complete(images[1]);
    await tester.pumpAndSettle();
    expect(state.turnUsesTexture, isFalse);
    await tester.pumpWidget(view(0));
    await tester.pumpWidget(view(1));
    expect(state.turnUsesTexture, isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(images.every((image) => image.debugDisposed), isTrue);
  });

  testWidgets('纹理生成失败仍绘制轻量卷页，降级画质不生成纹理', (tester) async {
    final current = ReadingPage();
    final next = ReadingPage();
    var captures = 0;
    Future<ui.Image> fail(
      ReadingPage page,
      Size size,
      Color background,
      double scale,
    ) {
      captures++;
      return Future.error(StateError('模拟纹理生成失败'));
    }

    Widget view(ReadingCurlQuality quality, int direction) => MaterialApp(
      home: Scaffold(
        body: ReadingPageTransition(
          current: current,
          next: next,
          adjacent: direction == 0 ? null : next,
          mode: 'simulation',
          direction: direction,
          progress: direction == 0 ? 0 : .5,
          background: Colors.white,
          size: const Size(240, 360),
          quality: quality,
          capturePage: fail,
        ),
      ),
    );
    await tester.pumpWidget(view(ReadingCurlQuality.high, 0));
    await tester.pumpAndSettle();
    await tester.pumpWidget(view(ReadingCurlQuality.high, 1));
    final state = tester.state<ReadingPageTransitionState>(
      find.byType(ReadingPageTransition),
    );
    expect(state.turnUsesTexture, isFalse);
    expect(tester.takeException(), isNull);
    final attempted = captures;
    await tester.pumpWidget(view(ReadingCurlQuality.fallback, 1));
    expect(captures, attempted);
    expect(tester.takeException(), isNull);
  });
}

ui.Image _image([Color background = Colors.white]) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawColor(background, BlendMode.src);
  final picture = recorder.endRecording();
  final image = picture.toImageSync(8, 8);
  picture.dispose();
  return image;
}
