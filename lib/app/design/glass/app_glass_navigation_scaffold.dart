import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:zhenhe/app/common/liquid_glass_widget.dart';
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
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
  final AdaptiveAppBarAction? trailingAction;

  @override
  Widget build(BuildContext context) {
    if (AppGlassPlatform.useNative) {
      return AdaptiveScaffold(
        appBar: AdaptiveAppBar(
          title: title,
          useNativeToolbar: true,
          actions: trailingAction == null ? null : [trailingAction!],
        ),
        body: ColoredBox(color: backgroundColor, child: body),
      );
    }
    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(title),
        centerTitle: true,
        toolbarHeight: 72,
        leadingWidth: 72,
        leading: const Center(child: AppGlassBackButton()),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          if (trailingAction != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: LiquidGlassButton(
                isNavigationAction: true,
                icon: trailingAction!.icon,
                semanticLabel: trailingAction!.effectiveLabel,
                onTap: trailingAction!.onPressed,
              ),
            ),
        ],
      ),
      body: body,
    );
  }
}
