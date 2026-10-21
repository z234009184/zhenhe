import 'dart:io';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';

import '../../data/movie_detail_entity.dart';
import '../../../app_session.dart';
import '../toast_util.dart';
import 'mp4_downloader.dart';
import 'm3u8_downloader.dart';

/// 下载状态枚举
enum DownloadStatus {
  /// 未开始
  notStarted,

  /// 下载中
  downloading,

  /// 暂停
  paused,

  /// 下载完成
  completed,

  /// 下载失败
  failed,

  /// 等待中
  waiting,
}

/// 备用播放源信息
class AlternativeSource {
  final String sourceName; // 源名称
  final String sourceUrl; // 源URL
  final int flag; // 源标识(100=备用,101=兑换等)
  final String episodeUrl; // 剧集播放URL

  const AlternativeSource({
    required this.sourceName,
    required this.sourceUrl,
    required this.flag,
    required this.episodeUrl,
  });

  Map<String, dynamic> toJson() {
    return {
      'sourceName': sourceName,
      'sourceUrl': sourceUrl,
      'flag': flag,
      'episodeUrl': episodeUrl,
    };
  }

  factory AlternativeSource.fromJson(Map<String, dynamic> json) {
    return AlternativeSource(
      sourceName: json['sourceName'] ?? '',
      sourceUrl: json['sourceUrl'] ?? '',
      flag: json['flag'] ?? 0,
      episodeUrl: json['episodeUrl'] ?? '',
    );
  }
}

/// 下载任务信息
class DownloadTask {
  final String id;
  final MovieDetailEntity movieEntity;
  final int episodeIndex;
  final String videoUrl;
  final String fileName;
  final String filePath;
  final int fileSize;
  final int downloadedSize;
  final DownloadStatus status;
  final double progress;
  final DateTime createTime;
  final DateTime? completeTime;
  final String? errorMessage;
  final bool isM3U8;
  final int missingSegmentCount;

  bool get hasMissingSegments => isM3U8 && missingSegmentCount > 0;
  String? get missingSegmentsMessage => hasMissingSegments
      ? '缺失 $missingSegmentCount 个片段，播放时可能跳过部分内容，可补下载'
      : null;

  // 🔥 多源支持字段
  final String sourceName; // 当前使用的源名称
  final List<AlternativeSource>? allSources; // 所有可用源
  final int currentSourceIndex; // 当前源索引
  final int retryCount; // 当前源重试次数

  DownloadTask({
    required this.id,
    required this.movieEntity,
    required this.episodeIndex,
    required this.videoUrl,
    required this.fileName,
    required this.filePath,
    required this.fileSize,
    required this.downloadedSize,
    required this.status,
    required this.progress,
    required this.createTime,
    this.completeTime,
    this.errorMessage,
    required this.isM3U8,
    this.missingSegmentCount = 0,
    this.sourceName = '',
    this.allSources,
    this.currentSourceIndex = 0,
    this.retryCount = 0,
  });

  DownloadTask copyWith({
    String? id,
    MovieDetailEntity? movieEntity,
    int? episodeIndex,
    String? videoUrl,
    String? fileName,
    String? filePath,
    int? fileSize,
    int? downloadedSize,
    DownloadStatus? status,
    double? progress,
    DateTime? createTime,
    DateTime? completeTime,
    String? errorMessage,
    bool? isM3U8,
    int? missingSegmentCount,
    bool clearErrorMessage = false,
    String? sourceName,
    List<AlternativeSource>? allSources,
    int? currentSourceIndex,
    int? retryCount,
  }) {
    return DownloadTask(
      id: id ?? this.id,
      movieEntity: movieEntity ?? this.movieEntity,
      episodeIndex: episodeIndex ?? this.episodeIndex,
      videoUrl: videoUrl ?? this.videoUrl,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      fileSize: fileSize ?? this.fileSize,
      downloadedSize: downloadedSize ?? this.downloadedSize,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      createTime: createTime ?? this.createTime,
      completeTime: completeTime ?? this.completeTime,
      errorMessage: clearErrorMessage
          ? null
          : (errorMessage ?? this.errorMessage),
      isM3U8: isM3U8 ?? this.isM3U8,
      missingSegmentCount: missingSegmentCount ?? this.missingSegmentCount,
      sourceName: sourceName ?? this.sourceName,
      allSources: allSources ?? this.allSources,
      currentSourceIndex: currentSourceIndex ?? this.currentSourceIndex,
      retryCount: retryCount ?? this.retryCount,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'movieEntity': movieEntity.toJson(),
      'episodeIndex': episodeIndex,
      'videoUrl': videoUrl,
      'fileName': fileName,
      'filePath': filePath,
      'fileSize': fileSize,
      'downloadedSize': downloadedSize,
      'status': status.index,
      'progress': progress,
      'createTime': createTime.millisecondsSinceEpoch,
      'completeTime': completeTime?.millisecondsSinceEpoch,
      'errorMessage': errorMessage,
      'isM3U8': isM3U8,
      'missingSegmentCount': missingSegmentCount,
      'sourceName': sourceName,
      'allSources': allSources?.map((s) => s.toJson()).toList(),
      'currentSourceIndex': currentSourceIndex,
      'retryCount': retryCount,
    };
  }

