import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/design/typography/app_text_styles.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// 唯一的平台视觉分流。未知 iOS 版本按 Flutter 玻璃路径处理。
class AppGlassPlatform {
  const AppGlassPlatform._();

  static bool get useNative => AppUtil.isNativeLiquidGlassAvailable();
}

/// 交互表面使用中性深色玻璃；主题主色只用于轻微的强调效果。
class AppGlassTheme {
  const AppGlassTheme._();

  static const Color controlSurface = Color(0x6611161E);
  static const Color controlForeground = Colors.white;
  static const Color controlMuted = Color(0xBFFFFFFF);

  /// 底栏透镜轻微增强折射与边缘高光，沿用 standard 且不增加模糊。
  static const bottomNavigationLens = LiquidGlassSettings(
    thickness: 32,
    refractiveIndex: 1.13,
    lightIntensity: 2.1,
    ambientRim: 0.12,
  );

  /// 底栏随页面明暗模式切换，浅色模式使用黑色以保持清晰。
  static Color bottomNavigationUnselected(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
      ? controlMuted
      : Colors.black;

  static GlassThemeData get data {
    return GlassThemeData(
      light: GlassThemeVariant(
        settings: const GlassThemeSettings(
          glassColor: controlSurface,
          blur: 8,
          lightIntensity: 0.25,
          ambientStrength: 0,
        ),
        quality: GlassQuality.standard,
        glowColors: GlassGlowColors(primary: AppColors.primary),
      ),
      dark: GlassThemeVariant(
        settings: const GlassThemeSettings(
          glassColor: controlSurface,
          blur: 8,
          lightIntensity: 0.25,
          ambientStrength: 0,
        ),
        quality: GlassQuality.standard,
        glowColors: GlassGlowColors(primary: AppColors.primary),
      ),
      brightness: ThemeManager.currentBrightness.value,
    );
  }
}

/// 保留认证页原有渐变，避免为静态背景启用纹理采样。
class AuthGlassPage extends StatelessWidget {
  const AuthGlassPage({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final background = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.background,
            AppColors.primary.withValues(alpha: 0.05),
            AppColors.background,
          ],
        ),
      ),
    );

    if (AppGlassPlatform.useNative) {
      return Stack(
        children: [
          Positioned.fill(child: background),
          child,
        ],
      );
    }
    return GlassPage(
      background: background,
      enableBackgroundSampling: false,
      child: child,
    );
  }
}

/// 小尺寸玻璃外形保留至少 44×44 的点击区域；内部按钮负责焦点与按压动效。
class AppGlassButtonHitTarget extends StatelessWidget {
  const AppGlassButtonHitTarget({super.key, required this.child, this.onTap});

  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    excludeFromSemantics: true,
    onTap: onTap,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );
}

class AppGlassBackButton extends StatelessWidget {
  const AppGlassBackButton({
    super.key,
    this.onTap,
    this.color,
    this.tint,
    this.semanticLabel = '返回',
    this.size = 36,
  });

  final VoidCallback? onTap;
  final Color? color;
  final Color? tint;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) {
    final action = onTap ?? Get.back;
    return AppGlassButtonHitTarget(onTap: action, child: _buildButton(action));
  }

  Widget _buildButton(VoidCallback action) {
    if (AppGlassPlatform.useNative) {
      return Tooltip(
        message: semanticLabel,
        child: AdaptiveButton.sfSymbol(
          onPressed: action,
          sfSymbol: SFSymbol('chevron.left', size: 22, color: color),
          style: AdaptiveButtonStyle.glass,
          color: tint ?? AppGlassTheme.controlSurface,
          minSize: Size(size, size),
        ),
      );
    }
    return Tooltip(
      message: semanticLabel,
      child: GlassButton(
        icon: const Icon(Icons.chevron_left_rounded),
        iconSize: 28,
        onTap: action,
        label: semanticLabel,
        width: size,
        height: size,
        interactionScale: 1.12,
        stretch: 0.15,
        quality: GlassQuality.standard,
        useOwnLayer: true,
        iconColor: color ?? AppGlassTheme.controlForeground,
        glowColor: tint ?? AppGlassTheme.controlMuted,
      ),
    );
  }
}

class AppGlassSegmentedControl extends StatelessWidget {
  const AppGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> labels;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    if (AppGlassPlatform.useNative) {
      return AdaptiveSegmentedControl(
        labels: labels,
        selectedIndex: selectedIndex,
        onValueChanged: onSelected,
        color: AppColors.primary,
        height: 44,
      );
    }
    return SizedBox(
      height: 44,
      child: Stack(
        children: [
          Positioned.fill(
            child: ExcludeSemantics(
              child: IgnorePointer(
                child: GlassSegmentedControl(
                  segments: labels
                      .map((label) => GlassSegment(label: label))
                      .toList(),
                  selectedIndex: selectedIndex,
                  onSegmentSelected: onSelected,
                  height: 44,
                  quality: GlassQuality.standard,
                  backgroundColor: AppGlassTheme.controlSurface,
                  indicatorColor: const Color(0xB311161E),
                  selectedTextStyle: AppTextStyles.labelMedium.copyWith(
                    color: AppGlassTheme.controlForeground,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedTextStyle: AppTextStyles.labelMedium.copyWith(
                    color: AppGlassTheme.controlMuted,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Row(
              children: [
                for (var index = 0; index < labels.length; index++)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: index == selectedIndex,
                      label: labels[index],
                      child: TextButton(
                        onPressed: () => onSelected(index),
                        style: TextButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          overlayColor: Colors.transparent,
                          splashFactory: NoSplash.splashFactory,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
