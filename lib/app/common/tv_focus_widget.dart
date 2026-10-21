import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../design/colors/app_colors.dart';

/// TV焦点组件
/// 为TV端提供焦点管理和视觉反馈
class TVFocusableWidget extends StatefulWidget {
  final Widget child;
  final VoidCallback? onFocus;
  final VoidCallback? onSelect;
  final VoidCallback? onKeyEvent;
  final bool autofocus;
  final bool canFocus;
  final EdgeInsets? focusPadding;
  final Color? focusColor;
  final double? focusBorderRadius;
  final double? focusBorderWidth;
  final Duration? focusAnimationDuration;

  const TVFocusableWidget({
    super.key,
    required this.child,
    this.onFocus,
    this.onSelect,
    this.onKeyEvent,
    this.autofocus = false,
    this.canFocus = true,
    this.focusPadding,
    this.focusColor,
    this.focusBorderRadius,
    this.focusBorderWidth,
    this.focusAnimationDuration,
  });

  @override
  State<TVFocusableWidget> createState() => _TVFocusableWidgetState();
}

class _TVFocusableWidgetState extends State<TVFocusableWidget>
    with SingleTickerProviderStateMixin {
  late FocusNode _focusNode;
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<Color?> _colorAnimation;

  bool _hasFocus = false;
  bool _isPressed = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _animationController = AnimationController(
      duration:
          widget.focusAnimationDuration ?? const Duration(milliseconds: 200),
      vsync: this,
    );

    _scaleAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _colorAnimation = ColorTween(
      begin: Colors.transparent,
      end: (widget.focusColor ?? AppColors.primary).withOpacity(0.2),
    ).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    _focusNode.addListener(_onFocusChange);

    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    _animationController.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus != _hasFocus) {
      setState(() {
        _hasFocus = _focusNode.hasFocus;
      });

      if (_hasFocus) {
        _animationController.forward();
        widget.onFocus?.call();
      } else {
        _animationController.reverse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _focusNode,
      canRequestFocus: widget.canFocus,
      onKeyEvent: (node, event) {
        if (widget.onKeyEvent != null) {
          widget.onKeyEvent!();
          return KeyEventResult.handled;
        }

        // 处理选择事件
        if (event is KeyDownEvent) {
          if (event.logicalKey == LogicalKeyboardKey.enter ||
              event.logicalKey == LogicalKeyboardKey.space) {
            _handleSelect();
            return KeyEventResult.handled;
          }
        }

        return KeyEventResult.ignored;
      },
      child: GestureDetector(
        onTap: () {
          if (widget.canFocus) {
            _focusNode.requestFocus();
          }
          _handleSelect();
        },
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Transform.scale(
              scale: _scaleAnimation.value,
              child: AnimatedContainer(
                duration:
                    widget.focusAnimationDuration ??
                    const Duration(milliseconds: 200),
                padding:
                    _hasFocus
                        ? (widget.focusPadding ?? const EdgeInsets.all(4))
                        : EdgeInsets.zero,
                decoration: BoxDecoration(
                  color: _colorAnimation.value,
                  borderRadius: BorderRadius.circular(
                    widget.focusBorderRadius ?? 8.0,
                  ),
                  border:
                      _hasFocus
                          ? Border.all(
                            color: widget.focusColor ?? AppColors.primary,
                            width: widget.focusBorderWidth ?? 2.0,
                          )
                          : null,
                  boxShadow:
                      _hasFocus
                          ? [
                            BoxShadow(
                              color: (widget.focusColor ?? AppColors.primary)
                                  .withOpacity(0.3),
                              blurRadius: 8,
                              spreadRadius: 2,
                            ),
                          ]
                          : null,
                ),
                child: widget.child,
              ),
            );
          },
        ),
      ),
    );
  }

  void _handleSelect() {
    if (_isPressed) return;

    setState(() {
      _isPressed = true;
    });

    // 触觉反馈
    HapticFeedback.lightImpact();

    // 执行选择回调
    widget.onSelect?.call();

    // 重置按下状态
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() {
          _isPressed = false;
        });
      }
    });
  }
}