  factory DownloadTask.fromJson(Map<String, dynamic> json) {
    return DownloadTask(
      id: json['id'],
      movieEntity: MovieDetailEntity.fromJson(json['movieEntity']),
      episodeIndex: json['episodeIndex'],
      videoUrl: json['videoUrl'],
      fileName: json['fileName'],
      filePath: json['filePath'],
      fileSize: json['fileSize'],
      downloadedSize: json['downloadedSize'],
      status: DownloadStatus.values[json['status']],
      progress: json['progress'],
      createTime: DateTime.fromMillisecondsSinceEpoch(json['createTime']),
      completeTime: json['completeTime'] != null
          ? DateTime.fromMillisecondsSinceEpoch(json['completeTime'])
          : null,
      errorMessage: json['errorMessage'],
      isM3U8: json['isM3U8'],
      missingSegmentCount: json['missingSegmentCount'] as int? ?? 0,
      sourceName: json['sourceName'] ?? '',
      allSources: json['allSources'] != null
          ? (json['allSources'] as List)
                .map((s) => AlternativeSource.fromJson(s))
                .toList()
          : null,
      currentSourceIndex: json['currentSourceIndex'] ?? 0,
      retryCount: json['retryCount'] ?? 0,
    );
  }
}

/// 全局下载管理器
///
/// 负责管理所有下载任务，包括：
/// - 下载任务的创建、开始、暂停、恢复、删除
/// - 下载进度监控和状态更新
/// - 下载队列管理
/// - 存储管理
class DownloadManager extends GetxController {
  DownloadManager({M3U8Downloader? m3u8Downloader})
    : _m3u8Downloader = m3u8Downloader ?? M3U8Downloader();

  static const int _maxConcurrentDownloads = 3;
  final RxList<DownloadTask> _downloadTasks = <DownloadTask>[].obs;
  final RxMap<String, DownloadTask> _activeDownloads =
      <String, DownloadTask>{}.obs;
  final RxInt _currentConcurrentDownloads = 0.obs;
  final Set<String> _startingTasks = {};

  // 加载状态
  final RxBool isLoading = false.obs;

  late Directory _downloadDirectory;
  late Directory _m3u8DownloadDirectory;

  // 下载器实例
  final MP4Downloader _mp4Downloader = MP4Downloader();
  final M3U8Downloader _m3u8Downloader;

  @override
  void onInit() {
    super.onInit();
    _initializeDirectories();
    _setupDownloaders();
    // 延迟加载任务，确保AppSession已初始化
    _delayedLoadTasks();
  }

  void _delayedLoadTasks({int retryCount = 0}) {
    const maxRetries = 20; // 最多重试20次，总共10秒
    const retryDelay = Duration(milliseconds: 500);

    Future.delayed(retryDelay, () {
      try {
        // 尝试访问 app 变量，如果未初始化会抛出异常
        final _ = app;
        _loadDownloadTasks();
      } catch (e) {
        if (retryCount < maxRetries) {
          logger.w('AppSession 未初始化，继续等待 (${retryCount + 1}/$maxRetries): $e');
          _delayedLoadTasks(retryCount: retryCount + 1);
        } else {
          logger.e('AppSession 初始化超时，跳过加载下载任务: $e');
          isLoading.value = false;
        }
      }
    });
  }

  /// 获取所有下载任务
  List<DownloadTask> get downloadTasks => _downloadTasks;

  /// 调试方法：手动触发加载任务
  Future<void> debugLoadTasks() async {
    logger.i('=== 开始调试加载任务 ===');
    await _loadDownloadTasks();
    logger.i('=== 调试加载任务完成 ===');
  }

  /// 调试方法：检查存储的原始数据
  void debugCheckRawStorage() {
    try {
      // 尝试访问 app 变量，如果未初始化会抛出异常
      final _ = app;
      final downloadBox = app.downloadBox;
      final savedTasks = downloadBox.read('download_tasks');
      logger.i('=== 原始存储数据检查 ===');
      logger.i('存储数据类型: ${savedTasks.runtimeType}');
      logger.i('存储数据: $savedTasks');

      if (savedTasks is List) {
        logger.i('存储任务数量: ${savedTasks.length}');
        for (int i = 0; i < savedTasks.length; i++) {
          final taskData = savedTasks[i];
          logger.i('任务 $i 原始数据: $taskData');
          if (taskData is Map) {
            logger.i('任务 $i 状态索引: ${taskData['status']}');
            logger.i(
              '任务 $i 状态名称: ${DownloadStatus.values[taskData['status'] ?? 0]}',
            );
          }
        }
      }
      logger.i('=== 原始存储数据检查完成 ===');
    } catch (e) {
      logger.e('检查原始存储数据失败: $e');
    }
  }

  /// 调试方法：手动触发保存任务
  void debugSaveTasks() {
    logger.i('=== 开始调试保存任务 ===');
    _saveDownloadTasks();
    logger.i('=== 调试保存任务完成 ===');
  }

  /// 调试方法：检查存储数据
  void debugCheckStorage() {
    try {
      // 尝试访问 app 变量，如果未初始化会抛出异常
      final _ = app;
      final downloadBox = app.downloadBox;
      final savedTasks = downloadBox.read('download_tasks');
      logger.i('=== 存储数据检查 ===');
      logger.i('存储数据: $savedTasks');
      logger.i('数据类型: ${savedTasks.runtimeType}');
      if (savedTasks is List) {
        logger.i('存储任务数量: ${savedTasks.length}');
        for (int i = 0; i < savedTasks.length; i++) {
          logger.i('任务 $i: ${savedTasks[i]}');
        }
      }
      logger.i('=== 存储数据检查完成 ===');
    } catch (e) {
      logger.e('检查存储数据失败: $e');
    }
  }

