import 'package:flutter/material.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/tokens/zh_coin_center.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

/// 页面内卡片共用底面；充值和钱包用不同的语义强调色。
class CoinCenterCard extends StatelessWidget {
  const CoinCenterCard({super.key, required this.child, this.accent});

  final Widget child;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent == null
            ? c.surface
            : Color.alphaBlend(
                accent!.withValues(alpha: ZhCoinCenter.tintOpacity),
                c.surface,
              ),
        borderRadius: BorderRadius.circular(ZhRadius.card),
        border: Border.all(
          color:
              accent?.withValues(alpha: ZhCoinCenter.borderOpacity) ??
              c.divider,
        ),
      ),
      child: Padding(padding: const EdgeInsets.all(ZhSpace.lg), child: child),
    );
  }
}

class CoinRechargeGrid extends StatelessWidget {
  const CoinRechargeGrid({
    super.key,
    required this.packages,
    required this.onRecharge,
  });

  final List<CoinPackage> packages;
  final ValueChanged<CoinPackage> onRecharge;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
            ((constraints.maxWidth + ZhSpace.md) /
                    (ZhCoinCenter.packageMinWidth * scale + ZhSpace.md))
                .floor()
                .clamp(1, 3);
        final width =
            (constraints.maxWidth - ZhSpace.md * (columns - 1)) / columns;
        return Wrap(
          spacing: ZhSpace.md,
          runSpacing: ZhSpace.md,
          children: [
            for (final package in packages)
              SizedBox(
                width: width,
                child: CoinCenterCard(
                  accent: c.brand,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        '${package.coins} 金币',
                        style: ZhTypography.title(c).copyWith(color: c.coin),
                      ),
                      if (package.name != '${package.coins} 金币') ...[
                        const SizedBox(height: ZhSpace.xs),
                        Text(package.name, style: ZhTypography.callout(c)),
                      ],
                      const SizedBox(height: ZhSpace.lg),
                      ZhButton(
                        label: '${package.priceText} 充值',
                        onPressed: () => onRecharge(package),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class CoinExchangeTile extends StatelessWidget {
  const CoinExchangeTile({
    super.key,
    required this.plan,
    required this.balance,
    required this.exchanging,
    required this.onExchange,
  });

  final VipPlan plan;
  final int? balance;
  final bool exchanging;
  final VoidCallback onExchange;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final sufficient = balance != null && balance! >= plan.coinCost;
    final details = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(plan.name, style: ZhTypography.headline(c)),
        // 默认名称已包含时长；自定义名称仍需明确实际可兑换天数。
        if (plan.name != '${plan.days} 天会员') ...[
          const SizedBox(height: ZhSpace.xs),
          Text('${plan.days} 天会员', style: ZhTypography.callout(c)),
        ],
        const SizedBox(height: ZhSpace.sm),
        Text(
          '${plan.coinCost} 金币',
          style: ZhTypography.body(c).copyWith(color: c.coin),
        ),
      ],
    );
    final action = ZhButton(
      label: balance == null
          ? '余额待刷新'
          : sufficient
          ? '兑换'
          : '金币不足',
      variant: ZhButtonVariant.secondary,
      onPressed: sufficient && !exchanging ? onExchange : null,
    );
    return CoinCenterCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          if (constraints.maxWidth < ZhCoinCenter.planRowMinWidth * scale) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                details,
                const SizedBox(height: ZhSpace.md),
                action,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: details),
              const SizedBox(width: ZhSpace.lg),
              action,
            ],
          );
        },
      ),
    );
  }
}

class CoinMemberBenefits extends StatelessWidget {
  const CoinMemberBenefits({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    const benefits = [
      (Icons.auto_awesome_outlined, '播放更省心', '智能选源 · 异常源自动避开 · 优先播放源 · 资源刷新优化'),
      (Icons.music_note_outlined, '更多文音体验', '音乐模式'),
      (Icons.insights_outlined, '专属观影体验', '观影分析 · 专属身份标识 · 影视工具箱'),
    ];
    return CoinCenterCard(
      child: Column(
        children: [
          for (var i = 0; i < benefits.length; i++) ...[
            if (i > 0) const SizedBox(height: ZhSpace.lg),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(benefits[i].$1, color: c.coin, size: ZhSpace.xl),
                const SizedBox(width: ZhSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(benefits[i].$2, style: ZhTypography.body(c)),
                      const SizedBox(height: ZhSpace.xs),
                      Text(benefits[i].$3, style: ZhTypography.callout(c)),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
