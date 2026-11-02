import 'package:flutter/material.dart';
import 'package:zhenhe/app/data/coin/coin_admin_models.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

String _date(DateTime? value) =>
    value?.toLocal().toString().split('.').first ?? '无';

class CoinAdminLedgerTile extends StatelessWidget {
  const CoinAdminLedgerTile({super.key, required this.entry});
  final AdminLedgerEntry entry;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return ZhListTile(
      title: '${entry.kind.label} · ${entry.email}',
      subtitle:
          '${_date(entry.createdAt)}\n余额 ${entry.balanceAfter}\n操作人：${entry.operatorEmail ?? '系统'}${entry.note.isEmpty ? '' : '\n备注：${entry.note}'}',
      trailing: Text(
        '${entry.delta > 0 ? '+' : ''}${entry.delta}',
        style: ZhTypography.headline(
          c,
        ).copyWith(color: entry.delta > 0 ? c.success : c.error),
      ),
    );
  }
}

class CoinAdminRechargeTile extends StatelessWidget {
  const CoinAdminRechargeTile({super.key, required this.record});
  final AdminRechargeRecord record;

  @override
  Widget build(BuildContext context) => ZhListTile(
    title:
        '${record.packageName} · +${record.coins} 金币${record.isFirst ? '（首充）' : ''}',
    subtitle:
        '${record.email}\n¥${(record.priceCents / 100).toStringAsFixed(2)} · ${_date(record.createdAt)}\n操作人：${record.operatorEmail ?? '无'}${record.note.isEmpty ? '' : '\n备注：${record.note}'}',
  );
}
