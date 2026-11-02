import 'package:flutter/material.dart';

import 'zh_colors.dart';

/// 六级文字样式，字体由系统与主题提供。
class ZhTypography {
  static TextStyle display(ZhColors c) => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: c.textPrimary,
  );

  static TextStyle title(ZhColors c) => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: c.textPrimary,
  );

  static TextStyle headline(ZhColors c) => TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
    color: c.textPrimary,
  );

  static TextStyle body(ZhColors c) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: c.textPrimary,
  );

  static TextStyle callout(ZhColors c) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: c.textSecondary,
  );

  static TextStyle caption(ZhColors c) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
    color: c.textSecondary,
  );
}
