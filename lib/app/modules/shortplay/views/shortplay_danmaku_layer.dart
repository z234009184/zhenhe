import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_danmaku.dart';
import '../../../data/shortplay/shortplay_danmaku_emoji.dart';
import '../controllers/shortplay_playback_controller.dart';
import '../models/shortplay_danmaku_timeline.dart';

/// 单独的清晰绘制层，仅重绘弹幕；手势透传到现有视频分页。
class ShortplayDanmakuLayer extends StatefulWidget {
  static const fontSize = 16.0;

  const ShortplayDanmakuLayer({
    super.key,
    required this.player,
    required this.comments,
  });
  final ShortplayPlaybackController player;
  final List<ShortplayDanmakuComment> comments;
  @override
  State<ShortplayDanmakuLayer> createState() => _ShortplayDanmakuLayerState();
}

class _ShortplayDanmakuLayerState extends State<ShortplayDanmakuLayer>
    with SingleTickerProviderStateMixin {
  final _watch = Stopwatch()..start();
  final _clock = ShortplayDanmakuClock();
  final _position = ValueNotifier<int>(0);
  final _painters = <String, _DanmakuText>{};
  final _images = <String, ImageInfo>{};
  final _streams =
      <String, ({ImageStream stream, ImageStreamListener listener})>{};
  late final Ticker _ticker = createTicker((_) => _tick());
  Worker? _worker;
  ShortplayDanmakuTimeline? _timeline;
  Size _size = Size.zero;
  double _fontSize = 0, _trackHeight = 24;
  bool _prepareNeeded = true, _closed = false, _animate = true;
  @override
  void initState() {
    super.initState();
    _bind();
  }

  void _bind() {
    _worker?.dispose();
    final p = widget.player;
    _worker = everAll([
      p.positionMs,
      p.playing,
      p.buffering,
      p.playbackSpeed,
      p.isBusy,
      p.firstFrame,
    ], (_) => _sync());
    _sync();
  }

  void _sync() {
    if (_closed) return;
    final p = widget.player,
        running =
            p.playing.value &&
            !p.buffering.value &&
            !p.isBusy.value &&
            p.firstFrame.value;
    _clock.sync(
      positionMs: p.positionMs.value,
      playing: running,
      speed: p.speed,
      nowMs: _watch.elapsedMilliseconds,
    );
    _tick();
    if (running && _animate && widget.comments.isNotEmpty) {
      if (!_ticker.isActive) _ticker.start();
    } else if (_ticker.isActive) {
      _ticker.stop();
    }
  }

  void _tick() {
    if (!_closed) {
      _position.value = _clock.positionAt(_watch.elapsedMilliseconds);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _prepareNeeded = true;
    _animate = !MediaQuery.disableAnimationsOf(context);
    _loadEmoji();
    _sync();
  }

  @override
  void didUpdateWidget(ShortplayDanmakuLayer old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.comments, widget.comments)) {
      _prepareNeeded = true;
      _loadEmoji();
    }
    if (old.player != widget.player) {
      _bind();
    } else {
      _sync();
    }
  }

  void _loadEmoji() {
    // 只解码评论里实际出现的表情，复用 Flutter 的图片缓存；切集不重复下载/解码。
    final assets = widget.comments
        .expand((comment) => splitShortplayDanmakuEmoji(comment.text))
        .map((run) => run.asset)
        .whereType<String>()
        .toSet();
    for (final asset in assets) {
      if (_streams.containsKey(asset)) continue;
      final stream = AssetImage(
        asset,
        bundle: DefaultAssetBundle.of(context),
      ).resolve(createLocalImageConfiguration(context));
      final listener = ImageStreamListener(
        (image, synchronous) {
          if (_closed) {
            image.dispose();
            return;
          }
          _images.remove(asset)?.dispose();
          _images[asset] = image;
          _prepareNeeded = true;
          if (!synchronous && mounted) setState(() {});
        },
        onError: (Object error, StackTrace? stack) {
          // 图片失败时保留文字表情，不影响弹幕时间轴或播放。
        },
      );
      _streams[asset] = (stream: stream, listener: listener);
      stream.addListener(listener);
    }
  }

  void _prepare(Size size, double fontSize) {
    if (!_prepareNeeded && size == _size && fontSize == _fontSize) return;
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
    _size = size;
    _fontSize = fontSize;
    _trackHeight = fontSize + 10;
    _prepareNeeded = false;
    final widths = <String, double>{};
    for (final comment in widget.comments) {
      _painters[comment.id] = _DanmakuText(comment.text, fontSize, _images);
      widths[comment.text] = _painters[comment.id]!.width;
    }
    _timeline = ShortplayDanmakuTimeline(
      comments: widget.comments,
      viewWidth: size.width,
      tracks: math.min(3, math.max(1, (size.height / _trackHeight).floor())),
      measure: (text) => widths[text] ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, bounds) {
          _prepare(
            bounds.biggest,
            MediaQuery.textScalerOf(
              context,
            ).scale(ShortplayDanmakuLayer.fontSize),
          );
          return RepaintBoundary(
            key: const ValueKey('shortplay-danmaku-canvas'),
            child: CustomPaint(
              painter: _DanmakuPainter(
                _timeline!,
                _painters,
                _position,
                _trackHeight,
              ),
              size: bounds.biggest,
            ),
          );
        },
      ),
    ),
  );
  @override
  void dispose() {
    _closed = true;
    _worker?.dispose();
    _ticker.dispose();
    _watch.stop();
    _position.dispose();
    for (final painter in _painters.values) {
      painter.dispose();
    }
    _painters.clear();
    for (final entry in _streams.values) {
      entry.stream.removeListener(entry.listener);
    }
    _streams.clear();
    for (final image in _images.values) {
      image.dispose();
    }
    _images.clear();
    super.dispose();
  }
}