  /// 获取活跃的下载任务
  Map<String, DownloadTask> get activeDownloads => _activeDownloads;

  /// 获取下载目录
  Directory get downloadDirectory => _downloadDirectory;

  /// 获取M3U8下载目录
  Directory get m3u8DownloadDirectory => _m3u8DownloadDirectory;

  /// 初始化下载目录
  Future<void> _initializeDirectories() async {
    try {
      if (Platform.isAndroid || Platform.isIOS) {
        // 移动端：使用应用文档目录
        final appDir = await getApplicationDocumentsDirectory();
        _downloadDirectory = Directory('${appDir.path}/DBVideo');
        _m3u8DownloadDirectory = Directory('${appDir.path}/DBVideo/M3U8');
      } else {
        // 桌面端：使用用户下载目录
        final downloadDir = await getDownloadsDirectory();
        if (downloadDir != null) {
          _downloadDirectory = Directory('${downloadDir.path}/DBVideo');
          _m3u8DownloadDirectory = Directory(
            '${downloadDir.path}/DBVideo/M3U8',
          );
        } else {
          // 如果无法获取下载目录，使用应用文档目录
          final appDir = await getApplicationDocumentsDirectory();
          _downloadDirectory = Directory('${appDir.path}/DBVideo');
          _m3u8DownloadDirectory = Directory('${appDir.path}/DBVideo/M3U8');
        }
      }

      // 创建目录
      await _downloadDirectory.create(recursive: true);
      await _m3u8DownloadDirectory.create(recursive: true);

      logger.i('下载目录初始化完成: ${_downloadDirectory.path}');
    } catch (e) {
      logger.e('初始化下载目录失败: $e');
      ToastUtil.show('初始化下载目录失败');
    }
  }

  /// 设置下载器
  void _setupDownloaders() {
    // 设置MP4下载器回调
    _mp4Downloader.onProgress = (taskId, progress, downloadedSize, totalSize) {
      _updateTaskProgress(taskId, progress, downloadedSize, totalSize);
    };

    _mp4Downloader.onComplete = (taskId) {
      _onDownloadComplete(taskId);
    };

    _mp4Downloader.onError = (taskId, error) {
      _onDownloadError(taskId, error);
    };

    // 设置M3U8下载器回调
    _m3u8Downloader.onProgress = (taskId, progress) {
      _updateTaskProgress(taskId, progress, 0, 0);
    };

    _m3u8Downloader.onComplete = (taskId, missingSegments) {
      _onDownloadComplete(taskId, missingSegments: missingSegments);
    };
    // 缺片超限时保留当前源的文件供补下载，不自动换源混用切片。
    _m3u8Downloader.onIncomplete = _onIncompleteDownload;

    _m3u8Downloader.onError = (taskId, error) {
      _onDownloadError(taskId, error);
    };
  }

  /// 加载下载任务
  Future<void> _loadDownloadTasks() async {
    isLoading.value = true;
    try {
      // 尝试访问 app 变量，如果未初始化会抛出异常
      final _ = app;
      final downloadBox = app.downloadBox;
      final savedTasks = downloadBox.read('download_tasks') as List<dynamic>?;

      logger.i('开始加载下载任务');

      if (savedTasks != null) {
        _downloadTasks.clear();
        logger.i('找到${savedTasks.length}个已保存的任务');

        for (int i = 0; i < savedTasks.length; i++) {
          try {
            final taskData = savedTasks[i];

            var task = DownloadTask.fromJson(
              Map<String, dynamic>.from(taskData),
            );

            logger.i(
              '任务解析成功: ${task.id}, 状态: ${task.status} (索引: ${task.status.index}), 文件路径: ${task.filePath}',
            );
            logger.i('原始数据状态索引: ${taskData['status']}');

            // 验证已完成任务的文件是否存在
            if (task.status == DownloadStatus.completed) {
              logger.i('开始检查已完成任务的文件: ${task.id}, 状态: ${task.status}');
              logger.i('任务文件路径: ${task.filePath}');
              logger.i('任务是否为M3U8: ${task.isM3U8}');

              // 对于M3U8格式，跳过文件存在性检查，直接信任存储的状态
              // 因为M3U8文件结构复杂，简单的文件检查可能不准确
              if (task.isM3U8) {
                logger.i('M3U8格式任务，跳过文件检查，保持完成状态: ${task.id}');
              } else {
                // 只对非M3U8格式进行文件检查
                final fileExists = await _checkFileExists(task);
                logger.i('检查文件存在性结果: ${task.filePath} -> $fileExists');

                if (!fileExists) {
                  logger.w('已完成任务的文件不存在，标记为失败: ${task.id}');
                  task = task.copyWith(
                    status: DownloadStatus.failed,
                    errorMessage: '文件不存在',
                  );
                  logger.w('任务状态已更新为: ${task.status}');
                } else {
                  logger.i('文件存在，保持完成状态: ${task.id}');
                }
              }
            }

            _downloadTasks.add(task);
            logger.i('任务添加成功: ${task.id}');
          } catch (e) {
            logger.e('加载下载任务失败 (索引 $i): $e');
          }
        }
        logger.i('加载下载任务完成，共${_downloadTasks.length}个任务');
      } else {
        _downloadTasks.clear();
        logger.i('没有找到已保存的下载任务');
      }
    } catch (e) {
      logger.e('加载下载任务失败: $e');
      _downloadTasks.clear();
    } finally {
      isLoading.value = false;
    }
  }

