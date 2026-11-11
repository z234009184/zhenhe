import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/components/zh_button.dart';
import '../../../design/components/zh_empty_state.dart';
import '../../../design/components/zh_list_tile.dart';
import '../../../design/components/zh_navigation_bar.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
import '../controllers/local_player_home_controller.dart';
import '../models/local_play_item.dart';

/// 审核可见面的播放器首页：本机视频、网络链接与最近播放。
class LocalPlayerHomeView extends GetView<LocalPlayerHomeController> {
  const LocalPlayerHomeView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Scaffold(
      backgroundColor: c.bg,
      appBar: const ZhNavigationBar(title: '播放器', showBack: false),
      body: GetBuilder<LocalPlayerHomeController>(
        builder: (controller) {
          return ListView(
            padding: const EdgeInsets.all(ZhSpace.lg),
            children: [
              _buildIntroCard(context, controller),
              const SizedBox(height: ZhSpace.xl),
              Text('最近播放', style: ZhTypography.headline(c)),
              const SizedBox(height: ZhSpace.sm),
              Obx(() {
                final items = controller.recent;
                if (items.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: ZhSpace.xl),
                    child: ZhEmptyState(title: '还没有播放记录'),
                  );
                }
                return Column(
                  children: [
                    for (final item in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: ZhSpace.sm),
                        child: _buildRecentTile(context, controller, item),
                      ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: ZhButton(
                        label: '清空记录',
                        variant: ZhButtonVariant.text,
                        onPressed: controller.clearRecent,
                      ),
                    ),
                  ],
                );
              }),
            ],
          );
        },
      ),
    );
  }

  Widget _buildIntroCard(
    BuildContext context,
    LocalPlayerHomeController controller,
  ) {
    final c = ZhColors.of(context);
    return Container(
      padding: const EdgeInsets.all(ZhSpace.lg),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(ZhRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('本机与网络播放', style: ZhTypography.title(c)),
          const SizedBox(height: ZhSpace.sm),
          Text(
            '选择手机或电脑中的视频文件，或粘贴 m3u8、mp4 等直链地址即可播放。应用不内置任何影视内容。',
            style: ZhTypography.callout(c),
          ),
          const SizedBox(height: ZhSpace.lg),
          Obx(
            () => ZhButton(
              label: '选择本机视频',
              icon: Icons.folder_open_rounded,
              loading: controller.isPicking.value,
              onPressed: controller.isPicking.value
                  ? null
                  : controller.pickLocalVideo,
            ),
          ),
          const SizedBox(height: ZhSpace.sm),
          ZhButton(
            label: '粘贴播放链接',
            icon: Icons.link_rounded,
            variant: ZhButtonVariant.secondary,
            onPressed: () => controller.inputLink(context),
          ),
        ],
      ),
    );
  }

  Widget _buildRecentTile(
    BuildContext context,
    LocalPlayerHomeController controller,
    LocalPlayItem item,
  ) {
    return ZhListTile(
      title: item.title,
      subtitle: item.isFile ? '本机文件' : item.target,
      leading: item.isFile ? Icons.video_file_outlined : Icons.language_rounded,
      trailing: Icon(
        Icons.play_arrow_rounded,
        color: ZhColors.of(context).brand,
      ),
      onTap: () => controller.playRecent(item),
    );
  }
}
