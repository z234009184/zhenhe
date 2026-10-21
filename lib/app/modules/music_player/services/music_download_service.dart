import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../../design/colors/app_colors.dart';
import '../../../utils/toast_util.dart';
import '../models/downloaded_track_record.dart';
import '../models/track_model.dart';
import 'music_api_service.dart';

class MusicDownloadService extends GetxService {
  MusicDownloadService({
    GetStorage? storage,
    Dio? dio,
    Future<Directory> Function()? documentsDirectoryResolver,
  }) : _injectedStorage = storage,
       _injectedDio = dio,
       _documentsDirectoryResolver = documentsDirectoryResolver;

  static MusicDownloadService get to => Get.find();
  static const String storageBoxName = 'MusicDownloadBox';
  static const String downloadedRecordsCacheKey = 'downloaded_track_records';

  // 下载中任务：Key=uid, Value=进度百分比(0.0-1.0)
  final RxMap<String, double> downloadingTasks = <String, double>{}.obs;
  // 已下载记录：Key=uid, Value=已下载记录
  final RxMap<String, DownloadedTrackRecord> downloadedRecords =
      <String, DownloadedTrackRecord>{}.obs;
  // 已下载文件：Key=uid, Value=本地绝对路径
  final RxMap<String, String> downloadedTracks = <String, String>{}.obs;
  // 已下载文件元数据：Key=uid, Value=Track 对象
  final RxMap<String, Track> downloadedTracksMeta = <String, Track>{}.obs;
  final RxnString selectedDownloadDirectory = RxnString();

  late final GetStorage _storage;
  late final Dio _dio;
  final GetStorage? _injectedStorage;
  final Dio? _injectedDio;
  final Future<Directory> Function()? _documentsDirectoryResolver;
  late Future<void> _cacheRestoreFuture;

  final Map<String, CancelToken> _cancelTokens = {};

  String? _lastPickedDirectory;

  @override
  void onInit() {
    super.onInit();
    _storage = _injectedStorage ?? GetStorage(storageBoxName);
    _dio = _injectedDio ?? Dio();
    _cacheRestoreFuture = _loadCache().catchError((
      Object error,
      StackTrace stackTrace,
    ) {
      debugPrint('恢复音乐下载缓存失败: ${error.runtimeType}');
    });
  }

  @visibleForTesting
  Future<void> get cacheRestoreFuture => _cacheRestoreFuture;

  Future<void> _loadCache() async {
    _lastPickedDirectory = _storage.read('last_picked_directory');
    selectedDownloadDirectory.value = _lastPickedDirectory;
    final restoredRecords = <String, DownloadedTrackRecord>{};

    var shouldRewriteCache = false;
    var canRewriteCache = true;
    final recordsCache = _storage.read<dynamic>(downloadedRecordsCacheKey);

    if (recordsCache != null) {
      try {
        final parsed = _decodeMap(recordsCache);
        for (final entry in parsed.entries) {
          final record = DownloadedTrackRecord.fromJson(
            Map<String, dynamic>.from(entry.value as Map),
          );
          if (await File(record.filePath).exists()) {
            restoredRecords[entry.key] = record;
          } else {
            shouldRewriteCache = true;
          }
        }
      } catch (e) {
        debugPrint('Load Download Records Error: $e');
        shouldRewriteCache = true;
        canRewriteCache = false;
      }
    }

    if (shouldRewriteCache) {
      try {
        final recoveredRecords = await _recoverRecordsWithStalePaths(
          recordsCache,
        );
        restoredRecords.addAll(recoveredRecords);
      } catch (error) {
        canRewriteCache = false;
        debugPrint('恢复旧音乐路径失败: ${error.runtimeType}');
      }
    }

    if (restoredRecords.isEmpty) {
      final migrated = await _migrateLegacyCache();
      restoredRecords.addAll(migrated);
      shouldRewriteCache = migrated.isNotEmpty || shouldRewriteCache;
    }

    try {
      final recoveredOrphanedRecords = await _recoverOrphanedDefaultDownloads(
        restoredRecords.values,
      );
      if (recoveredOrphanedRecords.isNotEmpty) {
        restoredRecords.addAll(recoveredOrphanedRecords);
        shouldRewriteCache = true;
      }
    } catch (error) {
      // 默认目录不可访问时仍发布已验证的自选目录记录。
      debugPrint('扫描默认音乐目录失败: ${error.runtimeType}');
    }

    // 磁盘扫描完成后一次发布，避免每恢复一首歌曲就刷新资料库和下载页。
    downloadedRecords.assignAll(restoredRecords);
    _syncDerivedCachesFromRecords();

    if (shouldRewriteCache && canRewriteCache) {
      await _saveCache();
    }
  }

