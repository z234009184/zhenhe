import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

/// 步骤指示器组件(用于忘记密码流程)
class StepIndicator extends StatelessWidget {
  final int currentStep;
  final int totalSteps;
  final List<String> stepLabels;

  const StepIndicator({
    super.key,
    required this.currentStep,
    required this.totalSteps,
    required this.stepLabels,
  });

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final numberStyle = ZhTypography.callout(c);
    const borderWidth = 2.0;
    // 圆圈和连线共用随字体缩放的尺寸，避免大字体下连线偏离圆心。
    final markerSize =
        (MediaQuery.textScalerOf(context).scale(numberStyle.fontSize!) *
                    numberStyle.height! +
                ZhSpace.sm +
                borderWidth * 2)
            .clamp(ZhSpace.xxl, double.infinity);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(totalSteps * 2 - 1, (index) {
        // 偶数索引是步骤信息(0, 2, 4...)
        if (index.isEven) {
          final stepIndex = index ~/ 2;
          final isActive = stepIndex < currentStep;
          final isCurrent = stepIndex == currentStep - 1;

          return Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 圆圈数字/勾选
                Container(
                  height: markerSize,
                  width: markerSize,
                  padding: const EdgeInsets.all(ZhSpace.xs),
                  decoration: BoxDecoration(
                    color: isActive || isCurrent ? c.brand : c.surface,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isActive || isCurrent ? c.brand : c.divider,
                      width: borderWidth,
                    ),
                  ),
                  child: Center(
                    child: isActive && !isCurrent
                        ? Icon(Icons.check, color: c.onBrand, size: ZhSpace.xl)
                        : Text(
                            '${stepIndex + 1}',
                            style: numberStyle.copyWith(
                              color: isActive || isCurrent
                                  ? c.onBrand
                                  : c.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: ZhSpace.sm),
                // 步骤文本
                Text(
                  stepLabels[stepIndex],
                  style: ZhTypography.caption(c).copyWith(
                    color: isActive || isCurrent
                        ? c.textPrimary
                        : c.textSecondary,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }

        // 奇数索引是步骤之间的连线(1, 3, 5...)
        final lineIndex = index ~/ 2;
        final isLineActive = lineIndex < currentStep - 1;

        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: (markerSize - borderWidth) / 2),
            child: Container(
              height: borderWidth,
              decoration: BoxDecoration(
                color: isLineActive ? c.brand : c.divider,
                borderRadius: BorderRadius.circular(borderWidth / 2),
              ),
            ),
          ),
        );
      }),
    );
  }
}
