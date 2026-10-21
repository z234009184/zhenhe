import 'package:flutter/material.dart';

/// 布局工具类
///
/// 提供常用的布局组件和工具方法，帮助解决常见的布局问题。
/// 包括防止溢出的Row、Column组件，以及常用的布局模式。
class LayoutUtil {
  /// 创建安全的Row组件，自动处理溢出问题
  ///
  /// [children] 子组件列表
  /// [mainAxisAlignment] 主轴对齐方式
  /// [crossAxisAlignment] 交叉轴对齐方式
  /// [mainAxisSize] 主轴大小
  /// [textDirection] 文本方向
  /// [verticalDirection] 垂直方向
  /// [textBaseline] 文本基线
  static Widget safeRow({
    required List<Widget> children,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
    MainAxisSize mainAxisSize = MainAxisSize.max,
    TextDirection? textDirection,
    VerticalDirection verticalDirection = VerticalDirection.down,
    TextBaseline? textBaseline,
  }) {
    return Row(
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: mainAxisSize,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
      textBaseline: textBaseline,
      children: _wrapChildrenWithFlex(children),
    );
  }

  /// 创建安全的Column组件，自动处理溢出问题
  ///
  /// [children] 子组件列表
  /// [mainAxisAlignment] 主轴对齐方式
  /// [crossAxisAlignment] 交叉轴对齐方式
  /// [mainAxisSize] 主轴大小
  /// [textDirection] 文本方向
  /// [verticalDirection] 垂直方向
  /// [textBaseline] 文本基线
  static Widget safeColumn({
    required List<Widget> children,
    MainAxisAlignment mainAxisAlignment = MainAxisAlignment.start,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.center,
    MainAxisSize mainAxisSize = MainAxisSize.max,
    TextDirection? textDirection,
    VerticalDirection verticalDirection = VerticalDirection.down,
    TextBaseline? textBaseline,
  }) {
    return Column(
      mainAxisAlignment: mainAxisAlignment,
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: mainAxisSize,
      textDirection: textDirection,
      verticalDirection: verticalDirection,
      textBaseline: textBaseline,
      children: _wrapChildrenWithFlex(children),
    );
  }

  /// 包装子组件，为文本组件添加Flexible包装
  static List<Widget> _wrapChildrenWithFlex(List<Widget> children) {
    return children.map((child) {
      // 如果子组件是Text且没有父级Flexible/Expanded包装，则添加Flexible
      if (child is Text && !_hasFlexParent(child)) {
        return Flexible(child: child);
      }
      return child;
    }).toList();
  }

  /// 检查组件是否有Flex父级包装
  static bool _hasFlexParent(Widget widget) {
    // 这里简化处理，实际项目中可能需要更复杂的检查
    return false;
  }