  Future<void> _saveCache() async {
    final recordData = downloadedRecords.map(
      (key, value) => MapEntry(key, value.toJson()),
    );
    await _storage.write(downloadedRecordsCacheKey, jsonEncode(recordData));
    await _storage.write(
      'downloaded_tracks',
      Map<String, String>.from(downloadedTracks),
    );
    if (_lastPickedDirectory != null) {
      await _storage.write('last_picked_directory', _lastPickedDirectory);
    }
    final metaData = downloadedTracksMeta.map(
      (key, value) => MapEntry(key, value.toJson()),
    );
    await _storage.write('downloaded_tracks_meta', jsonEncode(metaData));
  }

  Map<String, dynamic> _decodeMap(dynamic cache) {
    final decoded = cache is String ? jsonDecode(cache) : cache;
    return Map<String, dynamic>.from(decoded as Map);
  }

  Future<Map<String, DownloadedTrackRecord>> _recoverRecordsWithStalePaths(
    dynamic recordsCache,
  ) async {
    if (recordsCache == null) return {};

    final recovered = <String, DownloadedTrackRecord>{};
    final parsed = _decodeMap(recordsCache);
    final currentDocumentsDirectory =
        await (_documentsDirectoryResolver?.call() ??
            getApplicationDocumentsDirectory());

    for (final entry in parsed.entries) {
      final record = DownloadedTrackRecord.fromJson(
        Map<String, dynamic>.from(entry.value as Map),
      );
      if (await File(record.filePath).exists()) continue;

      final candidates = <String>{
        if (_lastPickedDirectory != null)
          '$_lastPickedDirectory${Platform.pathSeparator}${record.fileName}',
        '${currentDocumentsDirectory.path}${Platform.pathSeparator}Music'
            '${Platform.pathSeparator}${record.fileName}',
      };
      for (final candidate in candidates) {
        if (await File(candidate).exists()) {
          recovered[entry.key] = record.copyWith(filePath: candidate);
          break;
        }
      }
    }
    return recovered;
  }

  Future<Map<String, DownloadedTrackRecord>> _recoverOrphanedDefaultDownloads(
    Iterable<DownloadedTrackRecord> records,
  ) async {
    final currentDocumentsDirectory =
        await (_documentsDirectoryResolver?.call() ??
            getApplicationDocumentsDirectory());
    final musicDirectory = Directory(
      '${currentDocumentsDirectory.path}${Platform.pathSeparator}Music',
    );
    if (!await musicDirectory.exists()) return {};

    final knownPaths = records.map((record) => record.filePath).toSet();
    final recovered = <String, DownloadedTrackRecord>{};

    await for (final entity in musicDirectory.list()) {
      if (entity is! File ||
          !entity.path.toLowerCase().endsWith('.mp3') ||
          knownPaths.contains(entity.path)) {
        continue;
      }

      final fileName = entity.path.split(Platform.pathSeparator).last;
      final uid = 'local-download-${base64Url.encode(utf8.encode(fileName))}';
      final stat = await entity.stat();
      if (stat.type != FileSystemEntityType.file) continue;
      recovered[uid] = DownloadedTrackRecord(
        uid: uid,
        filePath: entity.path,
        downloadedAt: stat.modified.millisecondsSinceEpoch,
      );
    }
    return recovered;
  }

  Future<Map<String, DownloadedTrackRecord>> _migrateLegacyCache() async {
    final migrated = <String, DownloadedTrackRecord>{};
    final legacyMeta = <String, Track>{};

    final String? metaCache = _storage.read('downloaded_tracks_meta');
    if (metaCache != null) {
      try {
        final Map<String, dynamic> parsed = jsonDecode(metaCache);
        parsed.forEach((key, value) {
          legacyMeta[key] = Track.fromJson(value as Map<String, dynamic>);
        });
      } catch (e) {
        debugPrint('Load Meta Cache Error: $e');
      }
    }

    final Map<String, dynamic>? cache = _storage.read('downloaded_tracks');
    if (cache == null) return migrated;

    for (final entry in cache.entries) {
      final filePath = entry.value.toString();
      final stat = await File(filePath).stat();
      if (stat.type == FileSystemEntityType.file) {
        migrated[entry.key] = DownloadedTrackRecord(
          uid: entry.key,
          filePath: filePath,
          track: legacyMeta[entry.key],
          downloadedAt: stat.modified.millisecondsSinceEpoch,
        );
      }
    }

    return migrated;
  }

