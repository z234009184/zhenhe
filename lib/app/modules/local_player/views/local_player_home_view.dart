import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/components/zh_button.dart';
import '../../../design/components/zh_ambient_surface.dart';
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
          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: ZhSize.formMaxWidth * 2,
              ),
              child: ListView(
                padding: const EdgeInsets.all(ZhSpace.lg),
                children: [
                  _buildIntroCard(context, controller),
                  const SizedBox(height: ZhSpace.xl),
                  Row(
                    children: [
                      Icon(
                        Icons.history_rounded,
                        color: c.blue,
                        size: ZhSpace.xl,
                      ),
                      const SizedBox(width: ZhSpace.sm),
                      Expanded(
                        child: Text('最近播放', style: ZhTypography.headline(c)),
                      ),
                    ],
                  ),
                  const SizedBox(height: ZhSpace.sm),
                  Obx(() {
                    final items = controller.recent;
                    if (items.isEmpty) {
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: ZhSpace.xl),
                        child: ZhEmptyState(
                          title: '还没有播放记录',
                          message: '打开一段视频，下次从这里继续。',
                        ),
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
              ),
            ),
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
    return ZhAmbientSurface(
      accent: c.teal,
      secondaryAccent: c.blue,
      padding: const EdgeInsets.all(ZhSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: ExcludeSemantics(
              child: Container(
                width: ZhSize.featureArt,
                height: ZhSize.featureArt,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      c.teal.withValues(alpha: 0.18),
                      c.blue.withValues(alpha: 0.1),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(ZhRadius.hero),
                  border: Border.all(color: c.teal.withValues(alpha: 0.2)),
                ),
                child: Icon(
                  Icons.play_circle_outline_rounded,
                  size: ZhSize.featureIcon,
                  color: c.teal,
                ),
              ),
            ),
          ),
          const SizedBox(height: ZhSpace.xl),
          Text('本机与网络播放', style: ZhTypography.title(c)),
          const SizedBox(height: ZhSpace.sm),
          Text('选择设备中的视频，或粘贴播放链接，随时开启你的放映时间。', style: ZhTypography.callout(c)),
          const SizedBox(height: ZhSpace.sm),
          Text(
            '支持 m3u8、mp4 等直链地址。应用不内置任何影视内容。',
            style: ZhTypography.caption(c),
          ),
          const SizedBox(height: ZhSpace.xl),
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
    final c = ZhColors.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(ZhRadius.sheet),
      child: ZhListTile(
        title: item.title,
        subtitle: item.isFile ? '本机文件' : item.target,
        leading: item.isFile
            ? Icons.video_file_outlined
            : Icons.language_rounded,
        trailing: Icon(
          Icons.play_arrow_rounded,
          color: item.isFile ? c.teal : c.blue,
        ),
        onTap: () => controller.playRecent(item),
      ),
    );
  }
}