  /// 保存下载任务
  void _saveDownloadTasks() {
    try {
      // 尝试访问 app 变量，如果未初始化会抛出异常
      final _ = app;
      final downloadBox = app.downloadBox;
      final tasksJson = _downloadTasks.map((task) => task.toJson()).toList();

      logger.i('开始保存下载任务，共${_downloadTasks.length}个任务');
      for (int i = 0; i < _downloadTasks.length; i++) {
        final task = _downloadTasks[i];
        logger.i(
          '保存任务 $i: ${task.id}, 状态: ${task.status} (索引: ${task.status.index}), 文件路径: ${task.filePath}',
        );
      }

      downloadBox.write('download_tasks', tasksJson);
      logger.i('下载任务保存完成，共${_downloadTasks.length}个任务');
    } catch (e) {
      logger.e('保存下载任务失败: $e');
    }
  }

  /// 创建下载任务
  /// [allSourceMovies] 所有可用源(用于备用源切换)
  Future<DownloadTask?> createDownloadTask(
    MovieDetailEntity movieEntity,
    int episodeIndex, {
    List<MovieDetailEntity>? allSourceMovies,
  }) async {
    try {
      final episodes = movieEntity.getEpisodeList();
      if (episodeIndex < 0 || episodeIndex >= episodes.length) {
        ToastUtil.show('剧集索引无效');
        return null;
      }

      final episode = episodes[episodeIndex];
      final videoUrl = episode.url;

      if (videoUrl.isEmpty) {
        ToastUtil.show('视频地址无效');
        return null;
      }

      // 检查是否已存在相同任务
      final taskId = _generateTaskId(movieEntity, episodeIndex);
      final existingTask = _downloadTasks.firstWhereOrNull(
        (task) => task.id == taskId,
      );
      if (existingTask != null) {
        ToastUtil.show('该视频已在下载列表中');
        return existingTask;
      }

      // 🔥 判断视频格式 - 需要先解析才能知道真实格式
      bool isM3U8 = false;
      String finalVideoUrl = videoUrl;

      // 如果有解析配置,先解析获取真实 URL和格式
      if (movieEntity.vodReurl != null && movieEntity.vodReurl!.isNotEmpty) {
        try {
          logger.i('📡 检测到需要解析的URL,开始解析获取真实格式...');
          final parsedUrl = await app.jsonParseWithUrl(
            videoUrl,
            movieEntity.vodReurl,
          );

          // 解析成功,使用解析后的URL
          finalVideoUrl = parsedUrl;

          // 根据解析后的URL判断格式
          if (parsedUrl.contains('.m3u8') || parsedUrl.contains('m3u8')) {
            isM3U8 = true;
            logger.i('✅ 解析后格式: M3U8');
          } else if (parsedUrl.contains('.mp4')) {
            isM3U8 = false;
            logger.i('✅ 解析后格式: MP4');
          } else {
            // 默认尝试作为M3U8处理(HLS流通常不带后缀)
            isM3U8 = true;
            logger.w('⚠️ 无法从 URL判断格式,默认尝试M3U8: $parsedUrl');
          }
        } catch (e) {
          logger.e('❌ 解析URL失败,使用原始URL: $e');
          // 解析失败,回退到原始判断
          isM3U8 = videoUrl.contains('.m3u8'); // 仅检查.m3u8,不检查.html
        }
      } else {
        // 无需解析,直接判断
        isM3U8 = videoUrl.contains('.m3u8');
      }

      final fileName = _generateFileName(movieEntity, episodeIndex, isM3U8);
      final filePath = isM3U8
          ? '${_m3u8DownloadDirectory.path}/${taskId.hashCode}/index.m3u8'
          : '${_downloadDirectory.path}/$fileName';

      // 🔥 构建备用源列表
      List<AlternativeSource>? alternativeSources;
      if (allSourceMovies != null && allSourceMovies.isNotEmpty) {
        alternativeSources = [];

        for (var sourceMovie in allSourceMovies) {
          try {
            final sourceEpisodes = sourceMovie.getEpisodeList();
            if (episodeIndex < sourceEpisodes.length) {
              final sourceEpisodeUrl = sourceEpisodes[episodeIndex].url;
              if (sourceEpisodeUrl.isNotEmpty) {
                alternativeSources.add(
                  AlternativeSource(
                    sourceName: sourceMovie.sourceName.isEmpty
                        ? '未知源'
                        : sourceMovie.sourceName,
                    sourceUrl: sourceMovie.sourceUrl,
                    flag: sourceMovie.flag,
                    episodeUrl: sourceEpisodeUrl,
                  ),
                );
              }
            }
          } catch (e) {
            logger.w('提取源 ${sourceMovie.sourceName} 剧集失败: $e');
          }
        }

        logger.i('🔥 找到 ${alternativeSources.length} 个备用源');
      }

      // 创建下载任务
      final task = DownloadTask(
        id: taskId,
        movieEntity: movieEntity,
        episodeIndex: episodeIndex,
        videoUrl: finalVideoUrl, // 🔥 使用解析后的真实URL
        fileName: fileName,
        filePath: filePath,
        fileSize: 0,
        downloadedSize: 0,
        status: DownloadStatus.notStarted,
        progress: 0.0,
        createTime: DateTime.now(),
        isM3U8: isM3U8,
        sourceName: movieEntity.sourceName,
        allSources: alternativeSources,
        currentSourceIndex: 0,
        retryCount: 0,
      );

      _downloadTasks.add(task);
      _saveDownloadTasks();
      // 通知GetBuilder更新
      update();

      logger.i('创建下载任务成功: $taskId');
      return task;
    } catch (e) {
      logger.e('创建下载任务失败: $e');
      ToastUtil.show('创建下载任务失败');
      return null;
    }
  }

