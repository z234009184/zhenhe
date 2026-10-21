import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../../../design/glass/app_glass_ui.dart';
import '../../../design/colors/app_colors.dart';

/// 阅读表面独立于媒体主题的纯黑背景；强调色仍由应用主题提供。
class ReadingColors {
  ReadingColors({
    required this.dark,
    this.paper = false,
    this.highContrast = false,
  });
  factory ReadingColors.of(BuildContext context, {String? palette}) {
    final dark =
        palette == 'dark' ||
        ((palette == null
                    ? Theme.of(context).brightness
                    : MediaQuery.platformBrightnessOf(context)) ==
                Brightness.dark &&
            palette != 'paper' &&
            palette != 'light');
    return ReadingColors(
      dark: dark,
      paper: palette == 'paper',
      highContrast: MediaQuery.highContrastOf(context),
    );
  }
  final bool dark, paper, highContrast;
  Color get background => dark
      ? const Color(0xff232422)
      : paper
      ? const Color(0xfff1e7d4)
      : const Color(0xfff8f6f1);
  Color get surface => dark
      ? const Color(0xff2e302d)
      : paper
      ? const Color(0xffe8dcc5)
      : const Color(0xfffffdf8);
  Color get foreground => dark
      ? (highContrast ? const Color(0xfff4f1e9) : const Color(0xffdad7ce))
      : const Color(0xff343630);
  Color get secondary =>
      dark ? const Color(0xffaaa99f) : const Color(0xff6c6d63);
  Color get border => foreground.withValues(alpha: highContrast ? .55 : .12);
}

class ReadingActionButton extends StatelessWidget {
  const ReadingActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool primary;
  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        backgroundColor: primary ? AppColors.primary : colors.surface,
        foregroundColor: primary ? Colors.white : colors.foreground,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        shape: const StadiumBorder(),
        side: primary ? BorderSide.none : BorderSide(color: colors.border),
        iconSize: 20,
      ),
      onPressed: onPressed,
      icon: Icon(icon),
      label: Text(label),
    );
  }
}

/// 固定交互层使用已有玻璃实现；辅助功能模式使用实色表面。
class ReadingControlSurface extends StatelessWidget {
  const ReadingControlSurface({
    super.key,
    required this.colors,
    required this.child,
  });
  final ReadingColors colors;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: child,
    );
    if (AppGlassPlatform.useNative ||
        MediaQuery.highContrastOf(context) ||
        MediaQuery.accessibleNavigationOf(context) ||
        MediaQuery.disableAnimationsOf(context)) {
      return Material(
        color: colors.surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return GlassContainer(
      shape: const LiquidRoundedRectangle(borderRadius: 24),
      quality: GlassQuality.standard,
      useOwnLayer: true,
      settings: LiquidGlassSettings(
        glassColor: colors.surface.withValues(alpha: .92),
      ),
      child: content,
    );
  }
}
