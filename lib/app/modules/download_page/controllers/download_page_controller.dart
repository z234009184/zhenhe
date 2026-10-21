import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../common/ios26_dialog.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../routes/app_pages.dart';
import '../../../utils/downloader/download_manager.dart';
import '../../../../app_session.dart';
import '../../../utils/toast_util.dart';

/// 下载页面控制器
///
/// 管理下载页面的状态和用户交互
enum DownloadTaskFilter { all, active, completed, attention }

class DownloadWorkGroup {
  const DownloadWorkGroup({required this.key, required this.tasks});

  final String key;
  final List<DownloadTask> tasks;

  DownloadTask get representative => tasks.first;
  int get completedCount =>
      tasks.where((task) => task.status == DownloadStatus.completed).length;
  int get activeCount => tasks
      .where(
        (task) =>
            task.status == DownloadStatus.downloading ||
            task.status == DownloadStatus.waiting,
      )
      .length;
  int get attentionCount => tasks
      .where(
        (task) =>
            task.status == DownloadStatus.failed ||
            task.status == DownloadStatus.paused ||
            task.status == DownloadStatus.notStarted ||
            task.hasMissingSegments,
      )
      .length;
  int get downloadedBytes =>
      tasks.fold(0, (sum, task) => sum + task.downloadedSize);
  double get progress {
    if (tasks.isEmpty) return 0;
    final total = tasks.fold<double>(0, (sum, task) {
      if (task.status == DownloadStatus.completed) return sum + 1;
      return sum + task.progress.clamp(0, 1);
    });
    return total / tasks.length;
  }

  bool get isCompleted => completedCount == tasks.length;
  DateTime get latestCreateTime => tasks
      .map((task) => task.createTime)
      .reduce((current, next) => next.isAfter(current) ? next : current);
  bool get hasActiveTasks => activeCount > 0;
  bool get hasResumableTasks => tasks.any(
    (task) =>
        task.status == DownloadStatus.paused ||
        task.status == DownloadStatus.failed ||
        task.status == DownloadStatus.notStarted ||
        task.hasMissingSegments,
  );
}

class DownloadPageController extends GetxController {
  DownloadPageController({DownloadManager? downloadManager})
    : _downloadManager = downloadManager ?? Get.find<DownloadManager>();

  final DownloadManager _downloadManager;
  final Rx<DownloadTaskFilter> selectedFilter = DownloadTaskFilter.all.obs;
  final Rx<List<String>> expandedGroupKeys = Rx<List<String>>(<String>[]);
  Worker? _loadingWorker;

  @override
  void onInit() {
    super.onInit();
    _initializeDownloads();

    // 监听DownloadManager的加载状态
    _loadingWorker = ever(_downloadManager.isLoading, (bool isLoading) {
      if (!isLoading) {
        // 加载完成后刷新UI
        update();
      }
    });
  }

  @override
  void onClose() {
    _loadingWorker?.dispose();
    super.onClose();
  }

  /// 初始化下载任务
  void _initializeDownloads() {
    // 恢复未完成的下载任务
    final tasks = _downloadManager.downloadTasks;
    for (final task in tasks) {
      if (task.status == DownloadStatus.downloading ||
          task.status == DownloadStatus.waiting) {
        _downloadManager.startDownload(task.id);
      }
    }
  }

  /// 获取下载任务列表
  List<DownloadTask> get downloadTasks => _downloadManager.downloadTasks;

  List<DownloadTask> get visibleDownloadTasks {
    switch (selectedFilter.value) {
      case DownloadTaskFilter.all:
        return downloadTasks;
      case DownloadTaskFilter.active:
        return downloadTasks.where(isActiveTask).toList();
      case DownloadTaskFilter.completed:
        return downloadTasks
            .where((task) => task.status == DownloadStatus.completed)
            .toList();
      case DownloadTaskFilter.attention:
        return downloadTasks.where(needsAttention).toList();
    }
  }

  List<DownloadWorkGroup> get visibleDownloadGroups =>
      groupTasks(visibleDownloadTasks, app.historyService.buildContentKey);

  bool isGroupExpanded(DownloadWorkGroup group) {
    return expandedGroupKeys.value.contains(group.key);
  }

  void toggleGroup(DownloadWorkGroup group) {
    final nextKeys = List<String>.from(expandedGroupKeys.value);
    if (nextKeys.contains(group.key)) {
      nextKeys.remove(group.key);
    } else {
      nextKeys.add(group.key);
    }
    expandedGroupKeys.value = nextKeys;
  }

  void onGroupCardTap(DownloadWorkGroup group) {
    toggleGroup(group);
  }

  static List<DownloadWorkGroup> groupTasks(
    Iterable<DownloadTask> tasks,
    String Function(MovieDetailEntity entity) buildKey,
  ) {
    final grouped = <String, List<DownloadTask>>{};
    for (final task in tasks) {
      final key = buildKey(task.movieEntity);
      grouped.putIfAbsent(key, () => []).add(task);
    }

    final result =
        grouped.entries.map((entry) {
            final sortedTasks = [...entry.value]
              ..sort((a, b) => a.episodeIndex.compareTo(b.episodeIndex));
            return DownloadWorkGroup(key: entry.key, tasks: sortedTasks);
          }).toList()
          ..sort((a, b) => b.latestCreateTime.compareTo(a.latestCreateTime));
    return result;
  }