  /// 开始下载
  Future<void> startDownload(String taskId) async {
    if (!_startingTasks.add(taskId)) return;
    try {
      final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
      if (taskIndex == -1) {
        ToastUtil.show('下载任务不存在');
        return;
      }

      final task = _downloadTasks[taskIndex];

      // 检查任务状态
      if (task.status == DownloadStatus.downloading) {
        ToastUtil.show('任务正在下载中');
        return;
      }

      if (task.status == DownloadStatus.completed) {
        ToastUtil.show('任务已完成');
        return;
      }

      // 检查权限
      if (!await _checkStoragePermission()) {
        _showPermissionDeniedDialog();
        return;
      }

      // 检查并发下载数量
      if (_currentConcurrentDownloads.value >= _maxConcurrentDownloads) {
        // 添加到等待队列
        _updateTaskStatus(taskId, DownloadStatus.waiting);
        ToastUtil.show('下载队列已满，任务已加入等待队列');
        return;
      }

      // 更新任务状态
      _updateTaskStatus(taskId, DownloadStatus.downloading);
      _activeDownloads[taskId] = task;
      _currentConcurrentDownloads.value++;

      // 开始下载
      if (task.isM3U8) {
        await _m3u8Downloader.startDownload(task);
      } else {
        await _mp4Downloader.startDownload(task);
      }

      logger.i('开始下载: $taskId');
    } catch (e) {
      logger.e('开始下载失败: $e');
      _onDownloadError(taskId, e.toString());
    } finally {
      _startingTasks.remove(taskId);
    }
  }

  /// 暂停下载
  Future<void> pauseDownload(String taskId) async {
    try {
      final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
      if (taskIndex != -1 &&
          _downloadTasks[taskIndex].status == DownloadStatus.waiting) {
        _updateTaskStatus(taskId, DownloadStatus.paused);
        logger.i('暂停等待中的下载: $taskId');
        return;
      }

      final task = _activeDownloads[taskId];
      if (task == null) {
        ToastUtil.show('下载任务不存在或未在下载中');
        return;
      }

      if (task.isM3U8) {
        await _m3u8Downloader.pauseDownload(taskId);
      } else {
        await _mp4Downloader.pauseDownload(taskId);
      }

      _updateTaskStatus(taskId, DownloadStatus.paused);
      _releaseDownloadSlot(taskId);

      // 开始下一个等待中的任务
      _startNextWaitingTask();

      logger.i('暂停下载: $taskId');
    } catch (e) {
      logger.e('暂停下载失败: $e');
      ToastUtil.show('暂停下载失败');
    }
  }

  /// 恢复下载
  Future<void> resumeDownload(String taskId) async {
    try {
      final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
      if (taskIndex == -1) {
        ToastUtil.show('下载任务不存在');
        return;
      }

      final task = _downloadTasks[taskIndex];

      if (task.status != DownloadStatus.paused) {
        ToastUtil.show('任务状态不支持恢复');
        return;
      }

      // 检查并发下载数量
      if (_currentConcurrentDownloads.value >= _maxConcurrentDownloads) {
        _updateTaskStatus(taskId, DownloadStatus.waiting);
        ToastUtil.show('下载队列已满，任务已加入等待队列');
        return;
      }

      // 恢复下载
      _updateTaskStatus(taskId, DownloadStatus.downloading);
      _activeDownloads[taskId] = task;
      _currentConcurrentDownloads.value++;

      if (task.isM3U8) {
        await _m3u8Downloader.resumeDownload(task);
      } else {
        await _mp4Downloader.resumeDownload(task);
      }

      logger.i('恢复下载: $taskId');
    } catch (e) {
      logger.e('恢复下载失败: $e');
      _onDownloadError(taskId, e.toString());
    }
  }

  /// 删除下载任务
  Future<void> deleteDownload(String taskId) async {
    try {
      final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
      if (taskIndex == -1) {
        ToastUtil.show('下载任务不存在');
        return;
      }

      final task = _downloadTasks[taskIndex];

      // 如果正在下载，先暂停并取消
      if (task.status == DownloadStatus.downloading) {
        await pauseDownload(taskId);
        // 确保取消下载操作
        if (task.isM3U8) {
          await _m3u8Downloader.cancelDownload(taskId);
        } else {
          await _mp4Downloader.cancelDownload(taskId);
        }
      }

      // 删除文件
      logger.i('开始删除文件: ${task.filePath}');
      if (task.isM3U8) {
        await _m3u8Downloader.deleteDownload(taskId);
      } else {
        await _mp4Downloader.deleteDownload(taskId);
      }
      logger.i('文件删除完成: ${task.filePath}');

      // 从列表中移除
      _downloadTasks.removeAt(taskIndex);
      _activeDownloads.remove(taskId);
      _saveDownloadTasks();

      // 开始下一个等待中的任务
      _startNextWaitingTask();

      logger.i('删除下载任务: $taskId');
      ToastUtil.show('删除成功');
    } catch (e) {
      logger.e('删除下载任务失败: $e');
      ToastUtil.show('删除失败');
    }
  }

