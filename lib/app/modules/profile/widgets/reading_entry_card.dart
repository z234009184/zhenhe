import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/colors/app_colors.dart';

/// 个人中心的阅读入口；与音乐入口保持相同的卡片层级和点击反馈。
class ReadingEntryCard extends StatelessWidget {
  const ReadingEntryCard({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _buildCard(context, isCompact: constraints.maxWidth < 360),
  );

  Widget _buildCard(BuildContext context, {required bool isCompact}) {
    final media = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppColors.primary;
    final radius = BorderRadius.circular(22);

    return Semantics(
      button: true,
      label: '进入阅读，打开书架',
      child: Container(
        height: isCompact ? 146 : 148,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: primary.withValues(alpha: isDark ? .18 : .14),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color: Colors.white.withValues(
                  alpha: media.highContrast ? .72 : .2,
                ),
                width: media.highContrast ? 1.5 : 1,
              ),
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.lerp(primary, const Color(0xff253142), .68)!,
                  Color.lerp(primary, const Color(0xff322c4c), .56)!,
                  Color.lerp(primary, const Color(0xff55425d), .52)!,
                ],
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              mouseCursor: SystemMouseCursors.click,
              hoverColor: Colors.white.withValues(alpha: .08),
              focusColor: Colors.white.withValues(alpha: .12),
              splashColor: Colors.white.withValues(alpha: .14),
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned(
                    right: -28,
                    top: -62,
                    child: Container(
                      width: 190,
                      height: 190,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Colors.white.withValues(alpha: .15),
                            Colors.white.withValues(alpha: 0),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    right: isCompact ? 0 : 20,
                    top: 17,
                    child: _BookArtwork(size: isCompact ? 84 : 106),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      isCompact ? 16 : 20,
                      17,
                      isCompact ? 95 : 136,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'ZHENHE READING',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .8),
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.5,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '打开阅读世界',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: isCompact ? 19 : 21,
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '文字 · 漫画 · 有声 · 离线阅读',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: .77),
                            fontSize: isCompact ? 10 : 12,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          height: 29,
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .94),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '开始阅读',
                                style: TextStyle(
                                  color: Color.lerp(
                                    primary,
                                    const Color(0xff303044),
                                    .65,
                                  ),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.arrow_forward_rounded,
                                size: 15,
                                color: Color.lerp(
                                  primary,
                                  const Color(0xff303044),
                                  .65,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookArtwork extends StatelessWidget {
  const _BookArtwork({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Transform.rotate(
          angle: -math.pi / 10,
          child: _BookCover(
            width: size * .64,
            height: size * .82,
            color: const Color(0xffbf91aa),
          ),
        ),
        Transform.translate(
          offset: Offset(size * .16, size * .04),
          child: Transform.rotate(
            angle: math.pi / 11,
            child: _BookCover(
              width: size * .64,
              height: size * .82,
              color: const Color(0xffeed7b1),
              foreground: const Color(0xff766a65),
            ),
          ),
        ),
      ],
    ),
  );
}

class _BookCover extends StatelessWidget {
  const _BookCover({
    required this.width,
    required this.height,
    required this.color,
    this.foreground = Colors.white,
  });

  final double width, height;
  final Color color, foreground;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(3),
        topRight: Radius.circular(8),
        bottomLeft: Radius.circular(3),
        bottomRight: Radius.circular(8),
      ),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: .27),
          blurRadius: 15,
          offset: const Offset(0, 7),
        ),
      ],
    ),
    child: Stack(
      children: [
        Positioned(
          left: 5,
          top: 0,
          bottom: 0,
          child: Container(width: 2, color: Colors.black.withValues(alpha: .1)),
        ),
        Center(
          child: Icon(
            Icons.auto_stories_rounded,
            size: width * .43,
            color: foreground.withValues(alpha: .9),
          ),
        ),
        Positioned(
          left: width * .25,
          right: width * .25,
          bottom: height * .18,
          child: Container(height: 1, color: foreground.withValues(alpha: .5)),
        ),
      ],
    ),
  );
}
