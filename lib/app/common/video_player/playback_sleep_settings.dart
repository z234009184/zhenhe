import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/colors/app_colors.dart';
import 'playback_sleep_timer.dart';

class PlaybackSleepSettings extends StatelessWidget {
  const PlaybackSleepSettings({
    super.key,
    required this.timer,
    required this.onDurationSelected,
    required this.onEndOfEpisodeSelected,
    required this.onCancel,
  });

  static const List<int> presetMinutes = [15, 30, 60, 90];

  final PlaybackSleepTimer timer;
  final Future<bool> Function(Duration duration) onDurationSelected;
  final Future<bool> Function() onEndOfEpisodeSelected;
  final Future<void> Function() onCancel;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: timer,
      builder: (context, _) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.bedtime_outlined,
                  color: timer.isActive
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '定时关闭',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                if (timer.isActive)
                  Container(
                    key: const ValueKey('sleepTimerActiveIndicator'),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      timer.statusText,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final minutes in presetMinutes)
                  _SleepOptionButton(
                    key: ValueKey('sleepPreset$minutes'),
                    label: '$minutes 分钟',
                    onPressed: () => _activate(
                      context,
                      () => onDurationSelected(Duration(minutes: minutes)),
                    ),
                  ),
                _SleepOptionButton(
                  key: const ValueKey('sleepEndOfEpisode'),
                  label: '看完本集',
                  onPressed: () => _activate(context, onEndOfEpisodeSelected),
                ),
                _SleepOptionButton(
                  key: const ValueKey('sleepCustomDuration'),
                  label: '自定义',
                  onPressed: () => _showCustomDurationDialog(context),
                ),
              ],
            ),
            if (timer.isActive) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('sleepTimerCancel'),
                  onPressed: onCancel,
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('关闭定时'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }

  Future<void> _activate(
    BuildContext context,
    Future<bool> Function() action,
  ) async {
    HapticFeedback.lightImpact();
    final activated = await action();
    if (!context.mounted) return;
    if (!activated) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('当前设备无法开启锁屏播放')));
    }
  }

  Future<void> _showCustomDurationDialog(BuildContext context) async {
    String input = '';
    String? errorText;
    final minutes = await showDialog<int>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setState) {
            return AlertDialog(
              title: const Text('自定义定时关闭'),
              content: TextFormField(
                key: const ValueKey('sleepCustomMinutesInput'),
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: (value) => input = value,
                decoration: InputDecoration(
                  labelText: '分钟数',
                  helperText: '请输入 1–180 分钟',
                  errorText: errorText,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  key: const ValueKey('sleepCustomConfirm'),
                  onPressed: () {
                    final value = int.tryParse(input);
                    if (value == null || value < 1 || value > 180) {
                      setState(() => errorText = '请输入 1–180 分钟');
                      return;
                    }
                    Navigator.of(dialogContext).pop(value);
                  },
                  child: const Text('确定'),
                ),
              ],
            );
          },
        );
      },
    );
    if (minutes == null || !context.mounted) return;
    await _activate(
      context,
      () => onDurationSelected(Duration(minutes: minutes)),
    );
  }
}

class _SleepOptionButton extends StatelessWidget {
  const _SleepOptionButton({
    super.key,
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        foregroundColor: AppColors.textPrimary,
        side: BorderSide(
          color: AppColors.textSecondary.withValues(alpha: 0.25),
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(label),
    );
  }
}
