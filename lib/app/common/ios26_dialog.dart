import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' show AppTextStyle;
import 'package:zhenhe/app/design/glass/app_glass_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

/// iOS 26 风格对话框按钮动作
class iOS26DialogAction {
  /// 按钮文本
  final String label;

  /// 点击回调
  final VoidCallback? onPressed;

  /// 是否为主按钮（蓝色填充）
  final bool isPrimary;

  /// 是否为破坏性操作（红色文字）
  final bool isDestructive;

  const iOS26DialogAction({
    required this.label,
    this.onPressed,
    this.isPrimary = false,
    this.isDestructive = false,
  });
}

/// iOS 26 风格对话框组件
///
/// 特性：
/// - 毛玻璃背景效果
/// - 弹性入场动画
/// - 自动按钮布局（2个横向，其他纵向）
/// - 亮/暗模式自动适配
class iOS26Dialog extends StatefulWidget {
  /// 对话框标题
  final String title;

  /// 对话框内容描述
  final String? content;

  /// 按钮动作列表
  final List<iOS26DialogAction> actions;

  /// 可选输入框组件
  final Widget? inputField;

  /// 输入框控制器
  final TextEditingController? textController;

  /// 输入框占位文本
  final String? inputPlaceholder;

  /// 输入框初始值
  final String? inputInitialValue;

  const iOS26Dialog({
    super.key,
    required this.title,
    this.content,
    this.actions = const [],
    this.inputField,
    this.textController,
    this.inputPlaceholder,
    this.inputInitialValue,
  });

  @override
  State<iOS26Dialog> createState() => _iOS26DialogState();
}

