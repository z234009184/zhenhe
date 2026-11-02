import 'dart:ui';

import 'package:flutter/material.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';
import 'zh_icon_button.dart';

class ZhNavigationBar extends StatefulWidget implements PreferredSizeWidget {
  const ZhNavigationBar({
    super.key,
    this.title,
    this.showBack = true,
    this.onBack,
    this.actions = const [],
    this.scrollController,
  });

  final String? title;
  final bool showBack;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final ScrollController? scrollController;

  @override
  Size get preferredSize => const Size.fromHeight(ZhSize.navBar);

  @override
  State<ZhNavigationBar> createState() => _ZhNavigationBarState();
}

class _ZhNavigationBarState extends State<ZhNavigationBar> {
  bool _scrolled = false;

  bool get _hasScrolled =>
      widget.scrollController?.hasClients == true &&
      widget.scrollController!.positions.any((position) => position.pixels > 0);

  @override
  void initState() {
    super.initState();
    _scrolled = _hasScrolled;
    widget.scrollController?.addListener(_onScroll);
    _syncAfterLayout();
  }

  void _syncAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });
  }

  void _onScroll() {
    final scrolled = _hasScrolled;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  @override
  void didUpdateWidget(covariant ZhNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.scrollController != widget.scrollController) {
      oldWidget.scrollController?.removeListener(_onScroll);
      widget.scrollController?.addListener(_onScroll);
      _scrolled = _hasScrolled;
      _syncAfterLayout();
    }
  }

  @override
  void dispose() {
    widget.scrollController?.removeListener(_onScroll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 一级页面（不可返回且未指定 onBack）不显示返回按钮。
    final showBackButton =
        widget.showBack &&
        (widget.onBack != null || (ModalRoute.of(context)?.canPop ?? false));
    final c = ZhColors.of(context);
    final content = Material(
      color: _scrolled
          ? c.bg.withValues(alpha: ZhBlur.overlayOpacity)
          : Colors.transparent,
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: ZhSize.navBar,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ZhSpace.sm),
            child: Row(
              children: [
                if (showBackButton)
                  ZhIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed:
                        widget.onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      widget.title ?? '',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: ZhTypography.title(c),
                    ),
                  ),
                ),
                ...widget.actions,
              ],
            ),
          ),
        ),
      ),
    );
    return ClipRect(
      child: _scrolled
          ? BackdropFilter(
              filter: ImageFilter.blur(
                sigmaX: ZhBlur.sigma,
                sigmaY: ZhBlur.sigma,
              ),
              child: content,
            )
          : content,
    );
  }
}
