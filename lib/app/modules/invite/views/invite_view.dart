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

import '../controllers/invite_controller.dart';

class InviteView extends GetView<InviteController> {
  const InviteView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const ZhNavigationBar(title: '邀请好友'),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: ZhSize.contentMaxWidth),
            child: Obx(() {
              final actionMessage = controller.actionMessage.value;
              final wallet = controller.wallet;
              final settings = controller.settings.value;
              final error = controller.error.value;
              final loadingMore = controller.loadingMore.value;
              final hasMore = controller.hasMore.value;
              final records = controller.invitees.toList();
              final code = wallet?.inviteCode ?? '';
              final canShareLink = controller.inviteLink != null;
              if (controller.loading.value) return const ZhLoading();
              return ListView(
                controller: controller.scrollController,
                padding: const EdgeInsets.all(ZhSpace.lg),
                children: [
                  Text('我的邀请码', style: ZhTypography.headline(c)),
                  const SizedBox(height: ZhSpace.sm),
                  Text(
                    code.isEmpty ? '--' : code,
                    style: ZhTypography.display(c),
                  ),
                  const SizedBox(height: ZhSpace.lg),
                  Text(
                    '分享邀请链接，好友在网页注册即可自动关联，再下载 App 登录。',
                    style: ZhTypography.body(c),
                  ),
                  const SizedBox(height: ZhSpace.lg),
                  Wrap(
                    spacing: ZhSpace.sm,
                    runSpacing: ZhSpace.sm,
                    children: [
                      ZhButton(
                        label: '复制邀请链接',
                        onPressed: canShareLink ? controller.copyLink : null,
                      ),
                      ZhButton(
                        label: '复制邀请码',
                        variant: ZhButtonVariant.secondary,
                        onPressed: code.isEmpty ? null : controller.copyCode,
                      ),
                      Builder(
                        builder: (context) => ZhButton(
                          label: '分享邀请链接',
                          variant: ZhButtonVariant.secondary,
                          onPressed: !canShareLink
                              ? null
                              : () {
                                  final box =
                                      context.findRenderObject() as RenderBox?;
                                  controller.share(
                                    sharePositionOrigin: box == null
                                        ? null
                                        : box.localToGlobal(Offset.zero) &
                                              box.size,
                                  );
                                },
                        ),
                      ),
                    ],
                  ),
                  if (actionMessage != null) ...[
                    const SizedBox(height: ZhSpace.sm),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        actionMessage,
                        style: ZhTypography.callout(c),
                      ),
                    ),
                  ],
                  const SizedBox(height: ZhSpace.xl),
                  if (settings != null)
                    Text(
                      settings.inviteRewardRate > 0
                          ? '好友通过邀请链接注册并关联，首次充值后你可获得其充值金币的 ${settings.ratePercentText}，单次最多 ${settings.inviteRewardCap} 金币'
                          : '邀请奖励暂未开启',
                      style: ZhTypography.body(c),
                    ),
                  const SizedBox(height: ZhSpace.lg),
                  Wrap(
                    spacing: ZhSpace.xl,
                    runSpacing: ZhSpace.sm,
                    children: [
                      Text(
                        '已邀请 ${wallet?.inviteeCount ?? 0} 人',
                        style: ZhTypography.headline(c),
                      ),
                      Text(
                        '累计奖励 ${wallet?.inviteRewardTotal ?? 0} 金币',
                        style: ZhTypography.headline(c),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZhSpace.xl),
                  Text('邀请记录', style: ZhTypography.title(c)),
                  const SizedBox(height: ZhSpace.sm),
                  for (final record in records) ...[
                    ZhListTile(
                      title: record.maskedEmail,
                      subtitle:
                          '注册日期：${record.registeredAt?.toLocal().toString().split(' ').first ?? '未知'}',
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: ZhSpace.lg,
                      ),
                      child: Text(
                        record.hasRecharged
                            ? '已首充 · +${record.rewardCoins} 金币'
                            : '未充值',
                        style: ZhTypography.callout(c),
                      ),
                    ),
                    const SizedBox(height: ZhSpace.sm),
                  ],
                  if (error != null)
                    ZhErrorRetry(message: error, onRetry: controller.loadMore)
                  else if (records.isEmpty)
                    const ZhEmptyState(title: '还没有邀请记录'),
                  if (loadingMore)
                    const ZhLoading()
                  else if (hasMore && error == null)
                    ZhButton(
                      label: '加载更多',
                      variant: ZhButtonVariant.text,
                      onPressed: controller.loadMore,
                    ),
                ],
              );
            }),
          ),
        ),
      ),
    );
  }
}
