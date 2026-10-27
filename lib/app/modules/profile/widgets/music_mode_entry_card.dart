import 'package:flutter/material.dart';

import '../../../design/colors/app_colors.dart';

/// 个人中心里的音乐模式主入口。
///
/// 组件只负责展示和收集点击，不初始化音乐服务，也不持有业务状态。
class MusicModeEntryCard extends StatelessWidget {
  const MusicModeEntryCard({
    super.key,
    required this.isVip,
    required this.onTap,
  });

  final bool isVip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final highContrast = mediaQuery.highContrast;

    return Align(
      alignment: Alignment.center,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 840),
        child: SizedBox(
          width: double.infinity,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isCompact = constraints.maxWidth < 360;
              final isWide = constraints.maxWidth >= 700;
              final cardHeight = isWide ? 152.0 : (isCompact ? 146.0 : 148.0);
              final recordSize = isWide ? 102.0 : (isCompact ? 76.0 : 90.0);

              return TweenAnimationBuilder<double>(
                duration: mediaQuery.disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                tween: Tween<double>(begin: 0, end: 1),
                builder: (context, value, child) {
                  return Opacity(
                    opacity: value,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - value)),
                      child: child,
                    ),
                  );
                },
                child: Semantics(
                  button: true,
                  label: isVip ? '进入帧盒文音音乐模式' : '解锁帧盒文音音乐模式，VIP 专属',
                  child: Container(
                    height: cardHeight,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(
                        color: Colors.white.withValues(
                          alpha: highContrast ? 0.72 : 0.22,
                        ),
                        width: highContrast ? 1.5 : 1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(
                            alpha: isDark ? 0.24 : 0.2,
                          ),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(22),
                      clipBehavior: Clip.antiAlias,
                      child: Ink(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: _gradientColors(isDark),
                          ),
                        ),
                        child: InkWell(
                          onTap: onTap,
                          borderRadius: BorderRadius.circular(22),
                          mouseCursor: SystemMouseCursors.click,
                          hoverColor: Colors.white.withValues(alpha: 0.08),
                          focusColor: Colors.white.withValues(alpha: 0.12),
                          splashColor: Colors.white.withValues(alpha: 0.14),
                          child: Stack(
                            clipBehavior: Clip.hardEdge,
                            children: [
                              const Positioned(
                                top: -36,
                                left: -22,
                                child: _GlowOrb(size: 110, opacity: 0.1),
                              ),
                              Positioned(
                                right: isCompact ? -14 : 8,
                                top: (cardHeight - recordSize) / 2,
                                child: _VinylRecord(size: recordSize),
                              ),
                              Positioned(
                                right: isCompact ? 52 : 78,
                                top: 18,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  size: isCompact ? 18 : 21,
                                  color: Colors.white.withValues(alpha: 0.62),
                                ),
                              ),
                              Positioned(
                                right: isCompact ? 10 : 24,
                                bottom: 14,
                                child: Icon(
                                  Icons.music_note_rounded,
                                  size: isCompact ? 14 : 17,
                                  color: Colors.white.withValues(alpha: 0.38),
                                ),
                              ),
                              Align(
                                alignment: Alignment.center,
                                child: Padding(
                                  padding: EdgeInsets.fromLTRB(
                                    isCompact ? 16 : 20,
                                    12,
                                    recordSize + (isCompact ? 2 : 24),
                                    12,
                                  ),
                                  child: _CardContent(
                                    isVip: isVip,
                                    isCompact: isCompact,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  List<Color> _gradientColors(bool isDark) {
    final start = Color.lerp(
      AppColors.primary,
      isDark ? const Color(0xFF24133F) : const Color(0xFF4D3DB6),
      isDark ? 0.58 : 0.42,
    )!;
    final middle = Color.lerp(
      AppColors.primary,
      const Color(0xFF7638A5),
      0.58,
    )!;
    final end = Color.lerp(
      AppColors.secondary,
      isDark ? const Color(0xFF92265F) : const Color(0xFFC53E7B),
      isDark ? 0.72 : 0.82,
    )!;
    return [start, middle, end];
  }
}

class _CardContent extends StatelessWidget {
  const _CardContent({required this.isVip, required this.isCompact});

  final bool isVip;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisSize: MainAxisSize.max,
          children: [
            Text(
              'ZHENHE MUSIC',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.78),
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
              ),
              child: Text(
                isVip ? 'VIP 尊享' : 'VIP 专属',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 9,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          '打开音乐模式',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white,
            fontSize: isCompact ? 19 : 21,
            height: 1.1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '热歌榜 · 多平台搜索 · 收藏与下载',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.75),
            fontSize: isCompact ? 11 : 12,
            height: 1.25,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 29,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.94),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isVip ? '进入音乐世界' : '解锁音乐',
                style: const TextStyle(
                  color: Color(0xFF5B287F),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(
                Icons.arrow_forward_rounded,
                size: 15,
                color: Color(0xFF5B287F),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VinylRecord extends StatelessWidget {
  const _VinylRecord({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.32),
            blurRadius: 18,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: CustomPaint(
        painter: const _VinylPainter(),
        child: Center(
          child: Container(
            width: size * 0.31,
            height: size * 0.31,
            padding: EdgeInsets.all(size * 0.055),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFFFFC5DF), Color(0xFF8E5DF2)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              border: Border.all(color: Colors.white.withValues(alpha: 0.58)),
            ),
            child: Image.asset(
              'assets/images/app_logo.png',
              excludeFromSemantics: true,
            ),
          ),
        ),
      ),
    );
  }
}

class _VinylPainter extends CustomPainter {
  const _VinylPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final outerRect = Rect.fromCircle(center: center, radius: radius);

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFF33313B), Color(0xFF17151C), Color(0xFF070609)],
          stops: [0, 0.62, 1],
        ).createShader(outerRect),
    );

    final groovePaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.11)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    for (final factor in [0.88, 0.72, 0.57, 0.43]) {
      canvas.drawCircle(center, radius * factor, groovePaint);
    }

    final shinePaint = Paint()
      ..shader = SweepGradient(
        colors: [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.16),
          Colors.transparent,
          Colors.white.withValues(alpha: 0.07),
          Colors.transparent,
        ],
        stops: const [0, 0.16, 0.3, 0.62, 0.78],
      ).createShader(outerRect);
    canvas.drawCircle(center, radius, shinePaint);
  }

  @override
  bool shouldRepaint(covariant _VinylPainter oldDelegate) => false;
}

class _GlowOrb extends StatelessWidget {
  const _GlowOrb({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}