  /// 创建带溢出处理的文本组件
  ///
  /// [text] 文本内容
  /// [style] 文本样式
  /// [maxLines] 最大行数
  /// [overflow] 溢出处理方式
  /// [textAlign] 文本对齐方式
  /// [softWrap] 是否软换行
  static Widget safeText(
    String text, {
    TextStyle? style,
    int? maxLines,
    TextOverflow overflow = TextOverflow.ellipsis,
    TextAlign textAlign = TextAlign.start,
    bool softWrap = true,
  }) {
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
      softWrap: softWrap,
    );
  }

  /// 创建带溢出处理的富文本组件
  ///
  /// [textSpan] 富文本内容
  /// [maxLines] 最大行数
  /// [overflow] 溢出处理方式
  /// [textAlign] 文本对齐方式
  /// [softWrap] 是否软换行
  static Widget safeRichText(
    TextSpan textSpan, {
    int? maxLines,
    TextOverflow overflow = TextOverflow.ellipsis,
    TextAlign textAlign = TextAlign.start,
    bool softWrap = true,
  }) {
    return RichText(
      text: textSpan,
      maxLines: maxLines,
      overflow: overflow,
      textAlign: textAlign,
      softWrap: softWrap,
    );
  }

  /// 创建带溢出处理的图标和文本组合
  ///
  /// [icon] 图标
  /// [text] 文本内容
  /// [spacing] 图标和文本之间的间距
  /// [style] 文本样式
  /// [maxLines] 最大行数
  /// [overflow] 溢出处理方式
  static Widget iconText({
    required Widget icon,
    required String text,
    double spacing = 8.0,
    TextStyle? style,
    int? maxLines,
    TextOverflow overflow = TextOverflow.ellipsis,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        icon,
        SizedBox(width: spacing),
        Flexible(
          child: safeText(
            text,
            style: style,
            maxLines: maxLines,
            overflow: overflow,
          ),
        ),
      ],
    );
  }

  /// 创建带溢出处理的评分组件
  ///
  /// [rating] 评分值
  /// [itemBuilder] 评分项构建器
  /// [itemCount] 评分项数量
  /// [itemSize] 评分项大小
  /// [direction] 评分方向
  /// [text] 评分文本
  /// [textStyle] 文本样式
  /// [spacing] 评分和文本之间的间距
  static Widget safeRatingBar({
    required double rating,
    required Widget Function(BuildContext, int) itemBuilder,
    required int itemCount,
    required double itemSize,
    required Axis direction,
    String? text,
    TextStyle? textStyle,
    double spacing = 4.0,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 这里需要根据实际的评分组件库来调整
        // 例如使用flutter_rating_bar库
        SizedBox(
          width: itemSize * itemCount,
          height: itemSize,
          child: ListView.builder(
            scrollDirection: direction,
            itemCount: itemCount,
            itemBuilder: itemBuilder,
          ),
        ),
        if (text != null) ...[
          SizedBox(width: spacing),
          Flexible(
            child: safeText(
              text,
              style: textStyle,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }

  /// 创建响应式布局容器
  ///
  /// [child] 子组件
  /// [maxWidth] 最大宽度
  /// [minWidth] 最小宽度
  /// [maxHeight] 最大高度
  /// [minHeight] 最小高度
  /// [padding] 内边距
  /// [margin] 外边距
  /// [decoration] 装饰
  static Widget responsiveContainer({
    required Widget child,
    double? maxWidth,
    double? minWidth,
    double? maxHeight,
    double? minHeight,
    EdgeInsetsGeometry? padding,
    EdgeInsetsGeometry? margin,
    Decoration? decoration,
  }) {
    return Container(
      constraints: BoxConstraints(
        maxWidth: maxWidth ?? double.infinity,
        minWidth: minWidth ?? 0,
        maxHeight: maxHeight ?? double.infinity,
        minHeight: minHeight ?? 0,
      ),
      padding: padding,
      margin: margin,
      decoration: decoration,
      child: child,
    );
  }

  /// 创建带滚动处理的列表项
  ///
  /// [children] 子组件列表
  /// [scrollDirection] 滚动方向
  /// [physics] 滚动物理效果
  /// [shrinkWrap] 是否收缩包装
  /// [padding] 内边距
  static Widget safeListView({
    required List<Widget> children,
    Axis scrollDirection = Axis.vertical,
    ScrollPhysics? physics,
    bool shrinkWrap = false,
    EdgeInsetsGeometry? padding,
  }) {
    return ListView(
      scrollDirection: scrollDirection,
      physics: physics,
      shrinkWrap: shrinkWrap,
      padding: padding,
      children: children,
    );
  }

  /// 创建带溢出处理的网格布局
  ///
  /// [children] 子组件列表
  /// [crossAxisCount] 交叉轴数量
  /// [crossAxisSpacing] 交叉轴间距
  /// [mainAxisSpacing] 主轴间距
  /// [childAspectRatio] 子组件宽高比
  /// [crossAxisCount] 交叉轴数量
  static Widget safeGridView({
    required List<Widget> children,
    required int crossAxisCount,
    double crossAxisSpacing = 0.0,
    double mainAxisSpacing = 0.0,
    double childAspectRatio = 1.0,
  }) {
    return GridView.count(
      crossAxisCount: crossAxisCount,
      crossAxisSpacing: crossAxisSpacing,
      mainAxisSpacing: mainAxisSpacing,
      childAspectRatio: childAspectRatio,
      children: children,
    );
  }

  /// 检查布局约束是否会导致溢出
  ///
  /// [constraints] 布局约束
  /// [childSize] 子组件大小
  static bool wouldOverflow(BoxConstraints constraints, Size childSize) {
    return childSize.width > constraints.maxWidth ||
        childSize.height > constraints.maxHeight;
  }

  /// 获取安全的文本大小
  ///
  /// [text] 文本内容
  /// [style] 文本样式
  /// [maxWidth] 最大宽度
  /// [maxLines] 最大行数
  static Size getTextSize(
    String text,
    TextStyle style, {
    double? maxWidth,
    int? maxLines,
  }) {
    final textPainter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: maxLines,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout(maxWidth: maxWidth ?? double.infinity);
    return textPainter.size;
  }
}
