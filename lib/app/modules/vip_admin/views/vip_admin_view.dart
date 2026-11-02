import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_section.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/routes/app_pages.dart';

import '../controllers/vip_admin_controller.dart';
import '../widgets/coin_admin_forms.dart';
import '../widgets/coin_admin_record_tiles.dart';

class VipAdminView extends GetView<VipAdminController> {
  const VipAdminView({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ZhColors.of(context).bg,
    appBar: ZhNavigationBar(
      title: '会员管理',
      actions: [
        ZhIconButton(
          icon: Icons.settings_outlined,
          tooltip: '会员管理设置',
          onPressed: () => Get.toNamed(Routes.VIP_ADMIN_SETTINGS),
        ),
        ZhIconButton(
          icon: Icons.receipt_long_outlined,
          tooltip: '金币流水',
          onPressed: () => _openLedger(),
        ),
      ],
    ),
    body: SafeArea(
      child: !controller.isAllowedAdmin
          ? const ZhEmptyState(title: '无权限访问')
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ZhSize.formMaxWidth,
                ),
                child: ListView(
                  padding: const EdgeInsets.all(ZhSpace.lg),
                  children: [
                    Obx(
                      () => AbsorbPointer(
                        absorbing: controller.isSubmitting.value,
                        child: ZhTextField(
                          controller: controller.emailController,
                          hint: '用户邮箱（支持粘贴付款备注）',
                          keyboardType: TextInputType.emailAddress,
                          onSubmitted: (_) => controller.queryUser(),
                        ),
                      ),
                    ),
                    const SizedBox(height: ZhSpace.md),
                    Obx(
                      () => ZhButton(
                        label: '查询',
                        loading: controller.isLoading.value,
                        onPressed: controller.isSubmitting.value
                            ? null
                            : controller.queryUser,
                      ),
                    ),
                    const SizedBox(height: ZhSpace.xl),
                    Obx(() {
                      final wallet = controller.userWallet.value;
                      if (controller.queryError.value != null) {
                        return ZhErrorRetry(
                          message: controller.queryError.value!,
                          onRetry: controller.queryUser,
                        );
                      }
                      if (wallet == null) {
                        return const ZhEmptyState(title: '查询用户后可管理金币');
                      }
                      final busy =
                          controller.isSubmitting.value ||
                          controller.isLoading.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ZhListTile(
                            title: wallet.username.isEmpty
                                ? wallet.email
                                : wallet.username,
                            subtitle:
                                '${wallet.email}\n用户 ID：${wallet.userId}\n余额：${wallet.coinBalance} 金币\n${wallet.isVip ? '会员有效期至' : '会员到期时间'}：${controller.formatLogDate(wallet.vipExpireAt)}\n邀请码：${wallet.inviteCode}\n邀请人：${wallet.inviterEmail ?? '无'}\n被邀请人数：${wallet.inviteeCount}\n累计充值：${wallet.rechargeCount} 笔 · ¥${(wallet.rechargeTotalCents / 100).toStringAsFixed(2)}',
                          ),
                          const SizedBox(height: ZhSpace.lg),
                          Wrap(
                            spacing: ZhSpace.sm,
                            runSpacing: ZhSpace.sm,
                            children: [
                              ZhButton(
                                label: '充值入账',
                                loading: controller.isSubmitting.value,
                                onPressed: busy
                                    ? null
                                    : () => _money(context, adjust: false),
                              ),
                              ZhButton(
                                label: '调整金币',
                                variant: ZhButtonVariant.secondary,
                                onPressed: busy
                                    ? null
                                    : () => _money(context, adjust: true),
                              ),
                              ZhButton(
                                label: '流水',
                                variant: ZhButtonVariant.text,
                                onPressed: busy
                                    ? null
                                    : () => _openLedger(wallet.email),
                              ),
                            ],
                          ),
                          const SizedBox(height: ZhSpace.xl),
                          ZhSection(
                            title: '充值记录（最近 50 笔）',
                            child: _userRecharges(),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
    ),
  );

  Widget _userRecharges() {
    if (controller.userRechargesLoading.value) return const ZhLoading();
    if (controller.userRechargesError.value != null) {
      return ZhErrorRetry(
        message: controller.userRechargesError.value!,
        onRetry: controller.loadUserRecharges,
      );
    }
    if (controller.userRecharges.isEmpty) {
      return const ZhEmptyState(title: '还没有充值记录');
    }
    return Column(
      children: [
        for (final record in controller.userRecharges)
          CoinAdminRechargeTile(record: record),
      ],
    );
  }

  void _openLedger([String? email]) {
    Get.toNamed(Routes.VIP_ADMIN_HISTORY, arguments: email);
  }

  Future<void> _money(BuildContext context, {required bool adjust}) async {
    final wallet = controller.userWallet.value;
    if (wallet == null ||
        controller.isSubmitting.value ||
        controller.isClosed) {
      return;
    }
    // 进入面板前刷新套餐，防止设置页停用后的旧选项被选中。
    if (!adjust) {
      if (controller.catalogLoading.value) return;
      await controller.loadCatalog();
      if (!context.mounted || controller.isClosed) return;
      if (controller.catalogError.value != null) {
        showZhToast(controller.catalogError.value!);
        return;
      }
    }
    if (!context.mounted ||
        controller.isClosed ||
        controller.userWallet.value?.userId != wallet.userId) {
      return;
    }
    await showZhSheet<void>(
      context: context,
      title: adjust ? '调整金币' : '充值入账',
      builder: (_) => CoinAdminMoneyForm(
        controller: controller,
        user: wallet,
        packages: controller.packages.where((p) => p.enabled).toList(),
        adjust: adjust,
      ),
    );
  }
}