  /// 删除所有下载任务
  Future<void> deleteAllDownloads() async {
    try {
      // 暂停所有下载
      for (final task in _activeDownloads.values.toList()) {
        await pauseDownload(task.id);
      }

      // 删除所有文件
      await _mp4Downloader.deleteAllDownloads();
      await _m3u8Downloader.deleteAllDownloads();

      // 手动删除所有下载文件
      await _deleteAllDownloadFiles();

      // 清空列表
      _downloadTasks.clear();
      _activeDownloads.clear();
      _currentConcurrentDownloads.value = 0;
      _saveDownloadTasks();

      logger.i('删除所有下载任务完成');
      ToastUtil.show('已删除所有下载任务');
    } catch (e) {
      logger.e('删除所有下载任务失败: $e');
      ToastUtil.show('删除失败');
    }
  }

  /// 删除所有下载文件
  Future<void> _deleteAllDownloadFiles() async {
    try {
      // 删除MP4下载目录
      if (await _downloadDirectory.exists()) {
        await _downloadDirectory.delete(recursive: true);
        logger.i('MP4下载目录已删除: ${_downloadDirectory.path}');
      }

      // 删除M3U8下载目录
      if (await _m3u8DownloadDirectory.exists()) {
        await _m3u8DownloadDirectory.delete(recursive: true);
        logger.i('M3U8下载目录已删除: ${_m3u8DownloadDirectory.path}');
      }

      // 重新创建空目录
      await _downloadDirectory.create(recursive: true);
      await _m3u8DownloadDirectory.create(recursive: true);

      logger.i('所有下载文件删除完成');
    } catch (e) {
      logger.e('删除下载文件失败: $e');
    }
  }

  /// 获取下载任务
  DownloadTask? getDownloadTask(String taskId) {
    return _downloadTasks.firstWhereOrNull((task) => task.id == taskId);
  }

  /// 返回已完成任务的实际本地播放文件，同时防止状态与磁盘文件不一致。
  Future<String?> resolvePlayableFilePath(DownloadTask task) async {
    if (task.status != DownloadStatus.completed) return null;
    final exists = await _checkFileExists(task);
    final resolvedPath = getDownloadTask(task.id)?.filePath ?? task.filePath;
    if (!exists || !await File(resolvedPath).exists()) {
      final taskIndex = _downloadTasks.indexWhere((item) => item.id == task.id);
      if (taskIndex != -1) {
        _downloadTasks[taskIndex] = _downloadTasks[taskIndex].copyWith(
          status: DownloadStatus.failed,
          errorMessage: '下载文件不存在',
        );
        _downloadTasks.refresh();
        _saveDownloadTasks();
        update();
      }
      return null;
    }

    return resolvedPath;
  }

  /// 检查文件是否存在（支持多种路径检查）
  Future<bool> _checkFileExists(DownloadTask task) async {
    try {
      logger.i('=== 开始检查文件存在性 ===');
      logger.i('任务ID: ${task.id}');
      logger.i('文件路径: ${task.filePath}');
      logger.i('是否为M3U8: ${task.isM3U8}');

      // 首先检查原始路径
      final originalFile = File(task.filePath);
      final originalExists = await originalFile.exists();
      logger.i('原始文件存在性: $originalExists');

      if (originalExists) {
        logger.i('原始文件存在，返回true');
        return true;
      }

      // 如果是M3U8格式，检查目录是否存在
      if (task.isM3U8) {
        final directory = Directory(task.filePath).parent;
        logger.i('M3U8目录路径: ${directory.path}');

        final dirExists = await directory.exists();
        logger.i('M3U8目录存在性: $dirExists');

        if (dirExists) {
          // 检查目录中是否有有效的M3U8文件
          final files = await directory.list().toList();
          logger.i('目录中的文件数量: ${files.length}');

          for (final file in files) {
            logger.i('目录中的文件: ${file.path}');
          }

          final hasM3U8File = files.any(
            (file) => file.path.endsWith('.m3u8') || file.path.endsWith('.ts'),
          );
          logger.i('是否包含M3U8/TS文件: $hasM3U8File');

          if (hasM3U8File) {
            logger.i('M3U8目录存在且包含有效文件: ${directory.path}');
            return true;
          }
        }
      }

      // 尝试在下载目录中查找同名文件
      final fileName = task.fileName;
      logger.i('文件名: $fileName');

      if (fileName.isNotEmpty) {
        final alternativePath = '${_downloadDirectory.path}/$fileName';
        logger.i('备用路径: $alternativePath');

        final alternativeFile = File(alternativePath);
        final alternativeExists = await alternativeFile.exists();
        logger.i('备用文件存在性: $alternativeExists');

        if (alternativeExists) {
          logger.i('在备用路径找到文件: $alternativePath');
          // 更新任务的文件路径
          final taskIndex = _downloadTasks.indexWhere((t) => t.id == task.id);
          if (taskIndex != -1) {
            _downloadTasks[taskIndex] = task.copyWith(
              filePath: alternativePath,
            );
          }
          return true;
        }
      }

      logger.w('所有检查都失败，文件不存在: ${task.filePath}');
      return false;
    } catch (e) {
      logger.e('检查文件存在性时出错: $e');
      return false;
    }
  }