  void _syncDerivedCachesFromRecords() {
    downloadedTracks.assignAll({
      for (final entry in downloadedRecords.entries)
        entry.key: entry.value.filePath,
    });
    downloadedTracksMeta.assignAll({
      for (final entry in downloadedRecords.entries)
        if (entry.value.track != null) entry.key: entry.value.track!,
    });
  }

  List<DownloadedTrackRecord> get downloadedItems {
    final items = downloadedRecords.values.toList();
    items.sort((a, b) => b.downloadedAt.compareTo(a.downloadedAt));
    return items;
  }

  String? get currentDownloadDirectory => _lastPickedDirectory;

  String get currentDownloadDirectoryLabel =>
      selectedDownloadDirectory.value ?? '首次下载时会使用应用内 Music 目录';

  bool get canRevealDirectory => !GetPlatform.isMobile;

  /// 开始下载任务
  Future<void> startDownload(Track track, {bool forceChooseDir = false}) async {
    await _cacheRestoreFuture;
    if (downloadingTasks.containsKey(track.uid)) {
      ToastUtil.show('当前歌曲已在下载中');
      return;
    }

    try {
      // 1. 获取音源地址
      if (track.audioUrl == null) {
        downloadingTasks[track.uid] = 0.0;
        await Get.find<MusicApiService>().loadTrackDetails(track);
      }

      if (track.audioUrl == null) {
        downloadingTasks.remove(track.uid);
        ToastUtil.show('未找到可用音源，无法下载');
        return;
      }

      // 2. 选择目录
      final targetDir = await _resolveDownloadDirectory(
        forceChooseDir: forceChooseDir,
      );
      if (targetDir == null) {
        downloadingTasks.remove(track.uid);
        return;
      }

      downloadingTasks[track.uid] = 0.0;

      // 3. 构建本地存储路径
      final extension = _audioFileExtension(track.audioUrl!);
      final fileName =
          '${_sanitizeFilename(track.title)} - ${_sanitizeFilename(track.artist)}.$extension';

      // 确保目录存在
      try {
        final dir = Directory(targetDir);
        await dir.create(recursive: true);
      } catch (e) {
        debugPrint('Create Directory Error: $e');
        ToastUtil.show('无法创建下载目录，请尝试重新选择');
        downloadingTasks.remove(track.uid);
        return;
      }

      final savePath = '$targetDir${Platform.pathSeparator}$fileName';

      // 4. 重名校验
      if (await File(savePath).exists()) {
        downloadingTasks.remove(track.uid);
        final bool? overwrite = await _showOverwriteConfirm(fileName);
        if (overwrite != true) return;
        downloadingTasks[track.uid] = 0.0;
      }

      // 5. 执行下载
      final cancelToken = CancelToken();
      _cancelTokens[track.uid] = cancelToken;

      await _dio.download(
        track.audioUrl!,
        savePath,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total != -1) {
            downloadingTasks[track.uid] = received / total;
          }
        },
      );

