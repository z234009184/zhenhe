import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'reading_pagination.dart';

enum ReadingCurlQuality { high, medium, fallback }

/// 一次手势内固定画质，结束后才根据最近的帧耗时降级。
class ReadingCurlPerformance {
  ReadingCurlQuality quality = ReadingCurlQuality.high;
  final _recentFrames = <bool>[];

  void beginTurn() => _recentFrames.clear();

  void recordFrame(Duration total, {required double refreshRate}) {
    final targetRate = refreshRate > 0 ? math.min(refreshRate, 60.0) : 60.0;
    final slow = total.inMicroseconds / 1000 > 1250 / targetRate;
    _recentFrames.add(slow);
    if (_recentFrames.length > 6) _recentFrames.removeAt(0);
  }

  void endTurn() {
    if (_recentFrames.length == 6 &&
        _recentFrames.where((slow) => slow).length >= 3) {
      quality = switch (quality) {
        ReadingCurlQuality.high => ReadingCurlQuality.medium,
        ReadingCurlQuality.medium => ReadingCurlQuality.fallback,
        ReadingCurlQuality.fallback => ReadingCurlQuality.fallback,
      };
    }
    _recentFrames.clear();
  }
}

/// 使用同一坐标系计算两种翻页方向的折线。
class ReadingCurlGeometry {
  static double foldX({
    required Size size,
    required int direction,
    required double progress,
    required double touchY,
    required double rowY,
  }) {
    final t = progress.clamp(0.0, 1.0);
    final touch = touchY.clamp(0.0, 1.0);
    final row = rowY.clamp(0.0, 1.0);
    final slope = size.width * .22 * math.sin(math.pi * t);
    final side = touch < .5 ? 1.0 : -1.0;
    final canonical = ((1 - t) * size.width + (row - touch) * side * slope)
        .clamp(0.0, size.width);
    return direction >= 0 ? canonical : size.width - canonical;
  }

  static double curledWidth(Size size, double fold, double progress) =>
      math.min(size.width * .34, (size.width - fold) * .8) *
      math.sin(math.pi * progress.clamp(0.0, 1.0));
}

typedef ReadingPageCapture =
    Future<ui.Image> Function(
      ReadingPage page,
      Size size,
      Color background,
      double scale,
    );

/// 只绘制当前页与相邻页；动画不改变分页结果或正文字符锚点。
class ReadingPageTransition extends StatefulWidget {
  const ReadingPageTransition({
    super.key,
    required this.current,
    required this.adjacent,
    required this.mode,
    required this.direction,
    required this.progress,
    required this.background,
    required this.size,
    this.contentRect,
    this.previous,
    this.next,
    this.touchY = .82,
    this.quality = ReadingCurlQuality.high,
    this.capturePage,
  });

  final ReadingPage current;
  final ReadingPage? adjacent;
  final String mode;
  final int direction;
  final double progress;
  final Color background;
  final Size size;

  /// 正文在整张纸上的位置；缺省时正文填满画布。
  final Rect? contentRect;
  final ReadingPage? previous, next;
  final double touchY;
  final ReadingCurlQuality quality;
  final ReadingPageCapture? capturePage;

  @override
  State<ReadingPageTransition> createState() => ReadingPageTransitionState();
}

class ReadingPageTransitionState extends State<ReadingPageTransition> {
  final _images = <ReadingPage, ui.Image>{};
  final _pending = <ReadingPage, int>{};
  final _failed = <ReadingPage>{};
  Set<ReadingPage> _wanted = {};
  int _generation = 0;
  double _scale = 1;
  bool _turnUsesTexture = false;
  Size? _cacheSize;
  Rect? _cacheContentRect;
  Color? _cacheBackground;
  ReadingCurlQuality? _cacheQuality;
  ReadingPageCapture? _cacheCapture;

  @visibleForTesting
  int get cachedImageCount => _images.length;

