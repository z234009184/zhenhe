import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';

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
                  height: 32,
                  width: 32,
                  decoration: BoxDecoration(
                    color: isActive || isCurrent
                        ? AppColors.primary
                        : AppColors.cardBackground,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isActive || isCurrent
                          ? AppColors.primary
                          : AppColors.divider,
                      width: 2,
                    ),
                  ),
                  child: Center(
                    child: isActive && !isCurrent
                        ? Icon(Icons.check, color: AppColors.white, size: 18)
                        : Text(
                            '${stepIndex + 1}',
                            style: AppTextStyle.labelMedium.copyWith(
                              color: isActive || isCurrent
                                  ? AppColors.white
                                  : AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                // 步骤文本
                Text(
                  stepLabels[stepIndex],
                  style: AppTextStyle.bodySmall.copyWith(
                    color: isActive || isCurrent
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.normal,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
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
            padding: const EdgeInsets.only(top: 15), // 与 32 高度的圆圈中心对齐 (16-1)
            child: Container(
              height: 2,
              decoration: BoxDecoration(
                color: isLineActive
                    ? AppColors.primary
                    : AppColors.divider.withOpacity(0.3),
                borderRadius: BorderRadius.circular(1),
              ),
            ),
          ),
        );
      }),
    );
  }
}