  /// 检查存储权限
  Future<bool> _checkStoragePermission() async {
    if (Platform.isAndroid) {
      try {
        // 检查Android版本
        final androidInfo = await DeviceInfoPlugin().androidInfo;
        final sdkInt = androidInfo.version.sdkInt;

        logger.i('Android SDK版本: $sdkInt');

        if (sdkInt >= 33) {
          // Android 13+ 使用新的媒体权限
          return await _checkAndroid13PlusPermissions();
        } else if (sdkInt >= 30) {
          // Android 11-12 使用作用域存储
          return await _checkAndroid11PlusPermissions();
        } else {
          // Android 10 及以下使用传统存储权限
          return await _checkLegacyStoragePermissions();
        }
      } catch (e) {
        logger.e('检查存储权限时出错: $e');
        // 降级到传统权限检查
        return await _checkLegacyStoragePermissions();
      }
    }
    return true; // iOS和桌面端不需要特殊权限
  }

  /// 检查Android 13+ 权限
  Future<bool> _checkAndroid13PlusPermissions() async {
    try {
      // 检查媒体权限
      final videoPermission = await Permission.videos.status;
      final imagesPermission = await Permission.photos.status;
      final audioPermission = await Permission.audio.status;

      logger.i(
        '媒体权限状态 - 视频: $videoPermission, 图片: $imagesPermission, 音频: $audioPermission',
      );

      // 请求未授予的权限
      if (videoPermission.isDenied) {
        final result = await Permission.videos.request();
        if (!result.isGranted) {
          logger.w('视频权限被拒绝');
          return false;
        }
      }

      if (imagesPermission.isDenied) {
        final result = await Permission.photos.request();
        if (!result.isGranted) {
          logger.w('图片权限被拒绝');
          return false;
        }
      }

      if (audioPermission.isDenied) {
        final result = await Permission.audio.request();
        if (!result.isGranted) {
          logger.w('音频权限被拒绝');
          return false;
        }
      }

      return true;
    } catch (e) {
      logger.e('检查Android 13+权限时出错: $e');
      return false;
    }
  }

  /// 检查Android 11+ 权限
  Future<bool> _checkAndroid11PlusPermissions() async {
    try {
      // 检查管理所有文件权限
      final manageStoragePermission =
          await Permission.manageExternalStorage.status;

      if (manageStoragePermission.isGranted) {
        logger.i('已获得管理所有文件权限');
        return true;
      }

      // 请求管理所有文件权限
      if (manageStoragePermission.isDenied) {
        final result = await Permission.manageExternalStorage.request();
        if (result.isGranted) {
          logger.i('成功获得管理所有文件权限');
          return true;
        }
      }

      // 如果管理权限被拒绝，尝试使用应用专用存储
      logger.w('管理所有文件权限被拒绝，使用应用专用存储');
      return await _checkLegacyStoragePermissions();
    } catch (e) {
      logger.e('检查Android 11+权限时出错: $e');
      return await _checkLegacyStoragePermissions();
    }
  }

  /// 检查传统存储权限
  Future<bool> _checkLegacyStoragePermissions() async {
    try {
      final status = await Permission.storage.status;
      logger.i('传统存储权限状态: $status');

      if (status.isDenied) {
        final result = await Permission.storage.request();
        logger.i('请求存储权限结果: $result');
        return result.isGranted;
      }
      return status.isGranted;
    } catch (e) {
      logger.e('检查传统存储权限时出错: $e');
      return false;
    }
  }

