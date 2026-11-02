import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../design/components/zh_icon_button.dart';
import '../controllers/music_player_controller.dart';
import '../models/downloaded_track_record.dart';
import '../services/music_download_service.dart';
import '../widgets/music_image_widget.dart';
import '../widgets/music_visuals.dart';

class MusicDownloadView extends StatelessWidget {
  const MusicDownloadView({super.key});

  @override
  Widget build(BuildContext context) {
    final dlService = MusicDownloadService.to;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background.withValues(alpha: 0.9),
        elevation: 0,
        leading: ZhIconButton(
          tooltip: '返回',
          icon: CupertinoIcons.back,
          onPressed: () => Get.back(),
        ),
        title: Text(
          '离线音乐',
          style: AppTextStyle.headlineSmall.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
        centerTitle: true,
      ),
      body: MusicAmbientBackground(
        intensity: 0.55,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '管理下载任务与本地音乐',
                          style: AppTextStyle.bodyMedium.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Obx(() => _buildDirectoryCard(dlService)),
                      ],
                    ),
                  ),
                ),
                // 高频下载进度和已下载列表分开观察，避免每个网络分片都重新排序。
                Obx(() {
                  final downloading = dlService.downloadingTasks.keys.toList();
                  return _buildSection(
                    title: '正在下载 (${downloading.length})',
                    count: downloading.length,
                    itemBuilder: (context, index) => Obx(
                      () =>
                          _buildDownloadingItem(downloading[index], dlService),
                    ),
                  );
                }),
                Obx(() {
                  final downloaded = dlService.downloadedItems;
                  return _buildSection(
                    title: '已下载 (${downloaded.length})',
                    count: downloaded.length,
                    itemBuilder: (context, index) =>
                        _buildDownloadedItem(downloaded[index], dlService),
                  );
                }),
                Obx(
                  () => SliverToBoxAdapter(
                    child:
                        dlService.downloadingTasks.isEmpty &&
                            dlService.downloadedRecords.isEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 96),
                            child: Column(
                              children: [
                                Icon(
                                  CupertinoIcons.cloud_download,
                                  size: 64,
                                  color: AppColors.textTertiary,
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  '暂无下载记录',
                                  style: AppTextStyle.bodyMedium.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSection({
    required String title,
    required int count,
    required IndexedWidgetBuilder itemBuilder,
  }) {
    if (count == 0) return const SliverToBoxAdapter(child: SizedBox.shrink());
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 24, bottom: 12),
              child: Text(
                title,
                style: AppTextStyle.bodyLarge.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SliverList.builder(itemCount: count, itemBuilder: itemBuilder),
        ],
      ),
    );
  }

  Widget _buildDirectoryCard(MusicDownloadService service) {
    final isMobile = GetPlatform.isMobile;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppColors.divider.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(CupertinoIcons.folder, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              Text(
                '下载目录',
                style: AppTextStyle.bodyLarge.copyWith(
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            service.currentDownloadDirectoryLabel,
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isMobile
                ? '移动端无法稳定直接打开系统目录，建议把目录改到系统“文件”可见的位置，再通过歌曲菜单导出原文件。'
                : '桌面端支持直接打开目录或在文件夹中定位单曲。',
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textTertiary,
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (service.canRevealDirectory)
                _buildDirectoryAction(
                  icon: CupertinoIcons.folder_open,
                  label: '打开目录',
                  onTap: service.openDownloadDirectory,
                ),
              _buildDirectoryAction(
                icon: CupertinoIcons.folder_badge_plus,
                label: '更改目录',
                onTap: service.chooseDownloadDirectory,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDirectoryAction({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDownloadingItem(String uid, MusicDownloadService service) {
    final record = service.downloadedRecords[uid];
    final progress = service.downloadingTasks[uid] ?? 0.0;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: AppColors.mask.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: AppColors.divider.withValues(alpha: 0.08),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: record?.track?.cover != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: MusicImageWidget(
                      url: record!.track!.cover,
                      source: record.track!.source,
                      width: 50,
                      height: 50,
                    ),
                  )
                : Icon(
                    CupertinoIcons.arrow_down_to_line_alt,
                    color: AppColors.primary,
                    size: 24,
                  ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        record?.displayTitle ?? '匹配并解析资源中...',
                        style: AppTextStyle.bodyLarge.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (progress > 0)
                      Text(
                        '${(progress * 100).toStringAsFixed(1)}%',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: AppColors.primary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress > 0 ? progress : null,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                    minHeight: 6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => service.cancelDownload(uid),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  CupertinoIcons.stop_fill,
                  color: AppColors.error,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDownloadedItem(
    DownloadedTrackRecord record,
    MusicDownloadService service,
  ) {
    return GestureDetector(
      onTap: () => _playDownloadedRecord(service, record.uid),
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: AppColors.mask.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(
            color: AppColors.divider.withValues(alpha: 0.08),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            MusicImageWidget(
              url: record.track?.cover,
              source: record.track?.source,
              width: 50,
              height: 50,
              borderRadius: 12,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    record.displayTitle,
                    style: AppTextStyle.bodyLarge.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    record.displaySubtitle,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    record.fileName,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            IconButton(
              tooltip: '更多操作',
              icon: Icon(
                CupertinoIcons.ellipsis_circle,
                color: AppColors.textSecondary,
              ),
              onPressed: () => _showDownloadedRecordMenu(service, record),
            ),
          ],
        ),
      ),
    );
  }

  void _showDownloadedRecordMenu(
    MusicDownloadService service,
    DownloadedTrackRecord record,
  ) {
    final isMobile = GetPlatform.isMobile;

    showCupertinoModalPopup(
      context: Get.context!,
      builder: (context) => CupertinoActionSheet(
        title: Text(
          record.displayTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        message: Text(record.fileName),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Get.back();
              _playDownloadedRecord(service, record.uid);
            },
            child: const Text('打开文件'),
          ),
          if (isMobile)
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                service.exportDownloadedFile(record.uid);
              },
              child: const Text('导出到文件 App'),
            )
          else
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                service.openInFolder(record.uid);
              },
              child: const Text('在文件夹中显示'),
            ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Get.back();
              service.removeLocalFile(record.uid);
            },
            child: const Text('删除本地文件'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          isDefaultAction: true,
          onPressed: () => Get.back(),
          child: const Text('取消'),
        ),
      ),
    );
  }

  void _playDownloadedRecord(MusicDownloadService service, String trackUid) {
    if (!Get.isRegistered<MusicPlayerController>()) return;

    final track = service.buildPlayableTrack(trackUid);
    if (track == null) return;

    Get.find<MusicPlayerController>().playTrack(track);
  }
}