  int get activeCount => downloadTasks.where(isActiveTask).length;

  int get completedCount => downloadTasks
      .where((task) => task.status == DownloadStatus.completed)
      .length;

  int get attentionCount => downloadTasks.where(needsAttention).length;

  int get totalDownloadedBytes => downloadTasks
      .where((task) => task.status == DownloadStatus.completed)
      .fold<int>(0, (sum, task) => sum + task.downloadedSize);

  bool isActiveTask(DownloadTask task) {
    return task.status == DownloadStatus.downloading ||
        task.status == DownloadStatus.waiting;
  }

  bool needsAttention(DownloadTask task) {
    return task.status == DownloadStatus.failed ||
        task.status == DownloadStatus.paused ||
        task.status == DownloadStatus.notStarted ||
        task.hasMissingSegments;
  }

  void selectFilter(DownloadTaskFilter filter) {
    selectedFilter.value = filter;
  }

  String filterLabel(DownloadTaskFilter filter) {
    switch (filter) {
      case DownloadTaskFilter.all:
        return '全部';
      case DownloadTaskFilter.active:
        return '进行中';
      case DownloadTaskFilter.completed:
        return '已完成';
      case DownloadTaskFilter.attention:
        return '待处理';
    }
  }

  int filterCount(DownloadTaskFilter filter) {
    switch (filter) {
      case DownloadTaskFilter.all:
        return downloadTasks.length;
      case DownloadTaskFilter.active:
        return activeCount;
      case DownloadTaskFilter.completed:
        return completedCount;
      case DownloadTaskFilter.attention:
        return attentionCount;
    }
  }

  /// 获取活跃的下载任务
  Map<String, DownloadTask> get activeDownloads =>
      _downloadManager.activeDownloads;

  /// 跳转到视频详情页
  Future<void> jumpToVideoDetail(DownloadTask task) async {
    if (task.status != DownloadStatus.completed) {
      ToastUtil.show('视频尚未下载完成');
      return;
    }

    final localPath = await _downloadManager.resolvePlayableFilePath(task);
    if (localPath == null) {
      ToastUtil.show('下载文件不存在，请重新下载');
      return;
    }

    final playbackEntity = buildOfflinePlaybackEntity(task, localPath);
    await Get.toNamed(
      Routes.VIDEO_DETAIL,
      arguments: {'movie': playbackEntity, 'offlinePlayback': true},
    );
  }

  static MovieDetailEntity buildOfflinePlaybackEntity(
    DownloadTask task,
    String localPath,
  ) {
    final entity = task.movieEntity.copy();
    final episodes = entity.getEpisodeList();
    if (task.episodeIndex >= 0 && task.episodeIndex < episodes.length) {
      episodes[task.episodeIndex].url = localPath;
    }
    entity.historyPlayIndex = task.episodeIndex;
    return entity;
  }

  /// 开始下载
  void startDownload(DownloadTask task) {
    _downloadManager.startDownload(task.id);
  }

  Future<void> repairDownload(DownloadTask task) =>
      _downloadManager.repairDownload(task.id);

  /// 暂停下载
  void pauseDownload(DownloadTask task) {
    _downloadManager.pauseDownload(task.id);
  }

  /// 恢复下载
  void resumeDownload(DownloadTask task) {
    _downloadManager.resumeDownload(task.id);
  }

  Future<void> pauseGroup(DownloadWorkGroup group) async {
    for (final task in group.tasks) {
      if (task.status == DownloadStatus.downloading ||
          task.status == DownloadStatus.waiting) {
        await _downloadManager.pauseDownload(task.id);
      }
    }
  }

  Future<void> resumeGroup(DownloadWorkGroup group) async {
    for (final task in group.tasks) {
      switch (task.status) {
        case DownloadStatus.paused:
          await _downloadManager.resumeDownload(task.id);
          break;
        case DownloadStatus.failed:
        case DownloadStatus.notStarted:
          await _downloadManager.startDownload(task.id);
          break;
        case DownloadStatus.completed:
          if (task.hasMissingSegments) {
            await _downloadManager.repairDownload(task.id);
          }
          break;
        case DownloadStatus.downloading:
        case DownloadStatus.waiting:
          break;
      }
    }
  }

