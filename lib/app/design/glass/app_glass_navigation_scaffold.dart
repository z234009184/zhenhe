import 'package:zhenhe/app/design/components/zh_nav_action.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:flutter/material.dart';

/// 带固定标题栏的页面外框。内容页面逐批迁入，不改变页面内部业务状态。
class AppGlassNavigationScaffold extends StatelessWidget {
  const AppGlassNavigationScaffold({
    super.key,
    required this.title,
    required this.body,
    required this.backgroundColor,
    this.trailingAction,
  });

  final String title;
  final Widget body;
  final Color backgroundColor;
  final ZhNavAction? trailingAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: ZhNavigationBar(
        title: title,
        actions: [
          if (trailingAction != null)
            ZhIconButton(
              icon: trailingAction!.icon,
              tooltip: trailingAction!.label,
              onPressed: trailingAction!.onPressed,
            ),
        ],
      ),
      body: body,
    );
  }
}
