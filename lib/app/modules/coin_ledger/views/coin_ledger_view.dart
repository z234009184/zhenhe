import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/components/zh_button.dart';
import 'package:zhenhe/app/design/components/zh_empty_state.dart';
import 'package:zhenhe/app/design/components/zh_error_retry.dart';
import 'package:zhenhe/app/design/components/zh_list_tile.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/design/tokens/zh_metrics.dart';
import 'package:zhenhe/app/design/tokens/zh_typography.dart';

import '../controllers/coin_ledger_controller.dart';

class CoinLedgerView extends GetView<CoinLedgerController> {
  const CoinLedgerView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const ZhNavigationBar(title: '金币明细'),
      body: Obx(() {
        final loadingMore = controller.loadingMore.value;
        final error = controller.error.value;
        final hasMore = controller.hasMore.value;
        if (controller.loading.value) return const ZhLoading();
        if (controller.entries.isEmpty) {
          if (error != null) {
            return ZhErrorRetry(message: error, onRetry: controller.loadMore);
          }
          return const ZhEmptyState(title: '还没有金币记录');
        }
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZhSize.contentMaxWidth),
            child: ListView.separated(
              controller: controller.scrollController,
              padding: const EdgeInsets.all(ZhSpace.lg),
              itemCount: controller.entries.length + 1,
              separatorBuilder: (_, __) => const SizedBox(height: ZhSpace.sm),
              itemBuilder: (context, index) {
                if (index == controller.entries.length) {
                  if (loadingMore) return const ZhLoading();
                  if (error != null) {
                    return ZhErrorRetry(
                      message: error,
                      onRetry: controller.loadMore,
                    );
                  }
                  return hasMore
                      ? ZhButton(
                          label: '加载更多',
                          variant: ZhButtonVariant.text,
                          onPressed: controller.loadMore,
                        )
                      : Text(
                          '已显示全部记录',
                          textAlign: TextAlign.center,
                          style: ZhTypography.caption(c),
                        );
                }
                final entry = controller.entries[index];
                final time =
                    entry.createdAt?.toLocal().toString().split('.').first ??
                    '时间未知';
                return ZhListTile(
                  title: entry.kind.label,
                  subtitle: [
                    if (entry.note.isNotEmpty) entry.note,
                    time,
                  ].join('\n'),
                  trailing: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        entry.delta > 0 ? '+${entry.delta}' : '${entry.delta}',
                        style: ZhTypography.headline(c).copyWith(
                          color: entry.delta > 0 ? c.success : c.error,
                        ),
                      ),
                      Text(
                        '余额 ${entry.balanceAfter}',
                        style: ZhTypography.caption(c),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      }),
    );
  }
}
