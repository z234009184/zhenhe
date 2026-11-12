import 'dart:ui';

import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';

class ZhNavItem {
  const ZhNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.accent,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Color? accent;
}

class ZhBottomBar extends StatelessWidget {
  const ZhBottomBar({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<ZhNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: ZhBlur.sigma, sigmaY: ZhBlur.sigma),
        child: Material(
          color: c.bg.withValues(alpha: ZhBlur.overlayOpacity),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: c.divider,
                  width: ZhBottomBarStyle.dividerWidth,
                ),
              ),
            ),
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    // 选中值始终来自根控制器，连续点击从当前位置转向最新目标。
                    if (!reduceMotion &&
                        items.isNotEmpty &&
                        currentIndex >= 0 &&
                        currentIndex < items.length)
                      AnimatedPositionedDirectional(
                        duration: ZhMotion.normal,
                        curve: ZhMotion.curve,
                        top: ZhSpace.sm,
                        start:
                            constraints.maxWidth * currentIndex / items.length,
                        width: constraints.maxWidth / items.length,
                        height: ZhBottomBarStyle.indicatorHeight,
                        child: IgnorePointer(
                          child: Center(
                            child: _Indicator(
                              accent: items[currentIndex].accent,
                            ),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: _BottomBarItem(
                              item: items[i],
                              selected: i == currentIndex,
                              reduceMotion: reduceMotion,
                              onTap: () => onTap(i),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Indicator extends StatelessWidget {
  const _Indicator({this.accent});

  final Color? accent;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: ZhBottomBarStyle.indicatorWidth,
    height: ZhBottomBarStyle.indicatorHeight,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: (accent ?? ZhColors.of(context).brand).withValues(
          alpha: ZhBottomBarStyle.indicatorOpacity,
        ),
        shape: const StadiumBorder(),
      ),
    ),
  );
}

class _BottomBarItem extends StatefulWidget {
  const _BottomBarItem({
    required this.item,
    required this.selected,
    required this.reduceMotion,
    required this.onTap,
  });

  final ZhNavItem item;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  State<_BottomBarItem> createState() => _BottomBarItemState();
}

class _BottomBarItemState extends State<_BottomBarItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final item = widget.item;
    final color = widget.selected ? (item.accent ?? c.brand) : c.textTertiary;
    return Tooltip(
      message: item.label,
      excludeFromSemantics: true,
      child: Semantics(
        label: item.label,
        button: true,
        selected: widget.selected,
        inMutuallyExclusiveGroup: true,
        onTap: widget.onTap,
        child: InkWell(
          onTap: widget.onTap,
          onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
          excludeFromSemantics: true,
          focusColor: c.divider,
          hoverColor: c.divider,
          highlightColor: Colors.transparent,
          splashColor: Colors.transparent,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: ZhSize.minTap,
              minHeight: ZhSize.navBar,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ZhSpace.xs,
                vertical: ZhSpace.sm,
              ),
              child: ExcludeSemantics(
                child: TweenAnimationBuilder<Color?>(
                  tween: ColorTween(begin: color, end: color),
                  duration: ZhMotion.fast,
                  curve: ZhMotion.curve,
                  builder: (context, animatedColor, _) => Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        height: ZhBottomBarStyle.indicatorHeight,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            // 减少动态效果时仅就地淡入淡出，不横向移动胶囊。
                            if (widget.reduceMotion)
                              AnimatedOpacity(
                                opacity: widget.selected ? 1 : 0,
                                duration: ZhMotion.fast,
                                child: _Indicator(accent: item.accent),
                              ),
                            AnimatedScale(
                              scale: !widget.reduceMotion && _pressed
                                  ? ZhBottomBarStyle.pressedScale
                                  : 1,
                              duration: widget.reduceMotion
                                  ? Duration.zero
                                  : ZhMotion.fast,
                              curve: ZhMotion.curve,
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(
                                  begin: widget.selected ? 1 : 0,
                                  end: widget.selected ? 1 : 0,
                                ),
                                duration: widget.reduceMotion
                                    ? Duration.zero
                                    : ZhMotion.normal,
                                curve: ZhMotion.curve,
                                builder: (context, value, child) =>
                                    Transform.translate(
                                      offset: Offset(
                                        0,
                                        widget.reduceMotion
                                            ? 0
                                            : -ZhBottomBarStyle.selectedLift *
                                                  value,
                                      ),
                                      child: Transform.scale(
                                        scale: widget.reduceMotion
                                            ? 1
                                            : 1 +
                                                  (ZhBottomBarStyle
                                                              .selectedScale -
                                                          1) *
                                                      value,
                                        child: child,
                                      ),
                                    ),
                                child: AnimatedSwitcher(
                                  duration: ZhMotion.fast,
                                  switchInCurve: ZhMotion.curve,
                                  switchOutCurve: ZhMotion.curve,
                                  child: Icon(
                                    widget.selected
                                        ? item.selectedIcon
                                        : item.icon,
                                    key: ValueKey(
                                      widget.selected
                                          ? item.selectedIcon
                                          : item.icon,
                                    ),
                                    color: animatedColor,
                                    size: ZhSpace.xl,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: ZhSpace.xs),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: ZhTypography.caption(
                            c,
                          ).copyWith(color: animatedColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