      // 下载成功
      downloadingTasks.remove(track.uid);
      _cancelTokens.remove(track.uid);
      downloadedRecords[track.uid] = DownloadedTrackRecord(
        uid: track.uid,
        filePath: savePath,
        track: track,
        downloadedAt: DateTime.now().millisecondsSinceEpoch,
      );
      _syncDerivedCachesFromRecords();
      await _saveCache();
      ToastUtil.show('下载成功: $fileName');
    } catch (e) {
      downloadingTasks.remove(track.uid);
      _cancelTokens.remove(track.uid);
      if (e is DioException && CancelToken.isCancel(e)) {
        ToastUtil.show('下载已取消');
      } else {
        debugPrint('Download Error: $e');
        ToastUtil.show('下载失败: 网络异常');
      }
    }
  }

  void cancelDownload(String trackUid) {
    if (_cancelTokens.containsKey(trackUid)) {
      _cancelTokens[trackUid]?.cancel();
      _cancelTokens.remove(trackUid);
      downloadingTasks.remove(trackUid);
    }
  }

  Future<void> removeLocalFile(String trackUid) async {
    await _cacheRestoreFuture;
    final record = downloadedRecords[trackUid];
    if (record != null) {
      final file = File(record.filePath);
      if (await file.exists()) {
        await file.delete();
      }
      downloadedRecords.remove(trackUid);
      _syncDerivedCachesFromRecords();
      await _saveCache();
      ToastUtil.show('已删除本地文件');
    }
  }

  Track? buildPlayableTrack(String trackUid) {
    final record = downloadedRecords[trackUid];
    if (record == null) return null;
    if (!File(record.filePath).existsSync()) {
      unawaited(_removeMissingRecord(trackUid));
      return null;
    }
    return record.toPlayableTrack();
  }

  Future<void> exportDownloadedFile(String trackUid) async {
    final record = downloadedRecords[trackUid];
    if (record == null) return;

    final file = File(record.filePath);
    if (!await file.exists()) {
      await _removeMissingRecord(trackUid);
      return;
    }

    try {
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(record.filePath)],
          subject: '导出音乐: ${record.fileName}',
          title: record.displayTitle,
        ),
      );
    } catch (e) {
      ToastUtil.show('无法导出文件: $e');
    }
  }

  Future<void> chooseDownloadDirectory() async {
    final targetDir = await FilePicker.getDirectoryPath(
      dialogTitle: '选择保存音乐的文件夹',
    );
    if (targetDir == null) return;

    _lastPickedDirectory = targetDir;
    selectedDownloadDirectory.value = targetDir;
    await _saveCache();
    ToastUtil.show('下载目录已更新');
  }

  Future<void> openDownloadDirectory() async {
    final targetDir =
        _lastPickedDirectory ?? await _buildDefaultMobileDirectoryPath();
    if (targetDir == null) {
      ToastUtil.show('暂无可用下载目录');
      return;
    }

    try {
      if (Platform.isMacOS) {
        Process.run('open', [targetDir]);
      } else if (Platform.isWindows) {
        Process.run('explorer.exe', [targetDir]);
      } else {
        ToastUtil.show('移动端请使用"导出到文件 App"查看原文件');
      }
    } catch (e) {
      ToastUtil.show('无法打开目录: $e');
    }
  }

  Future<String?> _resolveDownloadDirectory({
    bool forceChooseDir = false,
  }) async {
    if (_lastPickedDirectory != null && !forceChooseDir) {
      return _lastPickedDirectory;
    }

    String? targetDir;
    if (GetPlatform.isMobile) {
      if (_lastPickedDirectory == null && !forceChooseDir) {
        targetDir = await _buildDefaultMobileDirectoryPath();
      } else {
        targetDir = await FilePicker.getDirectoryPath(
          dialogTitle: '选择保存音乐的文件夹',
        );
      }
    } else {
      targetDir = await FilePicker.getDirectoryPath(dialogTitle: '选择保存音乐的文件夹');
    }

    if (targetDir == null) return null;

    _lastPickedDirectory = targetDir;
    selectedDownloadDirectory.value = targetDir;
    await _saveCache();
    return targetDir;
  }

  Future<String?> _buildDefaultMobileDirectoryPath() async {
    if (!GetPlatform.isMobile) return _lastPickedDirectory;
    final appDir =
        await (_documentsDirectoryResolver?.call() ??
            getApplicationDocumentsDirectory());
    return '${appDir.path}/Music';
  }

  Future<void> _removeMissingRecord(String trackUid) async {
    downloadedRecords.remove(trackUid);
    _syncDerivedCachesFromRecords();
    await _saveCache();
    ToastUtil.show('文件已被移动或删除');
  }

  Future<void> openInFolder(String trackUid) async {
    final record = downloadedRecords[trackUid];
    if (record == null) return;

    final file = File(record.filePath);
    if (!await file.exists()) {
      await _removeMissingRecord(trackUid);
      return;
    }

    try {
      if (Platform.isMacOS) {
        Process.run('open', ['-R', record.filePath]);
      } else if (Platform.isWindows) {
        Process.run('explorer.exe', ['/select,', record.filePath]);
      } else {
        await exportDownloadedFile(trackUid);
      }
    } catch (e) {
      ToastUtil.show('无法打开文件: $e');
    }
  }

  Future<bool?> _showOverwriteConfirm(String fileName) async {
    return Get.dialog<bool>(
      AlertDialog(
        backgroundColor: AppColors.cardBackground,
        title: Text('文件已存在', style: TextStyle(color: AppColors.textPrimary)),
        content: Text(
          '已存在文件 \n$fileName\n是否覆盖？',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: Text('取消', style: TextStyle(color: AppColors.textSecondary)),
          ),
          TextButton(
            onPressed: () => Get.back(result: true),
            child: Text('覆盖', style: TextStyle(color: AppColors.primary)),
          ),
        ],
      ),
    );
  }

  String _sanitizeFilename(String name) {
    return name.replaceAll(RegExp(r'[<>:"/\\|?*]'), '_').trim();
  }

  String _audioFileExtension(String audioUrl) {
    final path = Uri.tryParse(audioUrl)?.path.toLowerCase() ?? '';
    for (final extension in const ['mp3', 'm4a', 'aac', 'ogg', 'flac', 'wav']) {
      if (path.endsWith('.$extension')) return extension;
    }
    return 'mp3';
  }
}