class _iOS26DialogState extends State<iOS26Dialog>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;
  late Animation<double> _opacityAnimation;
  late TextEditingController _inputController;

  @override
  void initState() {
    super.initState();

    // 初始化输入控制器
    _inputController =
        widget.textController ??
        TextEditingController(text: widget.inputInitialValue);

    // 弹性动画控制器
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 350),
      vsync: this,
    );

    // 缩放动画 - 弹性效果
    _scaleAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.elasticOut,
    ).drive(Tween<double>(begin: 0.8, end: 1.0));

    // 透明度动画
    _opacityAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeOut,
    ).drive(Tween<double>(begin: 0.0, end: 1.0));

    _animationController.forward();
  }

  @override
  void dispose() {
    _animationController.dispose();
    if (widget.textController == null) {
      _inputController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = Theme.of(context).brightness == Brightness.dark;

    return FadeTransition(
      opacity: _opacityAnimation,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          insetPadding: const EdgeInsets.symmetric(horizontal: 40),
          child: _DialogSurface(
            native: AppGlassPlatform.useNative,
            isDarkMode: isDarkMode,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题
                  Text(
                    widget.title,
                    style: AppTextStyle.xiHeadlineSmall.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isDarkMode ? Colors.white : Colors.black,
                    ),
                  ),

                  // 内容描述
                  if (widget.content != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      widget.content!,
                      style: AppTextStyle.bodyMedium.copyWith(
                        color: isDarkMode
                            ? Colors.white.withOpacity(0.6)
                            : Colors.black.withOpacity(0.5),
                      ),
                    ),
                  ],

                  // 输入框
                  if (widget.inputField != null ||
                      widget.inputPlaceholder != null) ...[
                    const SizedBox(height: 16),
                    _buildInputField(isDarkMode),
                  ],

                  // 按钮区域
                  if (widget.actions.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    _buildActions(isDarkMode),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 构建输入框
  Widget _buildInputField(bool isDarkMode) {
    if (widget.inputField != null) {
      return widget.inputField!;
    }

    return Container(
      decoration: BoxDecoration(
        color: isDarkMode
            ? Colors.white.withOpacity(0.08)
            : Colors.grey.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: TextField(
        controller: _inputController,
        style: AppTextStyle.bodyLarge.copyWith(
          color: isDarkMode ? Colors.white : Colors.black,
        ),
        decoration: InputDecoration(
          hintText: widget.inputPlaceholder ?? '请输入',
          hintStyle: AppTextStyle.bodyLarge.copyWith(
            color: isDarkMode
                ? Colors.white.withOpacity(0.4)
                : Colors.black.withOpacity(0.3),
          ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
        ),
      ),
    );
  }

  /// 构建按钮区域
  Widget _buildActions(bool isDarkMode) {
    // 2个按钮时横向排列，其他数量纵向排列
    if (widget.actions.length == 2) {
      return Row(
        children: [
          Expanded(child: _buildActionButton(widget.actions[0], isDarkMode)),
          const SizedBox(width: 12),
          Expanded(child: _buildActionButton(widget.actions[1], isDarkMode)),
        ],
      );
    }

    return Column(
      children: widget.actions
          .map(
            (action) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                width: double.infinity,
                child: _buildActionButton(action, isDarkMode),
              ),
            ),
          )
          .toList(),
    );
  }

  /// 构建单个按钮
  Widget _buildActionButton(iOS26DialogAction action, bool isDarkMode) {
    if (!AppGlassPlatform.useNative) {
      return Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () {
            HapticFeedback.lightImpact();
            action.onPressed?.call();
          },
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: AppGlassTheme.controlSurface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Text(
              action.label,
              textAlign: TextAlign.center,
              style: AppTextStyle.bodyLarge.copyWith(
                color: action.isDestructive ? AppColors.error : Colors.white,
                fontWeight: action.isPrimary
                    ? FontWeight.w600
                    : FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }
    // Primary 按钮样式
    if (action.isPrimary) {
      return GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          action.onPressed?.call();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            action.label,
            textAlign: TextAlign.center,
            style: AppTextStyle.bodyLarge.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    // Destructive 按钮样式
    if (action.isDestructive) {
      return GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          action.onPressed?.call();
        },
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: isDarkMode
                ? Colors.white.withOpacity(0.08)
                : Colors.grey.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            action.label,
            textAlign: TextAlign.center,
            style: AppTextStyle.bodyLarge.copyWith(
              color: AppColors.error,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    // Secondary 按钮样式
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        action.onPressed?.call();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isDarkMode
              ? Colors.white.withOpacity(0.08)
              : Colors.grey.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          action.label,
          textAlign: TextAlign.center,
          style: AppTextStyle.bodyLarge.copyWith(
            color: isDarkMode ? Colors.white : Colors.black,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _DialogSurface extends StatelessWidget {
  const _DialogSurface({
    required this.native,
    required this.isDarkMode,
    required this.child,
  });

  final bool native;
  final bool isDarkMode;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final constrained = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: child,
    );
    if (native) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: isDarkMode
              ? AppGlassTheme.controlSurface
              : Colors.white.withValues(alpha: 0.94),
          borderRadius: BorderRadius.circular(20),
        ),
        child: constrained,
      );
    }
    return GlassContainer(
      shape: const LiquidRoundedRectangle(borderRadius: 20),
      quality: GlassQuality.standard,
      useOwnLayer: true,
      settings: LiquidGlassSettings(
        glassColor: isDarkMode
            ? AppGlassTheme.controlSurface
            : Colors.white.withValues(alpha: .92),
      ),
      child: constrained,
    );
  }
}

/// 显示 iOS 26 风格对话框
///
/// [title] 对话框标题
/// [content] 对话框内容描述
/// [actions] 按钮动作列表
/// [inputField] 可选输入框组件
/// [textController] 输入框控制器
/// [inputPlaceholder] 输入框占位文本
/// [inputInitialValue] 输入框初始值
/// [barrierDismissible] 点击外部是否关闭
/// [onRouteCompleted] 退出动画结束且内容卸载后调用，用于释放外部控制器
Future<T?> showIOS26Dialog<T>({
  required BuildContext context,
  required String title,
  String? content,
  List<iOS26DialogAction>? actions,
  Widget? inputField,
  TextEditingController? textController,
  String? inputPlaceholder,
  String? inputInitialValue,
  bool barrierDismissible = false,
  VoidCallback? onRouteCompleted,
}) {
  final route = RawDialogRoute<T>(
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withOpacity(0.4),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (context, animation, secondaryAnimation) {
      return iOS26Dialog(
        title: title,
        content: content,
        actions: actions ?? [],
        inputField: inputField,
        textController: textController,
        inputPlaceholder: inputPlaceholder,
        inputInitialValue: inputInitialValue,
      );
    },
  );
  if (onRouteCompleted != null) {
    route.completed.whenComplete(onRouteCompleted);
  }
  return Navigator.of(context, rootNavigator: true).push<T>(route);
}

/// 显示确认对话框的便捷方法
///
/// 返回用户是否点击了确认按钮
Future<bool> showIOS26ConfirmDialog({
  required BuildContext context,
  required String title,
  String? content,
  String confirmText = '确定',
  String cancelText = '取消',
  bool isDestructive = false,
}) async {
  if (AppGlassPlatform.useNative) {
    var confirmed = false;
    await AdaptiveAlertDialog.show(
      context: context,
      title: title,
      message: content,
      actions: [
        AlertAction(
          title: cancelText,
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: confirmText,
          style: isDestructive
              ? AlertActionStyle.destructive
              : AlertActionStyle.primary,
          onPressed: () => confirmed = true,
        ),
      ],
    );
    return confirmed;
  }
  bool result = false;
  await showIOS26Dialog(
    context: context,
    title: title,
    content: content,
    actions: [
      iOS26DialogAction(label: cancelText, onPressed: () => Get.back()),
      iOS26DialogAction(
        label: confirmText,
        isPrimary: !isDestructive,
        isDestructive: isDestructive,
        onPressed: () {
          result = true;
          Get.back();
        },
      ),
    ],
  );
  return result;
}

/// 显示输入对话框的便捷方法
///
/// 返回用户输入的文本，如果取消则返回 null
Future<String?> showIOS26InputDialog({
  required BuildContext context,
  required String title,
  String? content,
  String? placeholder,
  String? initialValue,
  String confirmText = '确定',
  String cancelText = '取消',
}) async {
  if (AppGlassPlatform.useNative) {
    return AdaptiveAlertDialog.inputShow(
      context: context,
      title: title,
      message: content,
      input: AdaptiveAlertDialogInput(
        placeholder: placeholder ?? '请输入',
        initialValue: initialValue,
      ),
      actions: [
        AlertAction(
          title: cancelText,
          style: AlertActionStyle.cancel,
          onPressed: () {},
        ),
        AlertAction(
          title: confirmText,
          style: AlertActionStyle.primary,
          onPressed: () {},
        ),
      ],
    );
  }
  final controller = TextEditingController(text: initialValue);
  String? result;

  await showIOS26Dialog(
    context: context,
    title: title,
    content: content,
    textController: controller,
    onRouteCompleted: controller.dispose,
    inputPlaceholder: placeholder,
    actions: [
      iOS26DialogAction(label: cancelText, onPressed: () => Get.back()),
      iOS26DialogAction(
        label: confirmText,
        isPrimary: true,
        onPressed: () {
          result = controller.text;
          Get.back();
        },
      ),
    ],
  );

  return result;
}
