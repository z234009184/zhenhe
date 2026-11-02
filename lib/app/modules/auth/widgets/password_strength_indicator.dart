import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

/// 密码强度等级
enum PasswordStrength { weak, medium, strong }

/// 密码强度指示器组件
class PasswordStrengthIndicator extends StatelessWidget {
  final String password;

  const PasswordStrengthIndicator({super.key, required this.password});

  PasswordStrength _calculateStrength(String pwd) {
    if (pwd.isEmpty) return PasswordStrength.weak;

    int score = 0;

    // 长度检查
    if (pwd.length >= 6) score++;
    if (pwd.length >= 10) score++;

    // 包含小写字母
    if (pwd.contains(RegExp(r'[a-z]'))) score++;

    // 包含大写字母
    if (pwd.contains(RegExp(r'[A-Z]'))) score++;

    // 包含数字
    if (pwd.contains(RegExp(r'[0-9]'))) score++;

    // 包含特殊字符
    if (pwd.contains(RegExp(r'[!@#\$%^&*(),.?":{}|<>]'))) score++;

    if (score <= 2) return PasswordStrength.weak;
    if (score <= 4) return PasswordStrength.medium;
    return PasswordStrength.strong;
  }

  Color _getColor(PasswordStrength strength, ZhColors c) {
    switch (strength) {
      case PasswordStrength.weak:
        return c.error;
      case PasswordStrength.medium:
        return c.warning;
      case PasswordStrength.strong:
        return c.success;
    }
  }

  String _getLabel(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.weak:
        return '弱';
      case PasswordStrength.medium:
        return '中等';
      case PasswordStrength.strong:
        return '强';
    }
  }

  double _getProgress(PasswordStrength strength) {
    switch (strength) {
      case PasswordStrength.weak:
        return 0.33;
      case PasswordStrength.medium:
        return 0.66;
      case PasswordStrength.strong:
        return 1.0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    if (password.isEmpty) return const SizedBox.shrink();

    final strength = _calculateStrength(password);
    final color = _getColor(strength, c);
    final label = _getLabel(strength);
    final progress = _getProgress(strength);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(ZhSpace.xs),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: c.divider,
                valueColor: AlwaysStoppedAnimation<Color>(color),
                minHeight: ZhSpace.xs,
              ),
            ),
            const SizedBox(height: ZhSpace.sm),
            Text(
              '密码强度： $label',
              style: ZhTypography.caption(
                c,
              ).copyWith(color: color, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        const SizedBox(height: ZhSpace.sm),
        Text(
          '建议：至少6位，包含大小写字母和数字',
          style: ZhTypography.caption(c).copyWith(color: c.textSecondary),
        ),
      ],
    );
  }
}
