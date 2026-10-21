import 'dart:math' as math;
import 'dart:ui';

/// 竖屏铺满裁切，选集展开后按原比例缩小；视频矩形与裁切窗口分别计算。
class ShortplayPlayerLayout {
  const ShortplayPlayerLayout({
    required this.video,
    required this.viewport,
    required this.panel,
    required this.landscape,
  });
  final Rect video, viewport, panel;
  final bool landscape;
  static bool usesLandscapeLayout(Size size) => size.width > size.height * .8;
  factory ShortplayPlayerLayout.calculate({
    required Size size,
    required double aspectRatio,
    required double panelProgress,
    double footerExtent = 86,
    double topInset = 0,
    double? panelExtent,
    bool? landscapeLayout,
  }) {
    final t = panelProgress.clamp(0.0, 1.0);
    final landscape = landscapeLayout ?? usesLandscapeLayout(size);
    final ratio = aspectRatio.isFinite && aspectRatio > 0
        ? aspectRatio
        : 9 / 16;
    final panelWidth = landscape
        ? math.min(360.0, size.width * .44)
        : size.width;
    final panelHeight = landscape
        ? size.height
        : (panelExtent ?? size.height * .52).clamp(0.0, size.height);
    final base = Rect.fromLTWH(
      0,
      0,
      size.width,
      math.max(0, size.height - (landscape ? 0 : footerExtent)),
    );
    final fill = !landscape && ratio < 1;
    final baseWidth = fill
        ? math.max(base.width, base.height * ratio)
        : math.min(base.width, base.height * ratio);
    final baseHeight = baseWidth / ratio;
    final original = Rect.fromLTWH(
      (base.width - baseWidth) / 2,
      (base.height - baseHeight) / 2,
      baseWidth,
      baseHeight,
    );
    final targetArea = Rect.fromLTWH(
      0,
      topInset + 8,
      landscape ? math.max(0, size.width - panelWidth - 8) : size.width,
      math.max(0, size.height - (landscape ? 0 : panelHeight) - topInset - 16),
    );
    final targetWidth = math.min(
      baseWidth,
      math.min(targetArea.width, targetArea.height * ratio),
    );
    final targetHeight = targetWidth / ratio;
    final target = Rect.fromLTWH(
      (targetArea.width - targetWidth) / 2,
      targetArea.top + (targetArea.height - targetHeight) / 2,
      targetWidth,
      targetHeight,
    );
    return ShortplayPlayerLayout(
      video: Rect.lerp(original, target, t)!,
      viewport: Rect.lerp(base, target, t)!,
      panel: landscape
          ? Rect.fromLTWH(
              size.width - panelWidth * t,
              0,
              panelWidth,
              panelHeight,
            )
          : Rect.fromLTWH(
              0,
              size.height - panelHeight * t,
              panelWidth,
              panelHeight,
            ),
      landscape: landscape,
    );
  }
}
