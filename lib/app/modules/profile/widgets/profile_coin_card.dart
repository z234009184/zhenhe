import 'package:flutter/material.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

class ProfileCoinCard extends StatelessWidget {
  const ProfileCoinCard({
    super.key,
    required this.balance,
    required this.vipStatusText,
    required this.onOpen,
    required this.onRecharge,
    required this.onExchange,
  });

  final int? balance;
  final String? vipStatusText;
  final VoidCallback onOpen;
  final VoidCallback onRecharge;
  final VoidCallback onExchange;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(ZhRadius.card),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(ZhSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('我的金币', style: ZhTypography.headline(c)),
              const SizedBox(height: ZhSpace.sm),
              Text(balance?.toString() ?? '--', style: ZhTypography.display(c)),
              Text(vipStatusText ?? '未开通会员', style: ZhTypography.callout(c)),
              const SizedBox(height: ZhSpace.lg),
              Wrap(
                spacing: ZhSpace.sm,
                runSpacing: ZhSpace.sm,
                children: [
                  ZhButton(label: '充值', onPressed: onRecharge),
                  ZhButton(
                    label: '兑换会员',
                    variant: ZhButtonVariant.secondary,
                    onPressed: onExchange,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
