import 'package:flutter/material.dart';

import 'zh_colors.dart';

/// 六级文字样式，字体由系统与主题提供。
///
/// 行高大于 1 时额外行距上下均分，避免中文在按钮、标签中视觉偏上。
class ZhTypography {
  static TextStyle display(ZhColors c) => TextStyle(
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.3,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textPrimary,
  );

  static TextStyle title(ZhColors c) => TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.3,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textPrimary,
  );

  static TextStyle headline(ZhColors c) => TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w600,
    height: 1.3,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textPrimary,
  );

  static TextStyle body(ZhColors c) => TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    height: 1.5,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textPrimary,
  );

  static TextStyle callout(ZhColors c) => TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textSecondary,
  );

  static TextStyle caption(ZhColors c) => TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w400,
    height: 1.5,
    leadingDistribution: TextLeadingDistribution.even,
    color: c.textSecondary,
  );
}
