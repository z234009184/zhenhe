import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/music_player_controller.dart';
import '../models/track_model.dart';
import '../services/music_download_service.dart';

class MusicDownloadButton extends StatelessWidget {
  final Track track;
  final Color? color;
  final double size;

  const MusicDownloadButton({
    super.key,
    required this.track,
    this.color,
    this.size = 24.0,
  });

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<MusicDownloadService>()) {
      Get.put(MusicDownloadService());
    }

    final dlService = MusicDownloadService.to;

    return Obx(() {
      final uid = track.uid;
      final isDownloaded = dlService.downloadedTracks.containsKey(uid);
      final isDownloading = dlService.downloadingTasks.containsKey(uid);
      final progress = dlService.downloadingTasks[uid] ?? 0.0;

      if (isDownloading) {
        final dlSize = size < 22.0 ? 22.0 : size;
        return GestureDetector(
          onTap: () {
            _showCancelDialog(context, dlService, uid);
          },
          child: Container(
            width: dlSize,
            height: dlSize,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: dlSize,
                  height: dlSize,
                  child: CircularProgressIndicator(
                    value: progress > 0 ? progress : null,
                    strokeWidth: 2.5,
                    backgroundColor: (color ?? AppColors.primary).withValues(
                      alpha: 0.15,
                    ),
                    valueColor: AlwaysStoppedAnimation<Color>(
                      color ?? AppColors.primary,
                    ),
                  ),
                ),
                Icon(
                  Icons.square_rounded,
                  size: dlSize * 0.4,
                  color: color ?? AppColors.primary,
                ),
              ],
            ),
          ),
        );
      }

      if (isDownloaded) {
        return IconButton(
          tooltip: '管理已下载歌曲',
          icon: Icon(Icons.download_done_rounded),
          iconSize: size,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          color: color ?? AppColors.primary,
          onPressed: () {
            _showDownloadedMenu(context, dlService, track);
          },
        ).animate().scale(duration: 400.ms);
      }

      return IconButton(
        tooltip: '下载歌曲',
        icon: const Icon(Icons.download_rounded),
        iconSize: size,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        color: color ?? AppColors.textPrimary,
        onPressed: () {
          dlService.startDownload(track);
        },
      );
    });
  }

  void _showCancelDialog(
    BuildContext context,
    MusicDownloadService service,
    String uid,
  ) {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('正在下载中'),
        actions: [
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              service.cancelDownload(uid);
              Get.back();
            },
            child: const Text('取消下载'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Get.back(),
          child: const Text('关闭'),
        ),
      ),
    );
  }

  void _showDownloadedMenu(
    BuildContext context,
    MusicDownloadService service,
    Track track,
  ) {
    final isMobile = GetPlatform.isMobile;

    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        message: const Text('已保存至本地，请选择操作'),
        actions: [
          if (isMobile) ...[
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                _playDownloadedTrack(service, track.uid);
              },
              child: const Text('打开文件'),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                service.exportDownloadedFile(track.uid);
              },
              child: const Text('导出到文件 App'),
            ),
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                service.chooseDownloadDirectory();
              },
              child: const Text('更改下载目录'),
            ),
          ] else
            CupertinoActionSheetAction(
              onPressed: () {
                Get.back();
                service.openInFolder(track.uid);
              },
              child: const Text('在文件夹中显示'),
            ),
          CupertinoActionSheetAction(
            onPressed: () {
              Get.back();
              service.startDownload(track, forceChooseDir: true);
            },
            child: const Text('重新下载'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () {
              Get.back();
              service.removeLocalFile(track.uid);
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

  void _playDownloadedTrack(MusicDownloadService service, String trackUid) {
    if (!Get.isRegistered<MusicPlayerController>()) return;

    final track = service.buildPlayableTrack(trackUid);
    if (track == null) {
      return;
    }

    Get.find<MusicPlayerController>().playTrack(track);
  }
}
