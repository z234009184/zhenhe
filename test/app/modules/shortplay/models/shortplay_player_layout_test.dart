import 'package:zhenhe/app/modules/shortplay/models/shortplay_player_layout.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('键盘压缩可用高度后，设置保持竖屏并给视频预留安全空间', () {
    final layout = ShortplayPlayerLayout.calculate(
      size: const Size(393, 492),
      aspectRatio: 9 / 16,
      panelProgress: 1,
      topInset: 54,
      panelExtent: 300,
      landscapeLayout: false,
    );
    expect(layout.landscape, false);
    expect(layout.panel, const Rect.fromLTWH(0, 192, 393, 300));
    expect(layout.video.bottom, lessThanOrEqualTo(192));
    expect(layout.video.top, greaterThanOrEqualTo(54));
    expect(layout.video.width / layout.video.height, closeTo(9 / 16, .001));
  });
  test('横屏控制区浮在视频上，不为底栏扣除画面高度', () {
    for (final ratio in [9 / 16, 16 / 9]) {
      final layout = ShortplayPlayerLayout.calculate(
        size: const Size(844, 390),
        aspectRatio: ratio,
        panelProgress: 0,
        footerExtent: 104,
      );
      expect(layout.viewport, const Rect.fromLTWH(0, 0, 844, 390));
      expect(layout.video.height, 390);
      expect(layout.video.width / layout.video.height, closeTo(ratio, .001));
    }
  });
  test('竖版视频铺到屏幕顶部且填满导航背后，横版不裁切', () {
    final portrait = ShortplayPlayerLayout.calculate(
      size: const Size(390, 844),
      aspectRatio: 9 / 16,
      panelProgress: 0,
    );
    expect(portrait.viewport, const Rect.fromLTWH(0, 0, 390, 758));
    expect(portrait.video.top, 0);
    expect(portrait.video.left, lessThanOrEqualTo(0));
    expect(portrait.video.right, greaterThanOrEqualTo(390));
    for (final ratio in [1.0, 4 / 3, 3 / 2, 16 / 9]) {
      final wide = ShortplayPlayerLayout.calculate(
        size: const Size(390, 844),
        aspectRatio: ratio,
        panelProgress: 0,
      );
      expect(wide.video.width, 390);
      expect(wide.video.height, closeTo(390 / ratio, .001));
    }
  });
  for (final size in [const Size(390, 760), const Size(760, 330)]) {
    test('$size 选集动画全程画面保持比例且不与面板重叠', () {
      for (final aspect in [9 / 16, 16 / 9, 1.0]) {
        for (final progress in [0.0, .25, .5, .75, 1.0]) {
          final layout = ShortplayPlayerLayout.calculate(
            size: size,
            aspectRatio: aspect,
            panelProgress: progress,
          );
          final video = layout.video;
          expect(video.width / video.height, closeTo(aspect, .0001));
          final visible = video.intersect(
            Rect.fromLTWH(0, 0, size.width, size.height),
          );
          expect(visible.left, greaterThanOrEqualTo(0));
          expect(visible.top, greaterThanOrEqualTo(0));
          expect(visible.right, lessThanOrEqualTo(size.width));
          expect(visible.bottom, lessThanOrEqualTo(size.height));
          if (size.width > size.height) {
            expect(video.right, lessThanOrEqualTo(layout.panel.left));
          } else {
            expect(video.bottom, lessThanOrEqualTo(layout.panel.top));
          }
        }
      }
      final full = ShortplayPlayerLayout.calculate(
        size: size,
        aspectRatio: 9 / 16,
        panelProgress: 0,
      );
      final shrunk = ShortplayPlayerLayout.calculate(
        size: size,
        aspectRatio: 9 / 16,
        panelProgress: 1,
      );
      // 横屏竖视频可能仍保持原高度；任何画面都不放大。
      expect(shrunk.video.width, lessThanOrEqualTo(full.video.width));
    });
  }
}