  @visibleForTesting
  bool get turnUsesTexture => _turnUsesTexture;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncCache();
  }

  @override
  void didUpdateWidget(ReadingPageTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncCache();
    if (widget.direction == 0) {
      _turnUsesTexture = false;
    } else if (oldWidget.direction != widget.direction) {
      _turnUsesTexture =
          widget.mode == 'simulation' &&
          widget.quality != ReadingCurlQuality.fallback &&
          _images.containsKey(widget.current);
    }
  }

  double _captureScale(double devicePixelRatio) {
    final area = widget.size.width * widget.size.height;
    if (area <= 0) return 1;
    final cap = math.sqrt(8000000 / (3 * area));
    final qualityCap = widget.quality == ReadingCurlQuality.high ? 2.0 : 1.0;
    return [
      devicePixelRatio,
      qualityCap,
      cap,
      4096 / widget.size.width,
      4096 / widget.size.height,
    ].reduce(math.min);
  }

  void _syncCache() {
    final contentRect = widget.contentRect ?? (Offset.zero & widget.size);
    final enabled =
        widget.mode == 'simulation' &&
        widget.quality != ReadingCurlQuality.fallback &&
        widget.size.width > 0 &&
        widget.size.height > 0;
    final scale = enabled
        ? _captureScale(MediaQuery.devicePixelRatioOf(context))
        : 1.0;
    if (!enabled ||
        _cacheSize != widget.size ||
        _cacheContentRect != contentRect ||
        _cacheBackground != widget.background ||
        _cacheQuality != widget.quality ||
        _cacheCapture != widget.capturePage ||
        (_scale - scale).abs() > .001) {
      _generation++;
      for (final image in _images.values) {
        image.dispose();
      }
      _images.clear();
      _pending.clear();
      _failed.clear();
      _turnUsesTexture = false;
      _cacheSize = widget.size;
      _cacheContentRect = contentRect;
      _cacheBackground = widget.background;
      _cacheQuality = widget.quality;
      _cacheCapture = widget.capturePage;
      _scale = scale;
    }
    if (!enabled) {
      _wanted = {};
      return;
    }
    _wanted = {
      widget.current,
      if (widget.previous != null) widget.previous!,
      if (widget.next != null) widget.next!,
    };
    if (widget.adjacent != null && _wanted.length < 3) {
      _wanted.add(widget.adjacent!);
    }
    for (final page in _images.keys.toList()) {
      if (!_wanted.contains(page)) _images.remove(page)!.dispose();
    }
    for (final page in _wanted) {
      if (_images.containsKey(page) ||
          _pending.containsKey(page) ||
          _failed.contains(page)) {
        continue;
      }
      final generation = _generation;
      _pending[page] = generation;
      final capture = widget.capturePage;
      Future.sync(
            () => capture != null
                ? capture(page, widget.size, widget.background, scale)
                : _capturePage(
                    page,
                    widget.size,
                    widget.background,
                    scale,
                    contentRect,
                  ),
          )
          .then((image) {
            if (!mounted ||
                generation != _generation ||
                !_wanted.contains(page)) {
              image.dispose();
              return;
            }
            setState(() => _images[page] = image);
          })
          .catchError((Object _) {
            if (mounted && generation == _generation) _failed.add(page);
          })
          .whenComplete(() {
            if (_pending[page] == generation) _pending.remove(page);
          });
    }
  }

  static Future<ui.Image> _capturePage(
    ReadingPage page,
    Size size,
    Color background,
    double scale,
    Rect contentRect,
  ) async {
    final width = math.max(1, (size.width * scale).ceil());
    final height = math.max(1, (size.height * scale).ceil());
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas
      ..translate(contentRect.left, contentRect.top)
      ..clipRect(Offset.zero & contentRect.size);
    ReadingPagePainter(page).paint(canvas, contentRect.size);
    final picture = recorder.endRecording();
    try {
      return await picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  @override
  void dispose() {
    _generation++;
    _wanted = {};
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    key: const ValueKey('reading-page'),
    size: widget.size,
    painter: _PageTurnPainter(
      current: widget.current,
      adjacent: widget.adjacent,
      mode: widget.mode,
      direction: widget.direction,
      progress: widget.progress,
      background: widget.background,
      touchY: widget.touchY,
      quality: widget.quality,
      image: _turnUsesTexture ? _images[widget.current] : null,
      contentRect: widget.contentRect ?? (Offset.zero & widget.size),
    ),
  );
}

class _PageTurnPainter extends CustomPainter {
  const _PageTurnPainter({
    required this.current,
    required this.adjacent,
    required this.mode,
    required this.direction,
    required this.progress,
    required this.background,
    required this.touchY,
    required this.quality,
    required this.image,
    required this.contentRect,
  });

  final ReadingPage current;
  final ReadingPage? adjacent;
  final String mode;
  final int direction;
  final double progress;
  final Color background;
  final double touchY;
  final ReadingCurlQuality quality;
  final ui.Image? image;
  final Rect contentRect;

  void _page(Canvas canvas, Size size, ReadingPage page, {double dx = 0}) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(dx, 0);
    canvas.drawRect(Offset.zero & size, Paint()..color = background);
    canvas
      ..translate(contentRect.left, contentRect.top)
      ..clipRect(Offset.zero & contentRect.size);
    ReadingPagePainter(page).paint(canvas, contentRect.size);
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final other = adjacent;
    final t = progress.clamp(0.0, 1.0);
    if (other == null || direction == 0 || t == 0) {
      _page(canvas, size, current);
      return;
    }
    final w = size.width;
    if (mode == 'cover') {
      if (direction > 0) {
        _page(canvas, size, current);
        _page(canvas, size, other, dx: (1 - t) * w);
      } else {
        _page(canvas, size, other);
        _page(canvas, size, current, dx: t * w);
      }
      return;
    }
    if (mode == 'slide') {
      _page(canvas, size, current, dx: -direction * t * w);
      _page(canvas, size, other, dx: direction * (1 - t) * w);
      return;
    }

    if (image != null && quality != ReadingCurlQuality.fallback) {
      _paintCurl(canvas, size, other, image!, t);
      return;
    }
    _paintLightFold(canvas, size, other, t);
  }

  void _paintCurl(
    Canvas canvas,
    Size size,
    ReadingPage other,
    ui.Image texture,
    double t,
  ) {
    _page(canvas, size, other);
    final top = ReadingCurlGeometry.foldX(
      size: size,
      direction: direction,
      progress: t,
      touchY: touchY,
      rowY: 0,
    );
    final bottom = ReadingCurlGeometry.foldX(
      size: size,
      direction: direction,
      progress: t,
      touchY: touchY,
      rowY: 1,
    );
    final flat = Path();
    if (direction > 0) {
      flat
        ..moveTo(0, 0)
        ..lineTo(top, 0)
        ..lineTo(bottom, size.height)
        ..lineTo(0, size.height);
    } else {
      flat
        ..moveTo(top, 0)
        ..lineTo(size.width, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(bottom, size.height);
    }
    flat.close();
    canvas.save();
    canvas.clipPath(flat);
    _page(canvas, size, current);
    canvas.restore();

    final shadowWidth = math.min(46.0, size.width * .12);
    final shadow = Path()
      ..moveTo(top, 0)
      ..lineTo(top + direction * shadowWidth, 0)
      ..lineTo(bottom + direction * shadowWidth, size.height)
      ..lineTo(bottom, size.height)
      ..close();
    final shadowRect = Rect.fromLTRB(
      math.min(top, bottom) - shadowWidth,
      0,
      math.max(top, bottom) + shadowWidth,
      size.height,
    );
    canvas.drawPath(
      shadow,
      Paint()
        ..shader = LinearGradient(
          begin: direction > 0 ? Alignment.centerLeft : Alignment.centerRight,
          end: direction > 0 ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            Colors.black.withValues(alpha: .23 * math.sin(math.pi * t)),
            Colors.transparent,
          ],
        ).createShader(shadowRect),
    );

    final columns = quality == ReadingCurlQuality.high ? 24 : 12;
    final rows = quality == ReadingCurlQuality.high ? 12 : 8;
    final back = _curlMesh(
      size,
      texture,
      t,
      .48,
      1,
      columns,
      rows,
      mirror: true,
    );
    final front = _curlMesh(size, texture, t, 0, .48, columns, rows);
    final shader = ui.ImageShader(
      texture,
      ui.TileMode.clamp,
      ui.TileMode.clamp,
      Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      filterQuality: FilterQuality.medium,
    );
    try {
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.drawVertices(
        back,
        BlendMode.srcOver,
        Paint()..color = Color.lerp(background, Colors.white, .13)!,
      );
      canvas.drawVertices(
        back,
        BlendMode.srcOver,
        Paint()
          ..shader = shader
          ..color = Colors.white.withValues(alpha: .18),
      );
      canvas.drawVertices(front, BlendMode.srcOver, Paint()..shader = shader);
      canvas.restore();
    } finally {
      back.dispose();
      front.dispose();
      shader.dispose();
    }
    final curlTop = direction > 0
        ? top + ReadingCurlGeometry.curledWidth(size, top, t)
        : top - ReadingCurlGeometry.curledWidth(size, size.width - top, t);
    final curlBottom = direction > 0
        ? bottom + ReadingCurlGeometry.curledWidth(size, bottom, t)
        : bottom -
              ReadingCurlGeometry.curledWidth(size, size.width - bottom, t);
    final sheen = Path()
      ..moveTo(top, 0)
      ..lineTo(curlTop, 0)
      ..lineTo(curlBottom, size.height)
      ..lineTo(bottom, size.height)
      ..close();
    final curlRect = Rect.fromLTRB(
      math.min(math.min(top, bottom), math.min(curlTop, curlBottom)),
      0,
      math.max(math.max(top, bottom), math.max(curlTop, curlBottom)),
      size.height,
    );
    canvas.save();
    canvas.clipPath(sheen);
    canvas.drawRect(
      curlRect,
      Paint()
        ..shader = LinearGradient(
          begin: direction > 0 ? Alignment.centerLeft : Alignment.centerRight,
          end: direction > 0 ? Alignment.centerRight : Alignment.centerLeft,
          colors: [
            Colors.white.withValues(alpha: .25),
            Colors.transparent,
            Colors.black.withValues(alpha: .12),
          ],
        ).createShader(curlRect),
    );
    canvas.restore();
    canvas.drawLine(
      Offset(top, 0),
      Offset(bottom, size.height),
      Paint()
        ..color = Colors.black.withValues(alpha: .16)
        ..strokeWidth = 1,
    );
  }

  ui.Vertices _curlMesh(
    Size size,
    ui.Image image,
    double t,
    double uStart,
    double uEnd,
    int columns,
    int rows, {
    bool mirror = false,
  }) {
    final positions = Float32List((columns + 1) * (rows + 1) * 2);
    final coordinates = Float32List(positions.length);
    final indices = Uint16List(columns * rows * 6);
    var offset = 0;
    for (var row = 0; row <= rows; row++) {
      final v = row / rows;
      final foldScreen = ReadingCurlGeometry.foldX(
        size: size,
        direction: direction,
        progress: t,
        touchY: touchY,
        rowY: v,
      );
      final fold = direction > 0 ? foldScreen : size.width - foldScreen;
      final span = size.width - fold;
      final width = ReadingCurlGeometry.curledWidth(size, fold, t);
      for (var column = 0; column <= columns; column++) {
        final u = uStart + (uEnd - uStart) * column / columns;
        final projected = fold + width * math.sin(u * math.pi / 2);
        final source = fold + span * (mirror ? 1 - u : u);
        final lift =
            (v - touchY) *
            math.sin(math.pi * u) *
            math.sin(math.pi * t) *
            size.height *
            .035;
        positions[offset] = direction > 0 ? projected : size.width - projected;
        positions[offset + 1] = v * size.height + lift;
        coordinates[offset] =
            (direction > 0 ? source : size.width - source) *
            image.width /
            size.width;
        coordinates[offset + 1] = v * image.height;
        offset += 2;
      }
    }
    var index = 0;
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final a = row * (columns + 1) + column;
        final b = a + 1;
        final c = a + columns + 1;
        final d = c + 1;
        indices[index++] = a;
        indices[index++] = b;
        indices[index++] = c;
        indices[index++] = b;
        indices[index++] = d;
        indices[index++] = c;
      }
    }
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: coordinates,
      indices: indices,
    );
  }

  void _paintLightFold(Canvas canvas, Size size, ReadingPage other, double t) {
    // 纹理尚未就绪、失败或画质已降级时保持原有的轻量折页。
    _page(canvas, size, other);
    final w = size.width;
    final edge = direction > 0 ? (1 - t) * w : t * w;
    canvas.save();
    canvas.clipRect(
      direction > 0
          ? Rect.fromLTWH(0, 0, edge, size.height)
          : Rect.fromLTWH(edge, 0, w - edge, size.height),
    );
    _page(canvas, size, current);
    canvas.restore();
    final shade = Paint()
      ..shader =
          LinearGradient(
            colors: [
              Colors.black.withValues(alpha: .18 * t),
              Colors.transparent,
            ],
            begin: direction > 0 ? Alignment.centerLeft : Alignment.centerRight,
            end: direction > 0 ? Alignment.centerRight : Alignment.centerLeft,
          ).createShader(
            Rect.fromLTWH(direction > 0 ? edge : edge - 18, 0, 18, size.height),
          );
    canvas.drawRect(
      Rect.fromLTWH(direction > 0 ? edge : edge - 18, 0, 18, size.height),
      shade,
    );
    final fold = (24 * t * (1 - t)).clamp(0.0, 7.0);
    final paper = Paint()
      ..color = Color.lerp(background, Colors.white, .16)!
      ..style = PaintingStyle.fill;
    final path = Path()
      ..moveTo(edge, 0)
      ..lineTo(edge + (direction > 0 ? fold : -fold), 0)
      ..lineTo(edge, fold * 2)
      ..close();
    canvas.drawPath(path, paper);
  }

  @override
  bool shouldRepaint(_PageTurnPainter old) =>
      old.current != current ||
      old.adjacent != adjacent ||
      old.mode != mode ||
      old.direction != direction ||
      old.progress != progress ||
      old.background != background ||
      old.touchY != touchY ||
      old.quality != quality ||
      old.image != image ||
      old.contentRect != contentRect;
}