  void deleteGroup(DownloadWorkGroup group) {
    showIOS26Dialog(
      context: Get.context!,
      title: '删除整部下载',
      content:
          '确定删除“${group.representative.movieEntity.vodName ?? '未知影视'}”的 ${group.tasks.length} 个下载任务及对应文件吗？此操作不可撤销。',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '删除整部',
          isDestructive: true,
          onPressed: () async {
            final ids = group.tasks.map((task) => task.id).toSet();
            for (final task in [...group.tasks]) {
              await _downloadManager.deleteDownload(task.id);
            }
            final remaining = downloadTasks
                .where((task) => ids.contains(task.id))
                .length;
            expandedGroupKeys.value = expandedGroupKeys.value
                .where((key) => key != group.key)
                .toList();
            Get.back();
            if (remaining == 0) {
              ToastUtil.show('已删除整部下载');
            } else {
              ToastUtil.show('部分任务删除失败，已保留 $remaining 个任务');
            }
          },
        ),
      ],
    );
  }

  /// 删除下载任务
  void deleteDownload(DownloadTask task) {
    _showDeleteConfirmDialog(task);
  }

  /// 删除所有下载任务
  void deleteAllDownloads() {
    if (downloadTasks.isEmpty) {
      ToastUtil.show('没有下载任务');
      return;
    }

    _showDeleteAllConfirmDialog();
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(DownloadTask task) {
    showIOS26Dialog(
      context: Get.context!,
      title: '确认删除',
      content: '确定要删除"${task.movieEntity.vodName}"的下载任务吗？',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '删除',
          isDestructive: true,
          onPressed: () async {
            try {
              await _downloadManager.deleteDownload(task.id);
              ToastUtil.show('删除成功');
            } catch (e) {
              logger.e('删除下载任务失败: $e');
              ToastUtil.show('删除失败');
            } finally {
              Get.back();
            }
          },
        ),
      ],
    );
  }

  /// 显示删除所有确认对话框
  void _showDeleteAllConfirmDialog() {
    showIOS26Dialog(
      context: Get.context!,
      title: '确认删除',
      content: '确定要删除所有下载任务吗？此操作不可撤销。',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '删除全部',
          isDestructive: true,
          onPressed: () async {
            try {
              await _downloadManager.deleteAllDownloads();
              ToastUtil.show('已删除所有下载任务');
            } catch (e) {
              logger.e('删除所有下载任务失败: $e');
              ToastUtil.show('删除失败');
            } finally {
              Get.back();
            }
          },
        ),
      ],
    );
  }

  /// 获取下载状态文本
  String getDownloadStatusText(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return '未开始';
      case DownloadStatus.downloading:
        return '下载中';
      case DownloadStatus.paused:
        return '已暂停';
      case DownloadStatus.completed:
        return '已完成';
      case DownloadStatus.failed:
        return '下载失败';
      case DownloadStatus.waiting:
        return '等待中';
    }
  }

  /// 获取下载状态颜色
  Color getDownloadStatusColor(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return Colors.grey;
      case DownloadStatus.downloading:
        return Colors.blue;
      case DownloadStatus.paused:
        return Colors.orange;
      case DownloadStatus.completed:
        return Colors.green;
      case DownloadStatus.failed:
        return Colors.red;
      case DownloadStatus.waiting:
        return Colors.amber;
    }
  }

  /// 获取下载状态图标
  IconData getDownloadStatusIcon(DownloadStatus status) {
    switch (status) {
      case DownloadStatus.notStarted:
        return CupertinoIcons.play_circle;
      case DownloadStatus.downloading:
        return CupertinoIcons.arrow_down_circle;
      case DownloadStatus.paused:
        return CupertinoIcons.pause_circle;
      case DownloadStatus.completed:
        return CupertinoIcons.checkmark_circle;
      case DownloadStatus.failed:
        return CupertinoIcons.xmark_circle;
      case DownloadStatus.waiting:
        return CupertinoIcons.clock;
    }
  }

  /// 格式化文件大小
  String formatFileSize(int bytes) {
    if (bytes < 1024) {
      return '$bytes B';
    } else if (bytes < 1024 * 1024) {
      return '${(bytes / 1024).toStringAsFixed(1)} KB';
    } else if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    } else {
      return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(1)} GB';
    }
  }

  /// 格式化下载速度
  String formatDownloadSpeed(int bytesPerSecond) {
    return '${formatFileSize(bytesPerSecond)}/s';
  }

  /// 格式化时间
  String formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inDays > 0) {
      return '${difference.inDays}天前';
    } else if (difference.inHours > 0) {
      return '${difference.inHours}小时前';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes}分钟前';
    } else {
      return '刚刚';
    }
  }

  /// 调试方法：检查存储数据
  void debugCheckStorage() {
    _downloadManager.debugCheckRawStorage();
    ToastUtil.show('调试信息已输出到控制台');
  }

  /// 调试方法：重新加载任务
  Future<void> debugReloadTasks() async {
    await _downloadManager.debugLoadTasks();
    update();
    ToastUtil.show('任务重新加载完成');
  }

  /// 调试方法：显示当前任务状态
  void debugShowTaskStatus() {
    logger.i('=== 当前任务状态检查 ===');
    for (int i = 0; i < downloadTasks.length; i++) {
      final task = downloadTasks[i];
      logger.i('任务 $i: ${task.id}');
      logger.i('  状态: ${task.status} (索引: ${task.status.index})');
      logger.i('  文件路径: ${task.filePath}');
      logger.i('  错误信息: ${task.errorMessage}');
    }
    logger.i('=== 当前任务状态检查完成 ===');
    ToastUtil.show('任务状态已输出到控制台');
  }
}