  /// 显示权限被拒绝对话框
  void _showPermissionDeniedDialog() {
    Get.dialog(
      AlertDialog(
        title: const Text('存储权限不足'),
        content: const Text(
          '下载功能需要存储权限才能正常工作。\n\n'
          '请在设置中手动授予存储权限，或使用应用专用存储空间。',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Get.back();
            },
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              openAppSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  /// 生成任务ID
  String _generateTaskId(MovieDetailEntity movieEntity, int episodeIndex) {
    return '${movieEntity.sourceName}_${movieEntity.vodId}_$episodeIndex';
  }

  /// 生成文件名
  String _generateFileName(
    MovieDetailEntity movieEntity,
    int episodeIndex,
    bool isM3U8,
  ) {
    final episodes = movieEntity.getEpisodeList();
    final episode = episodes[episodeIndex];
    final extension = isM3U8 ? 'm3u8' : 'mp4';
    final safeName = _sanitizeFileName(
      '${movieEntity.vodName}_${episode.name}',
    );
    return '$safeName.$extension';
  }

  /// 清理文件名
  String _sanitizeFileName(String fileName) {
    return fileName.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_');
  }

  /// 更新任务进度
  void _updateTaskProgress(
    String taskId,
    double progress,
    int downloadedSize,
    int totalSize,
  ) {
    final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
    if (taskIndex != -1) {
      final task = _downloadTasks[taskIndex];
      _downloadTasks[taskIndex] = task.copyWith(
        progress: progress,
        downloadedSize: downloadedSize,
        fileSize: totalSize > 0 ? totalSize : task.fileSize,
      );
    }
  }

  /// 更新任务状态
  void _updateTaskStatus(String taskId, DownloadStatus status) {
    final taskIndex = _downloadTasks.indexWhere((task) => task.id == taskId);
    if (taskIndex != -1) {
      final task = _downloadTasks[taskIndex];
      _downloadTasks[taskIndex] = task.copyWith(
        status: status,
        completeTime: status == DownloadStatus.completed
            ? DateTime.now()
            : null,
      );
      // 触发响应式更新
      _downloadTasks.refresh();
      // 通知GetBuilder更新
      update();
      _saveDownloadTasks();
    }
  }

  void _releaseDownloadSlot(String taskId) {
    if (_activeDownloads.remove(taskId) != null) {
      _currentConcurrentDownloads.value--;
    }
  }

  /// 缺失过多时释放并发位置，让其他剧集继续下载。
  void _onIncompleteDownload(String taskId, String message) {
    final index = _downloadTasks.indexWhere((task) => task.id == taskId);
    if (index == -1 || !_activeDownloads.containsKey(taskId)) return;
    _downloadTasks[index] = _downloadTasks[index].copyWith(
      status: DownloadStatus.failed,
      errorMessage: message,
    );
    _releaseDownloadSlot(taskId);
    _saveDownloadTasks();
    update();
    _startNextWaitingTask();
  }

  /// 完成可以包含少量缺片，持久化警告供重启后继续展示和补下载。
  void _onDownloadComplete(String taskId, {int missingSegments = 0}) {
    final index = _downloadTasks.indexWhere((task) => task.id == taskId);
    if (index == -1 || !_activeDownloads.containsKey(taskId)) return;
    _downloadTasks[index] = _downloadTasks[index].copyWith(
      status: DownloadStatus.completed,
      completeTime: DateTime.now(),
      progress: 1,
      missingSegmentCount: missingSegments,
      retryCount: 0,
      clearErrorMessage: true,
    );
    _releaseDownloadSlot(taskId);
    _saveDownloadTasks();
    update();
    _startNextWaitingTask();
    ToastUtil.show(
      missingSegments == 0 ? '下载完成' : '下载完成，缺失 $missingSegments 个片段',
    );
  }

  /// 复用原任务和切片文件，仅重试缺失内容。
  Future<void> repairDownload(String taskId) async {
    final index = _downloadTasks.indexWhere((task) => task.id == taskId);
    if (index == -1) return;
    final task = _downloadTasks[index];
    if (task.status != DownloadStatus.completed || !task.hasMissingSegments) {
      return;
    }
    _downloadTasks[index] = task.copyWith(
      status: DownloadStatus.notStarted,
      retryCount: 0,
    );
    _saveDownloadTasks();
    await startDownload(taskId);
  }

  /// 下载错误回调
  void _onDownloadError(String taskId, String error) async {
    final taskIndex = _downloadTasks.indexWhere((t) => t.id == taskId);
    if (taskIndex == -1) {
      logger.e('任务不存在: $taskId');
      return;
    }

    final task = _downloadTasks[taskIndex];
    // 🔥 检查是否可以切换备用源
    const maxRetryPerSource = 2; // 每个源最多重试2次

    if (task.retryCount < maxRetryPerSource) {
      // 当前源重试
      logger.w('下载失败,重试 ${task.retryCount + 1}/$maxRetryPerSource: $taskId');

      _downloadTasks[taskIndex] = task.copyWith(
        retryCount: task.retryCount + 1,
        errorMessage: error,
      );
      _saveDownloadTasks();

      // 等待1秒后重试
      await Future.delayed(const Duration(seconds: 1));
      await startDownload(taskId);
      return;
    }

    // 🔥 当前源重试次数已达上限,尝试切换备用源
    if (task.allSources != null &&
        task.currentSourceIndex < task.allSources!.length - 1) {
      final nextIndex = task.currentSourceIndex + 1;
      final nextSource = task.allSources![nextIndex];

      logger.i(
        '🔄 切换到备用源 ${nextIndex + 1}/${task.allSources!.length}: ${nextSource.sourceName}',
      );
      ToastUtil.show('切换到备用源: ${nextSource.sourceName}');

      // 更新任务使用新源
      _downloadTasks[taskIndex] = task.copyWith(
        videoUrl: nextSource.episodeUrl,
        currentSourceIndex: nextIndex,
        retryCount: 0, // 重置重试计数
        status: DownloadStatus.notStarted,
        errorMessage: '自动切换到备用源: ${nextSource.sourceName}',
      );
      _saveDownloadTasks();

      // 开始使用新源下载
      await Future.delayed(const Duration(milliseconds: 500));
      await startDownload(taskId);
      return;
    }

    // 🔥 所有备用源都失败了
    logger.e('❌ 所有播放源下载均失败: $taskId');
    ToastUtil.show('所有播放源下载均失败');

    _updateTaskStatus(taskId, DownloadStatus.failed);
    _activeDownloads.remove(taskId);
    _currentConcurrentDownloads.value--;
    _saveDownloadTasks();

    // 开始下一个等待中的任务
    _startNextWaitingTask();
  }

  /// 开始下一个等待中的任务
  void _startNextWaitingTask() {
    if (_currentConcurrentDownloads.value >= _maxConcurrentDownloads) {
      return;
    }

    final waitingTask = _downloadTasks.firstWhereOrNull(
      (task) => task.status == DownloadStatus.waiting,
    );

    if (waitingTask != null) {
      startDownload(waitingTask.id);
    }
  }

  @override
  void onClose() {
    // 暂停所有下载
    for (final task in _activeDownloads.values.toList()) {
      pauseDownload(task.id);
    }
    super.onClose();
  }
}
