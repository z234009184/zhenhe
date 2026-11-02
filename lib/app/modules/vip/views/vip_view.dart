import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_section.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/vip_controller.dart';

class VipView extends GetView<VipController> {
  const VipView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const ZhNavigationBar(title: '金币中心'),
      body: Obx(() {
        if (!controller.available) {
          return const ZhEmptyState(title: '会员功能暂未开放');
        }
        final wallet = controller.coins.wallet.value;
        final expiry = wallet?.vipExpireAt;
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZhSize.formMaxWidth),
            child: ListView(
              padding: const EdgeInsets.all(ZhSpace.lg),
              children: [
                ZhSection(
                  title: '我的金币',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        wallet == null ? '余额暂不可用' : '${wallet.coinBalance}',
                        style: ZhTypography.display(c),
                      ),
                      Text(
                        controller.isMember && expiry != null
                            ? '会员有效期至 ${VipController.dateText(expiry)}'
                            : controller.isMember
                            ? '已开通会员'
                            : '未开通会员',
                        style: ZhTypography.callout(c),
                      ),
                      ZhButton(
                        label: '金币明细',
                        variant: ZhButtonVariant.text,
                        onPressed: controller.openLedger,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: ZhSpace.lg),
                ZhSection(
                  title: '会员权益',
                  child: Text(
                    '智能选源、异常源自动避开、优先播放源、资源刷新优化、音乐模式、观影分析、专属身份标识、影视工具箱与 TV 版支持',
                    style: ZhTypography.callout(c),
                  ),
                ),
                const SizedBox(height: ZhSpace.lg),
                if (controller.catalogLoading.value)
                  const ZhLoading()
                else if (controller.catalogError.value != null)
                  ZhErrorRetry(
                    message: controller.catalogError.value!,
                    onRetry: controller.loadCatalog,
                  )
                else ...[
                  ZhSection(
                    title: '兑换会员',
                    child: Column(
                      children: [
                        if (controller.exchangeMessage.value != null)
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              controller.exchangeMessage.value!,
                              style: ZhTypography.body(c),
                            ),
                          ),
                        if (controller.plans.isEmpty)
                          const ZhEmptyState(title: '暂无兑换套餐'),
                        for (final plan in controller.plans)
                          Padding(
                            padding: const EdgeInsets.only(bottom: ZhSpace.sm),
                            child: ZhListTile(
                              title: plan.name,
                              subtitle: '${plan.days} 天',
                              trailing: Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${plan.coinCost} 金币',
                                    style: ZhTypography.body(c),
                                  ),
                                  ZhButton(
                                    label: controller.balance >= plan.coinCost
                                        ? '兑换'
                                        : '金币不足',
                                    onPressed:
                                        wallet != null &&
                                            controller.balance >=
                                                plan.coinCost &&
                                            !controller.exchanging.value
                                        ? () => controller.exchange(plan)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        if (controller.plans.any(
                          (plan) => controller.balance < plan.coinCost,
                        ))
                          Text(
                            '金币不足，请在下方「充值金币」选择套餐',
                            style: ZhTypography.callout(c),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZhSpace.lg),
                  ZhSection(
                    title: '充值金币',
                    child: Column(
                      children: [
                        if (controller.packages.isEmpty)
                          const ZhEmptyState(title: '暂无充值套餐'),
                        for (final package in controller.packages)
                          Padding(
                            padding: const EdgeInsets.only(bottom: ZhSpace.sm),
                            child: ZhListTile(
                              title: package.name,
                              subtitle: package.name == '${package.coins} 金币'
                                  ? null
                                  : '${package.coins} 金币',
                              trailing: Text(
                                package.priceText,
                                style: ZhTypography.headline(c),
                              ),
                              onTap: () => controller.openRecharge(package),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }),
    );
  }
}