class _DanmakuPainter extends CustomPainter {
  _DanmakuPainter(this.timeline, this.painters, this.position, this.trackHeight)
    : super(repaint: position);
  final ShortplayDanmakuTimeline timeline;
  final Map<String, _DanmakuText> painters;
  final ValueNotifier<int> position;
  final double trackHeight;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final frame in timeline.framesAt(position.value)) {
      painters[frame.comment.id]?.paint(
        canvas,
        Offset(frame.x, frame.track * trackHeight),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DanmakuPainter old) =>
      old.timeline != timeline || old.trackHeight != trackHeight;
}

/// 文字和表情共用实际测量宽度，避免图片插入后轨道重叠或裁切。
class _DanmakuText {
  _DanmakuText(String text, double fontSize, Map<String, ImageInfo> images) {
    final style = TextStyle(
      color: Colors.white.withValues(alpha: .88),
      fontSize: fontSize,
      fontWeight: FontWeight.w500,
      shadows: const [
        Shadow(color: Colors.black87, blurRadius: 2, offset: Offset(1, 1)),
      ],
    );
    for (final run in splitShortplayDanmakuEmoji(text)) {
      final image = images[run.asset]?.image;
      final painter = image != null
          ? null
          : (TextPainter(
              text: TextSpan(
                text: run.isEmoji ? run.fallback : run.text,
                style: style,
              ),
              textDirection: TextDirection.ltr,
              maxLines: 1,
            )..layout());
      final size = image == null ? 0.0 : fontSize * 1.25;
      final pieceWidth = painter?.width ?? size + 2;
      _pieces.add((text: painter, image: image, size: size, width: pieceWidth));
      width += pieceWidth;
      _height = math.max(_height, painter?.height ?? size);
    }
  }
  final _pieces =
      <({TextPainter? text, ui.Image? image, double size, double width})>[];
  double width = 0, _height = 0;
  static final _imagePaint = Paint()..filterQuality = FilterQuality.medium;
  void paint(Canvas canvas, Offset offset) {
    var x = offset.dx;
    for (final piece in _pieces) {
      final image = piece.image;
      if (image == null) {
        piece.text!.paint(
          canvas,
          Offset(x, offset.dy + (_height - piece.text!.height) / 2),
        );
      } else {
        canvas.drawImageRect(
          image,
          Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
          Rect.fromLTWH(
            x + 1,
            offset.dy + (_height - piece.size) / 2,
            piece.size,
            piece.size,
          ),
          _imagePaint,
        );
      }
      x += piece.width;
    }
  }

  void dispose() {
    for (final piece in _pieces) {
      piece.text?.dispose();
    }
  }
}