/// TV输入框组件
/// 专门为TV端设计的输入框，支持遥控器输入
class TVInputField extends StatefulWidget {
  final TextEditingController? controller;
  final String? hintText;
  final IconData? icon;
  final bool obscureText;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final bool autofocus;
  final Color? backgroundColor;
  final Color? textColor;
  final Color? hintColor;
  final Color? iconColor;
  final double? borderRadius;
  final EdgeInsets? padding;

  const TVInputField({
    super.key,
    this.controller,
    this.hintText,
    this.icon,
    this.obscureText = false,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.backgroundColor,
    this.textColor,
    this.hintColor,
    this.iconColor,
    this.borderRadius,
    this.padding,
  });

  @override
  State<TVInputField> createState() => _TVInputFieldState();
}

class _TVInputFieldState extends State<TVInputField> {
  late FocusNode _focusNode;
  bool _hasFocus = false;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _focusNode.addListener(_onFocusChange);

    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    setState(() {
      _hasFocus = _focusNode.hasFocus;
    });
  }

  @override
  Widget build(BuildContext context) {
    return TVFocusableWidget(
      autofocus: widget.autofocus,
      onSelect: () {
        _focusNode.requestFocus();
        // 显示虚拟键盘
        _showVirtualKeyboard();
      },
      child: Container(
        padding:
            widget.padding ??
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: widget.backgroundColor ?? AppColors.divider,
          borderRadius: BorderRadius.circular(widget.borderRadius ?? 8),
          border:
              _hasFocus ? Border.all(color: AppColors.primary, width: 2) : null,
        ),
        child: Row(
          children: [
            if (widget.icon != null) ...[
              Icon(
                widget.icon,
                color: widget.iconColor ?? AppColors.primary,
                size: 20,
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                obscureText: widget.obscureText,
                keyboardType: widget.keyboardType,
                onChanged: widget.onChanged,
                onSubmitted: (_) => widget.onSubmitted?.call(),
                style: TextStyle(
                  color: widget.textColor ?? AppColors.textPrimary,
                  fontSize: 16,
                ),
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  hintStyle: TextStyle(
                    color: widget.hintColor ?? AppColors.textSecondary,
                  ),
                  border: InputBorder.none,
                  isDense: true,
                ),
              ),
            ),
            if (_hasFocus)
              Icon(Icons.keyboard, color: AppColors.primary, size: 16),
          ],
        ),
      ),
    );
  }

  void _showVirtualKeyboard() {
    // TODO: 实现虚拟键盘
    // 这里可以显示一个虚拟键盘对话框
    Get.dialog(
      AlertDialog(
        title: const Text('虚拟键盘'),
        content: const Text('虚拟键盘功能待实现'),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('关闭')),
        ],
      ),
    );
  }
}

/// TV按钮组件
/// 专门为TV端设计的按钮，支持焦点导航
class TVButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final bool autofocus;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? focusColor;
  final EdgeInsets? padding;
  final double? borderRadius;
  final double? minHeight;
  final bool isLoading;

  const TVButton({
    super.key,
    required this.child,
    this.onPressed,
    this.autofocus = false,
    this.backgroundColor,
    this.foregroundColor,
    this.focusColor,
    this.padding,
    this.borderRadius,
    this.minHeight,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    return TVFocusableWidget(
      autofocus: autofocus,
      onSelect: isLoading ? null : onPressed,
      child: Container(
        height: minHeight ?? 44,
        padding:
            padding ?? const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
        decoration: BoxDecoration(
          color: backgroundColor ?? AppColors.primary,
          borderRadius: BorderRadius.circular(borderRadius ?? 8),
        ),
        child: Center(
          child:
              isLoading
                  ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                  : DefaultTextStyle(
                    style: TextStyle(
                      color: foregroundColor ?? Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                    child: child,
                  ),
        ),
      ),
    );
  }
}
