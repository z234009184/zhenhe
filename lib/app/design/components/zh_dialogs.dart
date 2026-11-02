import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

import '../tokens/zh_colors.dart';
import '../tokens/zh_metrics.dart';
import '../tokens/zh_typography.dart';
import 'zh_button.dart';
import 'zh_text_field.dart';

Future<bool> showZhConfirm({
  required BuildContext context,
  required String title,
  String? message,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
  bool destructive = false,
}) async {
  return await _pushLayer<bool>(
        context: context,
        builder: (context) {
          final c = ZhColors.of(context);
          Widget confirm = ZhButton(
            label: confirmLabel,
            onPressed: () => Navigator.of(context).pop(true),
          );
          if (destructive) {
            // 仅危险操作按钮使用错误色，不改变弹层其他内容的品牌色。
            confirm = Theme(
              data: Theme.of(context).copyWith(
                extensions: [
                  ...Theme.of(context).extensions.values.where(
                    (extension) => extension is! ZhColors,
                  ),
                  c.copyWith(brand: c.error),
                ],
              ),
              child: confirm,
            );
          }
          return _dialog(
            context,
            title: title,
            content: message == null
                ? null
                : Text(message, style: ZhTypography.body(c)),
            actions: [
              ZhButton(
                label: cancelLabel,
                variant: ZhButtonVariant.secondary,
                onPressed: () => Navigator.of(context).pop(false),
              ),
              confirm,
            ],
          );
        },
      ) ??
      false;
}

Future<String?> showZhInput({
  required BuildContext context,
  required String title,
  String? message,
  String? initialValue,
  String? hint,
  String confirmLabel = '确定',
  String cancelLabel = '取消',
}) {
  final controller = TextEditingController(text: initialValue);
  return _pushLayer<String>(
    context: context,
    onCompleted: controller.dispose,
    builder: (context) => _dialog(
      context,
      title: title,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (message != null) ...[
            Text(message, style: ZhTypography.body(ZhColors.of(context))),
            const SizedBox(height: ZhSpace.lg),
          ],
          ZhTextField(
            controller: controller,
            hint: hint ?? '请输入',
            onSubmitted: (value) => Navigator.of(context).pop(value),
          ),
        ],
      ),
      actions: [
        ZhButton(
          label: cancelLabel,
          variant: ZhButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ZhButton(
          label: confirmLabel,
          onPressed: () => Navigator.of(context).pop(controller.text),
        ),
      ],
    ),
  );
}

Future<T?> showZhSheet<T>({
  required BuildContext context,
  required Widget Function(BuildContext) builder,
  String? title,
}) {
  return _pushLayer<T>(
    context: context,
    builder: (context) {
      final c = ZhColors.of(context);
      return SafeArea(
        child: Padding(
          padding: MediaQuery.viewInsetsOf(context),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
              child: Material(
                color: c.elevated,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(ZhRadius.sheet),
                ),
                clipBehavior: Clip.antiAlias,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(ZhSpace.xl),
                  child: SizedBox(
                    width: double.infinity,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (title != null) ...[
                          Semantics(
                            header: true,
                            namesRoute: true,
                            child: Text(title, style: ZhTypography.title(c)),
                          ),
                          const SizedBox(height: ZhSpace.lg),
                        ],
                        builder(context),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

void showZhToast(String message) {
  if (message.isEmpty) return;
  SmartDialog.showToast(
    message,
    animationType: SmartAnimationType.fade,
    animationTime: ZhMotion.fast,
    builder: (context) {
      final c = ZhColors.of(context);
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.all(ZhSpace.lg),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
            child: Material(
              color: c.elevated,
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZhSpace.lg,
                  vertical: ZhSpace.md,
                ),
                child: Text(message, style: ZhTypography.body(c)),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<T?> _pushLayer<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  VoidCallback? onCompleted,
}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final route = RawDialogRoute<T>(
    barrierColor: ZhColors.of(context).scrim,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    transitionDuration: ZhMotion.normal,
    // 只使用淡入淡出，同时满足减少动态效果的设置。
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: animation.drive(CurveTween(curve: ZhMotion.curve)),
          child: child,
        ),
    pageBuilder: (context, animation, secondaryAnimation) =>
        themes.wrap(Builder(builder: builder)),
  );
  if (onCompleted != null) {
    // pop 的 Future 早于退出动画完成；此时输入框仍可能读取控制器。
    route.completed.whenComplete(onCompleted);
  }
  return navigator.push<T>(route);
}

Widget _dialog(
  BuildContext context, {
  required String title,
  Widget? content,
  required List<Widget> actions,
}) {
  final c = ZhColors.of(context);
  return SafeArea(
    child: Padding(
      padding:
          MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(ZhSpace.xl),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
          child: Material(
            color: c.elevated,
            borderRadius: BorderRadius.circular(ZhRadius.sheet),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ZhSpace.xl),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      namesRoute: true,
                      child: Text(title, style: ZhTypography.title(c)),
                    ),
                    if (content != null) ...[
                      const SizedBox(height: ZhSpace.lg),
                      content,
                    ],
                    const SizedBox(height: ZhSpace.xl),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: ZhSpace.sm,
                      runSpacing: ZhSpace.sm,
                      children: actions,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
