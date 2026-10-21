import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// 将应用内选择的显示外观传递给 Flutter 与原生平台视图。
class AppAppearanceScope extends StatelessWidget {
  const AppAppearanceScope({
    super.key,
    required this.brightness,
    required this.systemUiOverlayStyle,
    required this.child,
  });

  final Brightness brightness;
  final SystemUiOverlayStyle systemUiOverlayStyle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemUiOverlayStyle,
      child: MediaQuery(
        data: mediaQuery.copyWith(platformBrightness: brightness),
        child: child,
      ),
    );
  }
}
