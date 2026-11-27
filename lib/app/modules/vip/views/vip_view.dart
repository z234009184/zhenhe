import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_section.dart';
import 'package:zhenhe/app/design/tokens/zh_coin_center.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/vip_controller.dart';
import 'coin_center_cards.dart';

class VipView extends GetView<VipController> {
  const VipView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ZhColors.of(context).bg,
    appBar: const ZhNavigationBar(title: '金币中心'),
    body: _CoinCenterContent(controller: controller),
  );
}

class _CoinCenterContent extends StatefulWidget {
  const _CoinCenterContent({required this.controller});

  final VipController controller;

  @override
  State<_CoinCenterContent> createState() => _CoinCenterContentState();
}

class _CoinCenterContentState extends State<_CoinCenterContent> {
  final _rechargeKey = GlobalKey();

  Future<void> _showRecharge() async {
    final target = _rechargeKey.currentContext;
    if (target == null) return;
    await Scrollable.ensureVisible(
      target,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : ZhMotion.normal,
      curve: ZhMotion.curve,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final controller = widget.controller;
    return Obx(() {
      if (!controller.available) {
        return const ZhEmptyState(title: '会员功能暂未开放');
      }
      final wallet = controller.coins.wallet.value;
      final expiry = wallet?.vipExpireAt;
      final memberStatus = controller.isMember && expiry != null
          ? '会员有效期至 ${VipController.dateText(expiry)}'
          : controller.isMember
          ? '已开通会员'
          : '未开通会员';
      return SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZhCoinCenter.maxWidth),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(ZhSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CoinCenterCard(
                    accent: c.coin,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: ZhSpace.lg,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text('我的金币', style: ZhTypography.body(c)),
                            ZhButton(
                              label: '金币明细',
                              variant: ZhButtonVariant.text,
                              onPressed: controller.openLedger,
                            ),
                          ],
                        ),
                        Text(
                          wallet == null ? '余额暂不可用' : '${wallet.coinBalance}',
                          style: ZhTypography.display(
                            c,
                          ).copyWith(color: c.coin),
                        ),
                        const SizedBox(height: ZhSpace.md),
                        Text(memberStatus, style: ZhTypography.callout(c)),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZhSpace.xl),
                  if (controller.catalogLoading.value)
                    const ZhLoading()
                  else if (controller.catalogError.value != null)
                    ZhErrorRetry(
                      message: controller.catalogError.value!,
                      onRetry: controller.loadCatalog,
                    )
                  else ...[
                    ZhSection(
                      key: _rechargeKey,
                      title: '充值金币',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('先充值金币，再兑换会员', style: ZhTypography.callout(c)),
                          const SizedBox(height: ZhSpace.md),
                          if (controller.packages.isEmpty)
                            const ZhEmptyState(title: '暂无充值套餐')
                          else
                            CoinRechargeGrid(
                              packages: controller.packages.toList(),
                              onRecharge: controller.openRecharge,
                            ),
                          const SizedBox(height: ZhSpace.md),
                          Text(
                            '扫码付款后需联系管理员入账，到账后即可兑换会员。',
                            style: ZhTypography.caption(c),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: ZhSpace.xl),
                    ZhSection(
                      title: '兑换会员',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('使用金币兑换所需会员时长', style: ZhTypography.callout(c)),
                          const SizedBox(height: ZhSpace.md),
                          if (controller.exchangeMessage.value != null)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: ZhSpace.md,
                              ),
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  controller.exchangeMessage.value!,
                                  style: ZhTypography.body(c),
                                ),
                              ),
                            ),
                          if (controller.plans.isEmpty)
                            const ZhEmptyState(title: '暂无兑换套餐'),
                          for (final plan in controller.plans)
                            Padding(
                              padding: const EdgeInsets.only(
                                bottom: ZhSpace.sm,
                              ),
                              child: CoinExchangeTile(
                                key: ValueKey('exchange-${plan.id}'),
                                plan: plan,
                                balance: wallet?.coinBalance,
                                exchanging: controller.exchanging.value,
                                onExchange: () => controller.exchange(plan),
                              ),
                            ),
                          if (wallet != null &&
                              controller.packages.isNotEmpty &&
                              controller.plans.any(
                                (p) => wallet.coinBalance < p.coinCost,
                              ))
                            ZhButton(
                              label: '金币不足？去充值',
                              variant: ZhButtonVariant.text,
                              icon: Icons.arrow_upward_rounded,
                              onPressed: _showRecharge,
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: ZhSpace.xl),
                  const ZhSection(title: '会员权益', child: CoinMemberBenefits()),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
