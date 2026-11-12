import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:palette_generator_master/palette_generator_master.dart';

import '../../../design/colors/color_font.dart';

abstract final class MusicLayout {
  static const double wideBreakpoint = 700;
  static const double maxContentWidth = 1280;

  static bool isWide(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= wideBreakpoint;
}

abstract final class MusicVisuals {
  static BorderRadius get cardRadius => BorderRadius.circular(24);
  static BorderRadius get compactRadius => BorderRadius.circular(16);

  static Color surface(BuildContext context, {double alpha = 0.82}) {
    final highContrast = MediaQuery.highContrastOf(context);
    return AppColors.cardBackground.withValues(alpha: highContrast ? 1 : alpha);
  }

  static Border cardBorder(BuildContext context) => Border.all(
    color: MediaQuery.highContrastOf(context)
        ? AppColors.textSecondary
        : AppColors.divider.withValues(alpha: 0.22),
  );
}

/// 以应用主题保证可读性、以当前封面主色提供低强度氛围的背景。
class MusicAmbientBackground extends StatefulWidget {
  const MusicAmbientBackground({
    super.key,
    required this.child,
    this.coverUrl,
    this.accent,
    this.intensity = 1,
    this.immersive = false,
  });

  final Widget child;
  final String? coverUrl;

  /// 浏览页面可指定频道色；播放页默认继续使用封面取色。
  final Color? accent;
  final double intensity;
  final bool immersive;

  @override
  State<MusicAmbientBackground> createState() => _MusicAmbientBackgroundState();
}

class _MusicAmbientBackgroundState extends State<MusicAmbientBackground> {
  static final Map<String, Color> _paletteCache = {};

  Color? _accent;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _loadPalette();
  }

  @override
  void didUpdateWidget(covariant MusicAmbientBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coverUrl != widget.coverUrl) _loadPalette();
  }

  Future<void> _loadPalette() async {
    final generation = ++_generation;
    final url = widget.coverUrl;
    if (url == null || url.isEmpty) {
      if (mounted) setState(() => _accent = null);
      return;
    }

    final cached = _paletteCache[url];
    if (cached != null) {
      if (mounted) setState(() => _accent = cached);
      return;
    }

    try {
      final palette = await PaletteGeneratorMaster.fromImageProvider(
        NetworkImage(url),
        size: const Size(96, 96),
        maximumColorCount: 10,
        timeout: const Duration(seconds: 5),
      );
      final color = palette.vibrantColor?.color ?? palette.dominantColor?.color;
      if (color == null || generation != _generation || !mounted) return;
      _paletteCache[url] = color;
      setState(() => _accent = color);
    } catch (_) {
      if (generation == _generation && mounted) {
        setState(() => _accent = null);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent =
        widget.accent ??
        _accent ??
        (widget.immersive ? const Color(0xFF424650) : AppColors.primary);
    final base = widget.immersive
        ? const Color(0xFF15161A)
        : AppColors.background;
    final dark =
        widget.immersive || Theme.of(context).brightness == Brightness.dark;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final alpha = (dark ? 0.24 : 0.14) * widget.intensity;

    return AnimatedContainer(
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 500),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: base,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: alpha), base),
            base,
            Color.alphaBlend(
              (widget.immersive ? accent : widget.accent ?? AppColors.primary)
                  .withValues(alpha: alpha * 0.55),
              base,
            ),
          ],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            top: -120,
            right: -80,
            child: IgnorePointer(
              child: ImageFiltered(
                imageFilter: ImageFilter.blur(sigmaX: 55, sigmaY: 55),
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: accent.withValues(alpha: alpha),
                  ),
                ),
              ),
            ),
          ),
          widget.child,
        ],
      ),
    );
  }
}

class MusicGlassSurface extends StatelessWidget {
  const MusicGlassSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.margin,
    this.borderRadius,
    this.onTap,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry? margin;
  final BorderRadius? borderRadius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? MusicVisuals.cardRadius;
    final content = Container(
      margin: margin,
      decoration: BoxDecoration(
        color: MusicVisuals.surface(context),
        borderRadius: radius,
        border: MusicVisuals.cardBorder(context),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask.withValues(alpha: 0.09),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );

    if (onTap == null) return content;
    return Semantics(button: true, child: content);
  }
}

class MusicEmptyState extends StatelessWidget {
  const MusicEmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 30, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(title, style: AppTextStyle.headlineSmall),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 18),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
