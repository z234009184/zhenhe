import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_section.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/vip_admin_controller.dart';
import '../widgets/coin_admin_forms.dart';

class VipAdminSettingsView extends StatefulWidget {
  const VipAdminSettingsView({super.key});
  @override
  State<VipAdminSettingsView> createState() => _VipAdminSettingsViewState();
}

class _VipAdminSettingsViewState extends State<VipAdminSettingsView> {
  late final controller = Get.find<VipAdminController>();
  bool _dialogOpen = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ZhColors.of(context).bg,
    appBar: const ZhNavigationBar(title: '会员管理设置'),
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
                    _publicControl(),
                    const SizedBox(height: ZhSpace.xl),
                    Obx(() {
                      if (controller.catalogLoading.value) {
                        return const ZhLoading();
                      }
                      if (controller.catalogError.value != null) {
                        return ZhErrorRetry(
                          message: controller.catalogError.value!,
                          onRetry: controller.loadCatalog,
                        );
                      }
                      final saving = controller.catalogSaving.value;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          ZhSection(
                            title: '邀请奖励',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '比例为 0 时关闭邀请奖励；每位被邀请人仅首充触发一次。',
                                  style: ZhTypography.callout(
                                    ZhColors.of(context),
                                  ),
                                ),
                                const SizedBox(height: ZhSpace.md),
                                Text(
                                  '奖励比例（0–100%）',
                                  style: ZhTypography.body(
                                    ZhColors.of(context),
                                  ),
                                ),
                                const SizedBox(height: ZhSpace.xs),
                                ZhTextField(
                                  controller: controller.rateController,
                                  hint: '奖励比例（%）',
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                                const SizedBox(height: ZhSpace.md),
                                Text(
                                  '单次奖励上限（金币）',
                                  style: ZhTypography.body(
                                    ZhColors.of(context),
                                  ),
                                ),
                                const SizedBox(height: ZhSpace.xs),
                                ZhTextField(
                                  controller: controller.capController,
                                  hint: '奖励上限',
                                  keyboardType: TextInputType.number,
                                ),
                                const SizedBox(height: ZhSpace.md),
                                ZhButton(
                                  label: '保存邀请参数',
                                  loading: saving,
                                  onPressed: () => controller.saveSettings(
                                    controller.rateController.text,
                                    controller.capController.text,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: ZhSpace.xl),
                          ZhSection(
                            title: '充值套餐',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final package in controller.packages)
                                  _package(package, saving),
                                if (controller.packages.isEmpty)
                                  const ZhEmptyState(title: '暂无充值套餐'),
                                ZhButton(
                                  label: '新增充值套餐',
                                  variant: ZhButtonVariant.secondary,
                                  onPressed: saving
                                      ? null
                                      : () => _edit(isPlan: false),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: ZhSpace.xl),
                          ZhSection(
                            title: '会员套餐',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                for (final plan in controller.plans)
                                  _plan(plan, saving),
                                if (controller.plans.isEmpty)
                                  const ZhEmptyState(title: '暂无会员套餐'),
                                ZhButton(
                                  label: '新增会员套餐',
                                  variant: ZhButtonVariant.secondary,
                                  onPressed: saving
                                      ? null
                                      : () => _edit(isPlan: true),
                                ),
                              ],
                            ),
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

  Widget _publicControl() => ZhSection(
    title: 'VIP 对外开放',
    child: Obx(() {
      final loading = controller.isVipPublicControlLoading.value;
      final saving = controller.isVipPublicControlSaving.value;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '关闭后隐藏非会员的会员入口、推广与开通提示；已有会员权益和管理员入账不受影响。',
            style: ZhTypography.callout(ZhColors.of(context)),
          ),
          const SizedBox(height: ZhSpace.md),
          if (loading || saving)
            const ZhLoading()
          else if (controller.vipPublicError.value != null)
            ZhErrorRetry(
              message: controller.vipPublicError.value!,
              onRetry: controller.loadVipPublicControl,
            )
          else
            ZhSegmented<bool>(
              segments: const [(true, '开放'), (false, '隐藏')],
              selected: controller.vipPublicEnabled.value,
              onChanged: _setPublic,
            ),
          const SizedBox(height: ZhSpace.sm),
          Text(
            '最近更新：${controller.formatLogDate(controller.vipPublicUpdatedAt.value)}',
            style: ZhTypography.caption(ZhColors.of(context)),
          ),
        ],
      );
    }),
  );

