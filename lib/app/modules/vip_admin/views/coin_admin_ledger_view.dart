import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/components/zh_text_field.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/vip_admin_controller.dart';
import '../widgets/coin_admin_record_tiles.dart';

class CoinAdminLedgerView extends StatefulWidget {
  const CoinAdminLedgerView({super.key});
  @override
  State<CoinAdminLedgerView> createState() => _CoinAdminLedgerViewState();
}

class _CoinAdminLedgerViewState extends State<CoinAdminLedgerView> {
  late final controller = Get.find<VipAdminController>();
  bool _showRecharges = false;
  String _filter = '';

  @override
  void initState() {
    super.initState();
    final argument = Get.arguments;
    controller.historyEmailController.text = argument is String ? argument : '';
    _filter = controller.historyEmailController.text;
    Future<void>.microtask(() {
      if (mounted && !controller.isClosed) _refresh();
    });
  }

  Future<void> _refresh() async {
    if (controller.isClosed) return;
    if (_showRecharges) {
      await controller.loadRecharges(email: _filter);
    } else {
      await controller.loadLedger(email: _filter);
    }
  }

  void _search() {
    setState(
      () => _filter = VipAdminController.sanitizeEmailInput(
        controller.historyEmailController.text,
      ),
    );
    controller.historyEmailController.text = _filter;
    _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: ZhColors.of(context).bg,
    appBar: const ZhNavigationBar(title: '金币流水'),
    body: SafeArea(
      child: !controller.isAllowedAdmin
          ? const ZhEmptyState(title: '无权限访问')
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: ZhSize.contentMaxWidth,
                ),
                child: ListView(
                  padding: const EdgeInsets.all(ZhSpace.lg),
                  children: [
                    ZhTextField(
                      controller: controller.historyEmailController,
                      hint: '按邮箱筛选，留空查看全局',
                      keyboardType: TextInputType.emailAddress,
                      onSubmitted: (_) => _search(),
                    ),
                    const SizedBox(height: ZhSpace.md),
                    Wrap(
                      spacing: ZhSpace.sm,
                      runSpacing: ZhSpace.sm,
                      children: [
                        ZhButton(label: '查询流水', onPressed: _search),
                        ZhButton(
                          label: '查看全局',
                          variant: ZhButtonVariant.secondary,
                          onPressed: () {
                            controller.historyEmailController.clear();
                            _search();
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: ZhSpace.lg),
                    ZhSegmented<bool>(
                      segments: const [(false, '金币流水'), (true, '充值记录')],
                      selected: _showRecharges,
                      onChanged: (value) {
                        if (_showRecharges == value) return;
                        setState(() => _showRecharges = value);
                        _refresh();
                      },
                    ),
                    const SizedBox(height: ZhSpace.md),
                    Text(
                      _filter.isEmpty ? '全部用户' : '当前用户：$_filter',
                      style: ZhTypography.callout(ZhColors.of(context)),
                    ),
                    if (_showRecharges)
                      Text(
                        '展示最近 200 笔充值记录',
                        style: ZhTypography.caption(ZhColors.of(context)),
                      ),
                    const SizedBox(height: ZhSpace.md),
                    Obx(() => _records()),
                  ],
                ),
              ),
            ),
    ),
  );

  Widget _records() {
    final loading = _showRecharges
        ? controller.rechargesLoading.value
        : controller.ledgerLoading.value;
    final error = _showRecharges
        ? controller.rechargesError.value
        : controller.ledgerError.value;
    final empty = _showRecharges
        ? controller.recharges.isEmpty
        : controller.ledger.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_showRecharges)
          for (final record in controller.recharges)
            CoinAdminRechargeTile(record: record)
        else
          for (final entry in controller.ledger)
            CoinAdminLedgerTile(entry: entry),
        if (loading) const ZhLoading(),
        if (error != null)
          ZhErrorRetry(
            message: error,
            onRetry: () {
              if (!_showRecharges && !empty) {
                controller.loadLedger(loadMore: true);
              } else {
                _refresh();
              }
            },
          ),
        if (!loading && error == null && empty)
          ZhEmptyState(title: _showRecharges ? '还没有充值记录' : '还没有金币流水'),
        if (!_showRecharges &&
            !loading &&
            error == null &&
            controller.ledgerHasMore.value)
          ZhButton(
            label: '加载更多',
            variant: ZhButtonVariant.secondary,
            onPressed: () => controller.loadLedger(loadMore: true),
          ),
      ],
    );
  }
}
