import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:encrypt/encrypt.dart';
import 'package:flutter_hls_parser/flutter_hls_parser.dart';
import 'package:get/get.dart';

import '../../../app_session.dart';
import 'download_manager.dart';
import 'hls_download_result.dart';

/// M3U8下载器
///
/// 负责下载M3U8格式的视频文件，采用切片下载方式
/// 下载所有TS切片并生成本地M3U8文件用于播放
class M3U8Downloader extends GetxController {
  final Dio _dio;
  final Future<Directory> Function(String)? _directoryResolver;
  final Future<String> Function(String, String?)? _urlResolver;
  final Duration retryDelay;
  final Map<String, Future<void>> _running = {};
  final Map<String, CancelToken> _cancelTokens = {};
  final Map<String, String> _m3u8Cache = {};
  final Map<String, String?> _jsonParseMap = {};
  final Map<String, String?> _vipM3U8Map = {};

  // 回调函数
  Function(String taskId, double progress)? onProgress;
  void Function(String taskId, int missingSegments)? onComplete;
  void Function(String taskId, String error)? onIncomplete;
  Function(String taskId, String error)? onError;

  M3U8Downloader({
    Dio? dio,
    Future<Directory> Function(String)? directoryResolver,
    Future<String> Function(String, String?)? urlResolver,
    this.retryDelay = const Duration(seconds: 2),
  }) : _dio = dio ?? Dio(),
       _directoryResolver = directoryResolver,
       _urlResolver = urlResolver {
    if (dio == null) _setupDio();
  }

  void _checkCancelled(CancelToken token) {
    if (token.isCancelled) throw token.cancelError!;
  }