  Widget _package(CoinPackage package, bool saving) => _catalogItem(
    title: package.name,
    detail: '${package.priceText} · ${package.coins} 金币 · 排序 ${package.sort}',
    enabled: package.enabled,
    saving: saving,
    edit: () => _edit(isPlan: false, package: package),
    toggle: () => controller.savePackage(
      id: package.id,
      name: package.name,
      priceYuanText: (package.priceCents / 100).toStringAsFixed(2),
      coinsText: '${package.coins}',
      enabled: !package.enabled,
      sortText: '${package.sort}',
    ),
    delete: () => _delete(package.id, package.name, isPlan: false),
  );

  Widget _plan(VipPlan plan, bool saving) => _catalogItem(
    title: plan.name,
    detail: '${plan.days} 天 · ${plan.coinCost} 金币 · 排序 ${plan.sort}',
    enabled: plan.enabled,
    saving: saving,
    edit: () => _edit(isPlan: true, plan: plan),
    toggle: () => controller.savePlan(
      id: plan.id,
      name: plan.name,
      daysText: '${plan.days}',
      costText: '${plan.coinCost}',
      enabled: !plan.enabled,
      sortText: '${plan.sort}',
    ),
    delete: () => _delete(plan.id, plan.name, isPlan: true),
  );

  Widget _catalogItem({
    required String title,
    required String detail,
    required bool enabled,
    required bool saving,
    required VoidCallback edit,
    required VoidCallback toggle,
    required VoidCallback delete,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: ZhSpace.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ZhListTile(title: title, subtitle: detail),
        if (!enabled)
          Padding(
            padding: const EdgeInsets.all(ZhSpace.sm),
            child: Text(
              '已停用',
              style: ZhTypography.callout(
                ZhColors.of(context),
              ).copyWith(color: ZhColors.of(context).warning),
            ),
          ),
        Wrap(
          spacing: ZhSpace.sm,
          runSpacing: ZhSpace.sm,
          children: [
            ZhButton(
              label: '编辑',
              variant: ZhButtonVariant.secondary,
              onPressed: saving ? null : edit,
            ),
            ZhButton(
              label: enabled ? '停用' : '启用',
              variant: ZhButtonVariant.secondary,
              onPressed: saving ? null : toggle,
            ),
            ZhButton(
              label: '删除',
              variant: ZhButtonVariant.text,
              onPressed: saving ? null : delete,
            ),
          ],
        ),
      ],
    ),
  );

  Future<void> _setPublic(bool enabled) async {
    if (_dialogOpen ||
        controller.isClosed ||
        enabled == controller.vipPublicEnabled.value) {
      return;
    }
    _dialogOpen = true;
    try {
      final confirmed = await showZhConfirm(
        context: context,
        title: enabled ? '确认开放 VIP？' : '确认隐藏 VIP？',
        message: enabled
            ? '非会员将重新看到会员入口、推广和开通引导。'
            : '非会员将看不到会员入口、推广与开通提示。已有会员权益和管理员入账不受影响。',
        destructive: !enabled,
      );
      if (mounted && !controller.isClosed && confirmed) {
        await controller.setVipPublicEnabled(enabled);
      }
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _edit({
    required bool isPlan,
    CoinPackage? package,
    VipPlan? plan,
  }) async {
    if (_dialogOpen || controller.isClosed) return;
    _dialogOpen = true;
    try {
      await showZhSheet<void>(
        context: context,
        title:
            '${package == null && plan == null ? '新增' : '编辑'}${isPlan ? '会员' : '充值'}套餐',
        builder: (_) => CoinAdminCatalogForm(
          controller: controller,
          isPlan: isPlan,
          package: package,
          plan: plan,
        ),
      );
    } finally {
      _dialogOpen = false;
    }
  }

  Future<void> _delete(String id, String name, {required bool isPlan}) async {
    if (_dialogOpen || controller.isClosed) return;
    _dialogOpen = true;
    try {
      final confirmed = await showZhConfirm(
        context: context,
        title: '删除「$name」？',
        message: '删除后不能再选择此套餐，已有交易记录保留。',
        destructive: true,
        confirmLabel: '删除',
      );
      if (!mounted || controller.isClosed || !confirmed) return;
      if (isPlan) {
        await controller.deletePlan(id);
      } else {
        await controller.deletePackage(id);
      }
    } finally {
      _dialogOpen = false;
    }
  }
}
