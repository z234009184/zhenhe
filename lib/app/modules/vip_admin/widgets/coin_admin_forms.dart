import 'package:flutter/material.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/data/coin/coin_models.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_dialogs.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/vip_admin_controller.dart';

/// 输入控件由弹层内的 State 持有，在退出动画结束、卸载后释放。
class CoinAdminMoneyForm extends StatefulWidget {
  const CoinAdminMoneyForm({
    super.key,
    required this.controller,
    required this.user,
    required this.packages,
    required this.adjust,
  });
  final VipAdminController controller;
  final AdminUserWallet user;
  final List<CoinPackage> packages;
  final bool adjust;

  @override
  State<CoinAdminMoneyForm> createState() => _CoinAdminMoneyFormState();
}

class _CoinAdminMoneyFormState extends State<CoinAdminMoneyForm> {
  final _note = TextEditingController();
  final _delta = TextEditingController();
  CoinPackage? _package;
  bool _working = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('账号：${widget.user.email}', style: ZhTypography.body(c)),
        Text(
          '当前余额：${widget.user.coinBalance} 金币',
          style: ZhTypography.callout(c),
        ),
        const SizedBox(height: ZhSpace.lg),
        if (widget.adjust)
          _field(
            context,
            '调整数量（正数增加，负数扣减）',
            _delta,
            keyboard: const TextInputType.numberWithOptions(signed: true),
          )
        else if (widget.packages.isEmpty)
          const ZhEmptyState(title: '暂无启用的充值套餐')
        else
          for (final package in widget.packages)
            Padding(
              padding: const EdgeInsets.only(bottom: ZhSpace.sm),
              child: ZhListTile(
                title: package.name,
                subtitle: '${package.priceText} · ${package.coins} 金币',
                trailing: ZhButton(
                  label: _package?.id == package.id ? '已选择' : '选择',
                  variant: _package?.id == package.id
                      ? ZhButtonVariant.primary
                      : ZhButtonVariant.secondary,
                  onPressed: _working
                      ? null
                      : () => setState(() => _package = package),
                ),
              ),
            ),
        const SizedBox(height: ZhSpace.md),
        _field(context, widget.adjust ? '备注（必填）' : '备注（选填）', _note),
        if (_error != null) ...[
          const SizedBox(height: ZhSpace.sm),
          Text(
            _error!,
            style: ZhTypography.callout(c).copyWith(color: c.error),
          ),
        ],
        const SizedBox(height: ZhSpace.lg),
        ZhButton(
          label: widget.adjust ? '确认调整' : '确认入账',
          loading: _working,
          onPressed: widget.adjust || _package != null ? _submit : null,
        ),
      ],
    );
  }

  Future<void> _submit() async {
    if (_working ||
        widget.controller.isClosed ||
        widget.controller.isSubmitting.value) {
      return;
    }
    final note = _note.text.trim();
    final deltaText = _delta.text.trim();
    final delta = RegExp(r'^[+-]?\d+$').hasMatch(deltaText)
        ? int.tryParse(deltaText)
        : null;
    if (widget.adjust && (note.isEmpty || delta == null || delta == 0)) {
      setState(() => _error = note.isEmpty ? '请填写备注' : '请输入非 0 的整数');
      return;
    }
    final package = _package;
    if (!widget.adjust && package == null) return;
    setState(() {
      _working = true;
      _error = null;
    });
    try {
      final confirmed = await showZhConfirm(
        context: context,
        title: widget.adjust ? '确认调整金币？' : '确认充值入账？',
        message: widget.adjust
            ? '用户：${widget.user.email}\n调整：${delta! > 0 ? '+' : ''}$delta 金币\n备注：$note\n调整不计入首充，也不触发邀请奖励。'
            : '用户：${widget.user.email}\n套餐：${package!.name}\n实收：${package.priceText}\n入账：+${package.coins} 金币\n备注：${note.isEmpty ? '无' : note}\n请核对实际收款后确认。',
        confirmLabel: widget.adjust ? '确认调整' : '确认入账',
        destructive: widget.adjust && delta! < 0,
      );
      if (!mounted || widget.controller.isClosed || !confirmed) return;
      // 确认框展示期间若查询目标变化，不允许把旧确认用于另一用户。
      if (widget.controller.userWallet.value?.userId != widget.user.userId ||
          widget.controller.normalizedEmail.toLowerCase() !=
              widget.user.email.toLowerCase()) {
        setState(() => _error = '查询用户已变化，请关闭面板后重新操作');
        return;
      }
      final success = widget.adjust
          ? await widget.controller.adjustCoins(deltaText, note)
          : await widget.controller.recharge(package!, note);
      if (!mounted || widget.controller.isClosed) return;
      // 退出动画期间仍 mounted；只关闭本面板，不能再弹出其下方页面。
      if (success && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _delta.dispose();
    super.dispose();
  }
}

class CoinAdminCatalogForm extends StatefulWidget {
  const CoinAdminCatalogForm({
    super.key,
    required this.controller,
    required this.isPlan,
    this.package,
    this.plan,
  });
  final VipAdminController controller;
  final bool isPlan;
  final CoinPackage? package;
  final VipPlan? plan;

  @override
  State<CoinAdminCatalogForm> createState() => _CoinAdminCatalogFormState();
}

class _CoinAdminCatalogFormState extends State<CoinAdminCatalogForm> {
  late final _name = TextEditingController(
    text: widget.plan?.name ?? widget.package?.name,
  );
  late final _amount = TextEditingController(
    text: widget.isPlan
        ? widget.plan?.days.toString()
        : widget.package == null
        ? null
        : (widget.package!.priceCents / 100).toStringAsFixed(2),
  );
  late final _coins = TextEditingController(
    text: widget.isPlan
        ? widget.plan?.coinCost.toString()
        : widget.package?.coins.toString(),
  );
  late final _sort = TextEditingController(
    text: (widget.plan?.sort ?? widget.package?.sort ?? 0).toString(),
  );
  late bool _enabled = widget.plan?.enabled ?? widget.package?.enabled ?? true;
  bool _saving = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _field(context, '名称', _name),
      const SizedBox(height: ZhSpace.md),
      _field(
        context,
        widget.isPlan ? '天数' : '价格（元）',
        _amount,
        keyboard: TextInputType.numberWithOptions(decimal: !widget.isPlan),
      ),
      const SizedBox(height: ZhSpace.md),
      _field(
        context,
        widget.isPlan ? '所需金币' : '金币数',
        _coins,
        keyboard: TextInputType.number,
      ),
      const SizedBox(height: ZhSpace.md),
      _field(
        context,
        '排序（数字越小越靠前）',
        _sort,
        keyboard: const TextInputType.numberWithOptions(signed: true),
      ),
      const SizedBox(height: ZhSpace.lg),
      ZhSegmented<bool>(
        segments: const [(true, '启用'), (false, '停用')],
        selected: _enabled,
        onChanged: (value) {
          if (!_saving) setState(() => _enabled = value);
        },
      ),
      const SizedBox(height: ZhSpace.lg),
      ZhButton(label: '保存套餐', loading: _saving, onPressed: _save),
    ],
  );

  Future<void> _save() async {
    if (_saving || widget.controller.isClosed) return;
    setState(() => _saving = true);
    try {
      final success = widget.isPlan
          ? await widget.controller.savePlan(
              id: widget.plan?.id,
              name: _name.text,
              daysText: _amount.text,
              costText: _coins.text,
              enabled: _enabled,
              sortText: _sort.text,
            )
          : await widget.controller.savePackage(
              id: widget.package?.id,
              name: _name.text,
              priceYuanText: _amount.text,
              coinsText: _coins.text,
              enabled: _enabled,
              sortText: _sort.text,
            );
      if (mounted &&
          !widget.controller.isClosed &&
          success &&
          ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  void dispose() {
    for (final controller in [_name, _amount, _coins, _sort]) {
      controller.dispose();
    }
    super.dispose();
  }
}

Widget _field(
  BuildContext context,
  String label,
  TextEditingController controller, {
  TextInputType? keyboard,
}) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    Text(label, style: ZhTypography.callout(ZhColors.of(context))),
    const SizedBox(height: ZhSpace.xs),
    ZhTextField(controller: controller, hint: label, keyboardType: keyboard),
  ],
);