  /// 设置Dio配置
  void _setupDio() {
    _dio.options = BaseOptions(
      connectTimeout: const Duration(seconds: 30),
      receiveTimeout: const Duration(seconds: 30),
      sendTimeout: const Duration(seconds: 30),
      headers: {
        'User-Agent':
            'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
      },
    );

    _dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) => true;
        return client;
      },
    );
  }

  /// 同一任务只允许一个写入者；暂停会等待旧任务退出后再恢复。
  Future<void> startDownload(DownloadTask task) {
    final existing = _running[task.id];
    if (existing != null) return existing;
    final token = CancelToken();
    _cancelTokens[task.id] = token;
    final future = _runDownload(task, token);
    _running[task.id] = future;
    return future;
  }

  Future<void> _runDownload(DownloadTask task, CancelToken token) async {
    try {
      _jsonParseMap[task.id] = task.movieEntity.vodReurl;
      final playlist = await _parseM3U8(task.videoUrl, task.id, token);
      _checkCancelled(token);
      if (playlist == null) throw StateError('无法解析M3U8文件');
      if (playlist.segments.isEmpty) {
        (onIncomplete ?? onError)?.call(task.id, '播放列表没有可下载的切片');
        return;
      }
      // 当前本地播放列表仅支持完整 TS 切片，不能把初始化段或字节范围丢失当成少量缺片。
      if (playlist.protectionSchemes != null ||
          playlist.segments.any(
            (s) =>
                s.initializationSegment != null ||
                s.byterangeLength != null ||
                s.drmInitData != null,
          )) {
        throw StateError('当前源暂不支持离线切片下载');
      }
      final result = await _downloadTSFiles(task, playlist, token);
      _checkCancelled(token);
      if (!result.canComplete) {
        final message =
            '视频切片缺失过多（缺失 ${result.missingCount}/${playlist.segments.length}），已保留下载内容，可重试补齐';
        (onIncomplete ?? onError)?.call(task.id, message);
        return;
      }
      await _generateLocalM3U8(task, result, token);
      _checkCancelled(token);
      onProgress?.call(task.id, 1);
      onComplete?.call(task.id, result.missingCount);
      logger.i('M3U8下载完成: ${task.id}，缺失${result.missingCount}个切片');
    } catch (e) {
      if (!token.isCancelled) {
        logger.e('M3U8下载失败: ${task.id}, 类型: ${e.runtimeType}');
        onError?.call(
          task.id,
          e is StateError ? e.message.toString() : '视频下载失败，请重试',
        );
      }
    } finally {
      if (identical(_cancelTokens[task.id], token)) {
        _cancelTokens.remove(task.id);
        _running.remove(task.id);
      }
    }
  }

  Future<void> pauseDownload(String taskId) async {
    _cancelTokens[taskId]?.cancel('暂停下载');
    await _running[taskId];
  }

  Future<void> cancelDownload(String taskId) => pauseDownload(taskId);

  Future<void> resumeDownload(DownloadTask task) => startDownload(task);

  /// 删除下载文件
  Future<void> deleteDownload(String taskId) async {
    try {
      // 暂停下载
      await pauseDownload(taskId);

      // 删除下载目录
      final downloadDir = await _getDownloadDirectory(taskId);
      if (await downloadDir.exists()) {
        await downloadDir.delete(recursive: true);
        logger.i('M3U8下载目录已删除: ${downloadDir.path}');
      }

      // 清理缓存
      _m3u8Cache.remove(taskId);
      _jsonParseMap.remove(taskId);
      _vipM3U8Map.remove(taskId);
    } catch (e) {
      logger.e('删除M3U8下载文件失败: $taskId, 错误: $e');
    }
  }

  /// 删除所有下载文件
  Future<void> deleteAllDownloads() async {
    try {
      // 暂停所有下载
      for (final taskId in _cancelTokens.keys.toList()) {
        await pauseDownload(taskId);
      }

      // 删除所有M3U8文件
      await _deleteAllM3U8Files();

      // 清理缓存
      _m3u8Cache.clear();
      _jsonParseMap.clear();
      _vipM3U8Map.clear();

      logger.i('所有M3U8下载已暂停并删除');
    } catch (e) {
      logger.e('暂停所有M3U8下载失败: $e');
    }
  }

  /// 删除所有M3U8文件
  Future<void> _deleteAllM3U8Files() async {
    try {
      // 从DownloadManager获取所有M3U8任务并删除文件
      final downloadManager = Get.find<DownloadManager>();
      final tasks = downloadManager.downloadTasks;

      for (final task in tasks) {
        if (task.isM3U8) {
          final downloadDir = await _getDownloadDirectory(task.id);
          if (await downloadDir.exists()) {
            await downloadDir.delete(recursive: true);
            logger.i('M3U8下载目录已删除: ${downloadDir.path}');
          }
        }
      }

      logger.i('所有M3U8文件删除完成');
    } catch (e) {
      logger.e('删除所有M3U8文件失败: $e');
    }
  }

  /// 获取本地M3U8文件路径
  /// 用于检查指定URL是否有本地下载的M3U8文件
  Future<String?> getLocalM3U8File(String url) async {
    try {
      // 从DownloadManager获取所有下载任务，查找匹配的URL
      final downloadManager = Get.find<DownloadManager>();
      final tasks = downloadManager.downloadTasks;

      for (final task in tasks) {
        // 🔥 1. 获取原始URL (从任务对应的剧集中获取)
        String? originalUrl;
        try {
          final episodes = task.movieEntity.getEpisodeList();
          if (task.episodeIndex >= 0 && task.episodeIndex < episodes.length) {
            originalUrl = episodes[task.episodeIndex].url;
          }
        } catch (e) {
          logger.w('获取原始URL失败: ${task.id}');
        }

        // 🔥 2. 检查匹配: 匹配任务中的videoUrl(可能是解析后的) 或者 匹配原始URL
        bool isUrlMatched = task.videoUrl == url;
        if (!isUrlMatched && originalUrl != null) {
          isUrlMatched = originalUrl == url;
        }

        if (isUrlMatched &&
            task.status == DownloadStatus.completed &&
            task.isM3U8) {
          final localPath = await _getLocalM3U8Path(task.id);
          if (localPath != null && await File(localPath).exists()) {
            logger.i('找到本地M3U8文件: $localPath');
            return localPath;
          }
        }
      }

      logger.w('未找到本地M3U8文件: $url');
      return null;
    } catch (e) {
      logger.e('获取本地M3U8文件失败: $e');
      return null;
    }
  }

  /// 获取本地M3U8文件路径
  Future<String?> _getLocalM3U8Path(String taskId) async {
    final downloadDir = await _getDownloadDirectory(taskId);
    final localM3U8File = File('${downloadDir.path}/index.m3u8');
    if (await localM3U8File.exists()) {
      return localM3U8File.path;
    }
    return null;
  }

  /// 获取下载目录
  Future<Directory> _getDownloadDirectory(String taskId) async {
    final resolver = _directoryResolver;
    if (resolver != null) return resolver(taskId);
    // 使用DownloadManager的下载目录
    final downloadManager = Get.find<DownloadManager>();
    final baseDir = downloadManager.m3u8DownloadDirectory;
    final fileNameMD5 = taskId.hashCode.toString();
    final savePath = '${baseDir.path}/$fileNameMD5';
    await Directory(savePath).create(recursive: true);
    return Directory(savePath);
  }

  /// 下载M3U8文件内容
  Future<String> _downloadM3U8(
    String url,
    String taskId,
    CancelToken cancelToken,
  ) async {
    // 检查缓存
    final cachedM3u8String = _m3u8Cache[url];
    if (cachedM3u8String != null && cachedM3u8String.isNotEmpty) {
      logger.i('使用M3U8播放列表缓存');
      return cachedM3u8String;
    }

    try {
      // 使用解析URL获取真实M3U8地址
      String? jsonParse = _jsonParseMap[taskId];
      String vipM3U8Url =
          await (_urlResolver?.call(url, jsonParse) ??
              app.jsonParseWithUrl(url, jsonParse));
      _checkCancelled(cancelToken);

      // 🔥 修复:不再检查.m3u8后缀,信任解析API返回的URL(type=hls)
      // if (!vipM3U8Url.contains('.m3u8')) {
      //   throw Exception('解析后的URL不是M3U8格式');
      // }

      _vipM3U8Map[url] = vipM3U8Url;

      final response = await _dio.get(vipM3U8Url, cancelToken: cancelToken);
      if (response.statusCode == 200) {
        String m3u8String = response.data;
        _m3u8Cache[url] = m3u8String;
        logger.i('M3U8播放列表下载成功');
        return m3u8String;
      } else {
        throw Exception('下载M3U8失败，状态码: ${response.statusCode}');
      }
    } catch (e) {
      logger.e('下载M3U8失败: ${e.runtimeType}');
      rethrow;
    }
  }

  /// 解析M3U8文件
  Future<HlsMediaPlaylist?> _parseM3U8(
    String url,
    String taskId,
    CancelToken cancelToken,
  ) async {
    try {
      String m3u8String = await _downloadM3U8(url, taskId, cancelToken);
      if (m3u8String.isEmpty) {
        logger.e('M3U8文件内容为空');
        return null;
      }

      String realUrl = _vipM3U8Map[url] ?? url;
      final playlist = await HlsPlaylistParser.create().parseString(
        Uri.parse(realUrl),
        m3u8String,
      );

      if (playlist is HlsMasterPlaylist) {
        logger.i('解析出M3U主播放列表');
        // 取第一个播放文件
        String? m3u8Url = playlist.mediaPlaylistUrls.first?.toString();
        if (m3u8Url != null && m3u8Url.isNotEmpty) {
          return await _parseM3U8(m3u8Url, taskId, cancelToken);
        }
      } else if (playlist is HlsMediaPlaylist) {
        logger.i('解析出M3U8播放文件，包含${playlist.segments.length}个片段');
        return playlist;
      }

      return null;
    } catch (e) {
      logger.e('解析M3U8失败: ${e.runtimeType}');
      return null;
    }
  }

  /// 切片先写临时文件，完整成功后才提升为可复用文件。
  Future<HlsDownloadResult> _downloadTSFiles(
    DownloadTask task,
    HlsMediaPlaylist playlist,
    CancelToken token,
  ) async {
    final indices = <int>[];
    final directory = await _getDownloadDirectory(task.id);
    final keys = <String, List<int>>{};
    for (var i = 0; i < playlist.segments.length; i++) {
      _checkCancelled(token);
      final segment = playlist.segments[i];
      final file = File('${directory.path}/$i.ts');
      if (!segment.hasGapTag &&
          await file.exists() &&
          await file.length() > 0) {
        indices.add(i);
        onProgress?.call(task.id, (i + 1) / playlist.segments.length);
        continue;
      }
      final temporary = File('${file.path}.part');
      if (await file.exists()) await file.delete();
      if (await temporary.exists()) await temporary.delete();
      if (!segment.hasGapTag) {
        for (var attempt = 0; attempt < 3; attempt++) {
          _checkCancelled(token);
          try {
            final url = Uri.parse(
              playlist.baseUri!,
            ).resolve(segment.url!).toString();
            final keyUri = segment.fullSegmentEncryptionKeyUri;
            if (keyUri != null) {
              final keyUrl = Uri.parse(
                playlist.baseUri!,
              ).resolve(keyUri).toString();
              var key = keys[keyUrl];
              if (key == null) {
                final response = await _dio.get<List<int>>(
                  keyUrl,
                  options: Options(responseType: ResponseType.bytes),
                  cancelToken: token,
                );
                key = response.data;
                if (key == null || key.length != 16) throw StateError('加密密钥无效');
                keys[keyUrl] = key;
              }
              final response = await _dio.get<List<int>>(
                url,
                options: Options(responseType: ResponseType.bytes),
                cancelToken: token,
              );
              final ivHex =
                  segment.encryptionIV?.replaceFirst(RegExp(r'^0[xX]'), '') ??
                  ((playlist.mediaSequence ?? 0) + i).toRadixString(16);
              final decrypted =
                  Encrypter(
                    AES(Key(Uint8List.fromList(key)), mode: AESMode.cbc),
                  ).decryptBytes(
                    Encrypted(Uint8List.fromList(response.data ?? [])),
                    iv: IV.fromBase16(ivHex.padLeft(32, '0')),
                  );
              _checkCancelled(token);
              await temporary.writeAsBytes(decrypted, flush: true);
            } else {
              await _dio.download(url, temporary.path, cancelToken: token);
            }
            _checkCancelled(token);
            if (!await temporary.exists() || await temporary.length() == 0) {
              throw StateError('切片内容为空');
            }
            await temporary.rename(file.path);
            indices.add(i);
            break;
          } catch (e) {
            if (await temporary.exists()) await temporary.delete();
            _checkCancelled(token);
            logger.w(
              '切片下载失败: 任务=${task.id}, 序号=$i, 尝试=${attempt + 1}/3, 类型=${e.runtimeType}',
            );
            if (attempt < 2) {
              await Future.any([
                Future<void>.delayed(retryDelay * (attempt + 1)),
                token.whenCancel.then<void>((_) {}),
              ]);
            }
          }
        }
      }
      _checkCancelled(token);
      onProgress?.call(task.id, (i + 1) / playlist.segments.length);
    }
    return HlsDownloadResult(playlist, indices);
  }

  Future<void> _generateLocalM3U8(
    DownloadTask task,
    HlsDownloadResult result,
    CancelToken token,
  ) async {
    final directory = await _getDownloadDirectory(task.id);
    final temporary = File('${directory.path}/index.m3u8.part');
    try {
      await temporary.writeAsString(result.localPlaylist, flush: true);
      _checkCancelled(token);
      // 补下载成功后必须更新旧播放列表，而不是看到文件存在就提前返回。
      await temporary.rename('${directory.path}/index.m3u8');
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }

  @override
  void onClose() {
    // 取消所有下载
    for (final cancelToken in _cancelTokens.values) {
      if (!cancelToken.isCancelled) {
        cancelToken.cancel();
      }
    }
    _cancelTokens.clear();
    super.onClose();
  }
}
