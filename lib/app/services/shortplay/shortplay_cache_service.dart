import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';
import '../../data/shortplay/shortplay_models.dart';
import 'shortplay_api.dart';
import 'shortplay_api_factory.dart';

enum ShortplayCacheState {
  queued('等待中'),
  downloading('缓存中'),
  pausing('暂停中'),
  paused('已暂停'),
  verifying('正在校验'),
  complete('已完成'),
  failed('缓存失败'),
  invalid('需重新缓存');

  const ShortplayCacheState(this.label);
  final String label;
}

class ShortplayCacheException implements Exception {
  const ShortplayCacheException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ShortplayCacheSpaceException extends ShortplayCacheException {
  const ShortplayCacheSpaceException(super.message);
}

class _CacheIntegrityException extends ShortplayCacheException {
  const _CacheIntegrityException(super.message);
}

class ShortplayCacheBatchResult {
  const ShortplayCacheBatchResult(this.succeeded, this.errors);
  final List<String> succeeded;
  final Map<String, String> errors;
}

class _CacheChunk {
  const _CacheChunk(this.offset, this.length, this.hash);
  final int offset, length;
  final String hash;
  Map<String, Object> toJson() => {
    'offset': offset,
    'length': length,
    'hash': hash,
  };
  factory _CacheChunk.fromJson(Map json) {
    final offset = (json['offset'] as num).toInt(),
        length = (json['length'] as num).toInt(),
        hash = json['hash'] as String;
    if (offset < 0 ||
        length <= 0 ||
        length > 65536 ||
        !RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) {
      throw const FormatException('缓存分块校验信息无效');
    }
    return _CacheChunk(offset, length, hash);
  }
}

class ShortplayCacheJob {
  ShortplayCacheJob({
    required this.series,
    required this.directory,
    required this.episode,
    required this.definition,
  });
  final ShortplaySeries series;
  List<ShortplayEpisode> directory;
  ShortplayEpisode episode;
  final String definition;
  String get id => sha256
      .convert(
        utf8.encode(jsonEncode([series.id, episode.videoId, definition])),
      )
      .toString();
  ShortplayCacheState state = ShortplayCacheState.paused;
  int bytes = 0, total = 0;
  String prefixHash = '', digest = '', message = '';
  final _chunks = <_CacheChunk>[];
  double get progress => total > 0 ? (bytes / total).clamp(0, 1) : 0;
  Map<String, dynamic> toJson({bool includeDirectory = true}) => {
    if (includeDirectory) 'series': series.toJson(),
    'seriesId': series.id,
    if (includeDirectory)
      'episodes': [
        for (final e in directory) {'item_id': e.videoId, 'title': e.title},
      ],
    'episodeId': episode.videoId,
    'definition': definition,
    'state': state.name,
    'message': message,
    'bytes': bytes,
    'total': total,
    'prefixHash': prefixHash,
    'digest': digest,
    'chunks': _chunks.map((c) => c.toJson()).toList(),
  };
  factory ShortplayCacheJob.fromJson(
    Map<String, dynamic> json, {
    ShortplayEpisodeDirectory? storedDirectory,
  }) {
    final series =
        storedDirectory?.series ??
        ShortplaySeries.fromJson(
          Map<String, dynamic>.from(json['series'] as Map),
        );
    final raw = storedDirectory == null ? json['episodes'] as List : const [];
    final episodes =
        storedDirectory?.episodes ??
        [
          for (var i = 0; i < raw.length; i++)
            ShortplayEpisode.fromJson(
              series.id,
              i,
              Map<String, dynamic>.from(raw[i] as Map),
            ),
        ];
    final definition = json['definition'] as String;
    if (episodes.isEmpty ||
        episodes.length > 10000 ||
        definition.length > 32 ||
        definition.isEmpty) {
      throw const FormatException('缓存信息无效');
    }
    final job = ShortplayCacheJob(
      series: series,
      directory: storedDirectory == null
          ? List.unmodifiable(episodes)
          : episodes,
      episode: episodes.firstWhere((e) => e.videoId == json['episodeId']),
      definition: definition,
    );
    job.state = ShortplayCacheState.values.firstWhere(
      (s) => s.name == json['state'],
    );
    job.bytes = (json['bytes'] as num).toInt();
    job.total = (json['total'] as num).toInt();
    job.prefixHash = json['prefixHash'] as String;
    job.digest = json['digest'] as String;
    job.message = json['message'] is String ? json['message'] as String : '';
    for (final raw in (json['chunks'] as List? ?? [])) {
      job._chunks.add(_CacheChunk.fromJson(raw as Map));
    }
    if (job.bytes < 0 || job.total < 0 || job.bytes > job.total) {
      throw const FormatException('缓存大小无效');
    }
    return job;
  }
}

typedef ShortplayCacheResolve =
    Future<ShortplayMediaSource> Function(
      ShortplayEpisode episode,
      String definition,
      CancelToken token,
    );

class _LocalPlayback {
  _LocalPlayback(this.seriesId, this.episodeId, this.stop);
  final String seriesId, episodeId;
  final Future<void> Function() stop;
}

/// 下载由模块服务持有，路由退出不会取消；清单仅保存内容身份及文件校验值。
class ShortplayCacheService extends GetxService with WidgetsBindingObserver {
  ShortplayCacheService({
    required Directory directory,
    required ShortplayDownloadReader reader,
    required ShortplayCacheResolve resolve,
    Future<int> Function()? freeSpace,
  }) : _directory = directory,
       _reader = reader,
       _resolve = resolve,
       _freeSpace = freeSpace;
  final Directory _directory;
  final ShortplayDownloadReader _reader;
  final ShortplayCacheResolve _resolve;
  final Future<int> Function()? _freeSpace;
  final availableBytes = RxnInt();
  final usedBytes = 0.obs;
  final queueRunning = false.obs;
  final storageError = ''.obs;
  final _playbackPriority = <Object>{};
  int _operations = 0;
  Future<void> _mutations = Future.value();
  Future<void>? _storageRefresh;
  final jobs = <ShortplayCacheJob>[].obs;
  final notice = ''.obs;
  Future<void>? _running;
  Future<void> _writing = Future.value();
  CancelToken? _cancel;
  String? _activeId, _readerId, _resumeOnForeground;
  int _generation = 0;
  bool _foreground = true,
      _closed = false,
      _initialized = false,
      _manifestValid = true;
  final _players = <Object, _LocalPlayback>{};
  final _deleting = <String>{};

  static Future<void> register() async {
    if (Get.isRegistered<ShortplayCacheService>() ||
        !(Platform.isIOS || Platform.isAndroid)) {
      return;
    }
    ShortplayApi? client;
    final root = await getApplicationSupportDirectory();
    final service = ShortplayCacheService(
      directory: Directory('${root.path}/shortplay_cache_v1'),
      reader: MethodChannelShortplayDownloadReader(),
      freeSpace: MethodChannelShortplayDownloadReader().availableBytes,
      resolve: (episode, definition, token) {
        final api = client ??= createShortplayApi();
        return api is ShortplayQualityApi
            ? (api as ShortplayQualityApi).resolveQuality(
                episode,
                definition: definition,
                cancelToken: token,
              )
            : api.resolve(episode, cancelToken: token);
      },
    );
    await service.initialize();
    // 客户端是按需创建的，关闭时通过同一个闭包取得实例。
    service._disposeApi = () => client?.dispose();
    Get.put(service, permanent: true);
  }

  void Function()? _disposeApi;
  File _file(ShortplayCacheJob job, {bool partial = false}) =>
      File('${_directory.path}/${job.id}.${partial ? 'part' : 'mp4'}');
  ShortplayCacheJob? find(String id) =>
      jobs.firstWhereOrNull((j) => j.id == id);
  bool get busy => _running != null || _readerId != null;
  ShortplayEpisodeDirectory? directoryFor(String seriesId) {
    ShortplayCacheJob? job;
    for (final candidate in jobs) {
      if (candidate.series.id == seriesId) job = candidate;
    }
    return job == null
        ? null
        : ShortplayEpisodeDirectory(
            episodes: job.directory,
            series: job.series,
          );
  }

  void bindPlayback(
    Object owner,
    String seriesId,
    String episodeId,
    Future<void> Function() stop,
  ) => _players[owner] = _LocalPlayback(seriesId, episodeId, stop);
  void unbindPlayback(Object owner) => _players.remove(owner);

  Future<void> initialize() async {
    if (_initialized) return;
    await _directory.create(recursive: true);
    final manifest = File('${_directory.path}/manifest.json');
    if (await manifest.exists()) {
      try {
        final json = jsonDecode(await manifest.readAsString()) as Map;
        if (json['version'] != 1 && json['version'] != 2) {
          throw const FormatException('缓存版本不支持');
        }
        if (json['version'] == 1) {
          final backup = File('${_directory.path}/manifest.v1.bak');
          if (!await backup.exists()) await manifest.copy(backup.path);
        }
        final directories = <String, ShortplayEpisodeDirectory>{};
        if (json['version'] == 2) {
          for (final entry in (json['series'] as Map).entries) {
            final metadata = entry.value as Map;
            final series = ShortplaySeries.fromJson(
              Map<String, dynamic>.from(metadata['series'] as Map),
            );
            if (series.id != entry.key) throw const FormatException('缓存目录身份无效');
            final raw = metadata['episodes'] as List;
            directories[series.id] = ShortplayEpisodeDirectory(
              series: series,
              episodes: List.unmodifiable([
                for (var i = 0; i < raw.length; i++)
                  ShortplayEpisode.fromJson(
                    series.id,
                    i,
                    Map<String, dynamic>.from(raw[i] as Map),
                  ),
              ]),
            );
          }
        }
        for (final item in json['jobs'] as List) {
          final job = ShortplayCacheJob.fromJson(
            Map<String, dynamic>.from(item as Map),
            storedDirectory: json['version'] == 2
                ? directories[(item)['seriesId']] ??
                      (throw const FormatException('缓存目录缺失'))
                : null,
          );
          if (find(job.id) != null) throw const FormatException('缓存信息重复');
          jobs.add(job);
          if (job.state == ShortplayCacheState.complete ||
              job.state == ShortplayCacheState.verifying &&
                  job.digest.isNotEmpty &&
                  await _file(job).exists()) {
            if (await _validFile(job, full: false)) {
              job.state = ShortplayCacheState.complete;
            } else {
              job.state = ShortplayCacheState.invalid;
              job.message = '缓存文件丢失或损坏，需重新缓存';
            }
          } else {
            final part = _file(job, partial: true);
            final savedBytes = job.bytes;
            job.bytes = await part.exists() ? await part.length() : 0;
            if (savedBytes > 0 && job.bytes == 0) {
              job.state = ShortplayCacheState.invalid;
              job.message = '部分缓存文件丢失，需重新缓存';
            } else if (job.bytes > job.total) {
              job.state = ShortplayCacheState.invalid;
              job.message = '部分文件大小异常，需重新缓存';
            } else if (job.state != ShortplayCacheState.invalid &&
                job.state != ShortplayCacheState.failed) {
              job.state = ShortplayCacheState.paused;
            }
          }
        }
      } catch (_) {
        jobs.clear();
        _manifestValid = false;
        notice.value = '缓存清单无法读取，原文件已保留';
      }
    }
    _initialized = true;
    _foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    if (_manifestValid) await _save();
    await refreshStorage();
  }

  void _normalizeDirectories() {
    final groups = <String, List<ShortplayCacheJob>>{};
    for (final job in jobs) {
      (groups[job.series.id] ??= []).add(job);
    }
    for (final group in groups.values) {
      final snapshots = group.map((job) => job.directory).toSet();
      if (snapshots.length <= 1) continue;
      // 旧目录中的缓存仍须可达；合并真实ID，保留原有顺序并追加新集。
      final merged = <String, ShortplayEpisode>{};
      for (final snapshot in snapshots) {
        for (final episode in snapshot) {
          merged[episode.videoId] = episode;
        }
      }
      final directory = List<ShortplayEpisode>.unmodifiable([
        for (final entry in merged.values.indexed)
          ShortplayEpisode(
            seriesId: entry.$2.seriesId,
            videoId: entry.$2.videoId,
            index: entry.$1,
            title: entry.$2.title,
          ),
      ]);
      final byId = {for (final episode in directory) episode.videoId: episode};
      for (final job in group) {
        job.directory = directory;
        job.episode = byId[job.episode.videoId]!;
      }
    }
  }

  Future<void> _save() {
    if (!_manifestValid) {
      return Future.error(const ShortplayCacheException('缓存清单无法读取，原文件已保留'));
    }
    _normalizeDirectories();
    final metadata = <String, Object>{};
    for (final job in jobs) {
      if (metadata.containsKey(job.series.id)) continue;
      metadata[job.series.id] = {
        'series': job.series.toJson(),
        'episodes': [
          for (final e in job.directory)
            {'item_id': e.videoId, 'title': e.title},
        ],
      };
    }
    final content = jsonEncode({
      'version': 2,
      'series': metadata,
      'jobs': jobs.map((j) => j.toJson(includeDirectory: false)).toList(),
    });
    final pending = _writing.then((_) async {
      final temp = File('${_directory.path}/manifest.pending');
      await temp.writeAsString(content, flush: true);
      await temp.rename('${_directory.path}/manifest.json');
    });
    _writing = pending.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {},
    );
    return pending.catchError((Object error) {
      queueRunning.value = false;
      notice.value = '缓存记录保存失败，队列已暂停，原文件已保留';
      throw const ShortplayCacheException('缓存记录保存失败，请检查可用空间后重试');
    });
  }

  Future<T> _edit<T>(Future<T> Function() action) {
    _operations++;
    final pending = _mutations.then((_) => action());
    _mutations = pending.then<void>(
      (_) {},
      onError: (Object e, StackTrace s) {},
    );
    return pending.whenComplete(() {
      _operations--;
      _startQueued();
    });
  }

  Future<void> cacheEpisode(
    ShortplaySeries series,
    List<ShortplayEpisode> directory,
    ShortplayEpisode episode,
    String definition,
  ) async {
    await enqueue(series, directory, [episode], definition);
  }

  Future<int> enqueue(
    ShortplaySeries series,
    List<ShortplayEpisode> directory,
    Iterable<ShortplayEpisode> selected,
    String definition,
  ) => _edit(() async {
    if (_closed || !_initialized || !_manifestValid) {
      throw const ShortplayCacheException('缓存服务尚未就绪');
    }
    final targets = {for (final e in selected) e.videoId: e};
    if (directory.isEmpty ||
        directory.length > 10000 ||
        definition.isEmpty ||
        definition.length > 32 ||
        directory.any((e) => e.seriesId != series.id) ||
        targets.values.any(
          (e) =>
              e.seriesId != series.id ||
              !directory.any((d) => d.videoId == e.videoId),
        )) {
      throw const ShortplayCacheException('缓存剧集信息无效');
    }
    final snapshot = List<ShortplayEpisode>.unmodifiable(directory);
    var count = 0;
    for (final episode in directory.where(
      (e) => targets.containsKey(e.videoId),
    )) {
      final candidate = ShortplayCacheJob(
        series: series,
        directory: snapshot,
        episode: episode,
        definition: definition,
      );
      final old = find(candidate.id);
      if (old?.state == ShortplayCacheState.complete) {
        if (await _validFile(old!)) continue;
        old.state = ShortplayCacheState.invalid;
        old.message = '缓存文件丢失或损坏，需重新缓存';
        continue;
      }
      if (old?.state == ShortplayCacheState.invalid ||
          old?.state == ShortplayCacheState.downloading ||
          old?.state == ShortplayCacheState.verifying ||
          old?.state == ShortplayCacheState.pausing ||
          old?.state == ShortplayCacheState.queued) {
        continue;
      }
      final job = old ?? candidate;
      if (old == null) jobs.add(job);
      job.state = ShortplayCacheState.queued;
      job.message = '';
      count++;
    }
    if (count > 0) queueRunning.value = true;
    notice.value = count > 0
        ? '已加入$count集，按顺序缓存'
        : '所选剧集已缓存或已在队列中；损坏文件请在缓存页重新缓存';
    await _save();
    jobs.refresh();
    return count;
  });

  Future<void> resume(String id) async => resumeMany([id]);
  Future<void> resumeMany(Iterable<String> ids) => _edit(() async {
    if (_closed) return;
    // 清理失败会保留流的所有权；先重试关闭，不能另开一个下载流。
    if (_readerId != null && _running == null && _activeId != null) {
      await _pauseJob(_activeId!);
    }
    var count = 0;
    for (final id in ids.toSet()) {
      final job = find(id);
      if (job == null ||
          job.state == ShortplayCacheState.complete ||
          job.state == ShortplayCacheState.invalid ||
          job.id == _activeId) {
        continue;
      }
      job.state = ShortplayCacheState.queued;
      job.message = '';
      count++;
    }
    if (count > 0) queueRunning.value = true;
    await _save();
    jobs.refresh();
  });
  Future<void> pauseAll() => _edit(() async {
    queueRunning.value = false;
    _resumeOnForeground = null;
    for (final job in jobs) {
      if (job.state == ShortplayCacheState.queued) {
        job.state = ShortplayCacheState.paused;
      }
    }
    final id = _activeId;
    if (id != null) await _pauseJob(id);
    await _save();
    jobs.refresh();
  });
  Future<void> pauseMany(Iterable<String> ids) => _edit(() async {
    for (final id in ids.toSet()) {
      await _pauseJob(id);
    }
    await _save();
    jobs.refresh();
  });
  void _startQueued() {
    if (_closed ||
        !_foreground ||
        !queueRunning.value ||
        _operations > 0 ||
        _playbackPriority.isNotEmpty ||
        busy) {
      return;
    }
    final job = jobs.firstWhereOrNull(
      (j) => j.state == ShortplayCacheState.queued,
    );
    if (job == null) {
      queueRunning.value = false;
      return;
    }
    _activeId = job.id;
    final generation = ++_generation;
    job.state = ShortplayCacheState.downloading;
    job.message = '正在解析缓存资源';
    jobs.refresh();
    final pending = _run(job, generation);
    _running = pending;
    pending.then<void>(
      (_) {
        if (identical(_running, pending)) {
          _running = null;
          if (_readerId == null) _activeId = null;
        }
        _startQueued();
      },
      onError: (Object error, StackTrace stack) {
        _running = null;
        queueRunning.value = false;
        notice.value = '缓存资源未完成清理，请重试暂停';
      },
    );
  }

  bool _current(int generation) =>
      !_closed && _foreground && generation == _generation;
  Future<void> _run(ShortplayCacheJob job, int generation) async {
    RandomAccessFile? output;
    try {
      await _requireSpace(0);
      if (!_current(generation)) return;
      final token = _cancel = CancelToken();
      final source = await _resolve(job.episode, job.definition, token);
      if (!_current(generation)) return;
      if (source.isLocal ||
          source.definition.isNotEmpty && source.definition != job.definition) {
        throw const ShortplayCacheException('缓存清晰度与解析结果不一致');
      }
      final requestId = _readerId =
          'cache-${job.id.substring(0, 16)}-${DateTime.now().microsecondsSinceEpoch}';
      final total = await _reader.open(
        requestId: requestId,
        url: source.url.toString(),
        keyHex: source.keyHex,
      );
      if (!_current(generation)) return;
      final prefix = await _reader.read(
        requestId: requestId,
        offset: 0,
        length: total.clamp(1, 4096),
      );
      if (prefix.length != total.clamp(1, 4096)) {
        throw const ShortplayCacheException('缓存文件头读取不完整');
      }
      final hash = sha256.convert(prefix).toString(),
          part = _file(job, partial: true);
      final offset = await part.exists() ? await part.length() : 0;
      if (offset > 0 &&
          (job.total != total || job.prefixHash != hash || offset > total)) {
        throw const _CacheIntegrityException('源文件已变化，需重新缓存');
      }
      if (offset > 0) {
        await _verifyPartial(job, part, offset, requestId, generation);
      } else {
        job._chunks.clear();
      }
      await _requireSpace(total - offset);
      if (!_current(generation)) return;
      job.total = total;
      job.bytes = offset;
      job.prefixHash = hash;
      job.message = '';
      await _save();
      jobs.refresh();
      output = await part.open(mode: FileMode.append);
      var lastSave = DateTime.now();
      while (_current(generation) && job.bytes < total) {
        final data = await _reader.read(
          requestId: requestId,
          offset: job.bytes,
          length: (total - job.bytes).clamp(1, 65536),
        );
        if (!_current(generation)) break;
        if (data.isEmpty || data.length > total - job.bytes) {
          throw const ShortplayCacheException('缓存数据不完整，请重试');
        }
        await output.writeFrom(data);
        job._chunks.add(
          _CacheChunk(job.bytes, data.length, sha256.convert(data).toString()),
        );
        job.bytes += data.length;
        jobs.refresh();
        if (DateTime.now().difference(lastSave).inMilliseconds >= 500) {
          await output.flush();
          await _requireSpace(total - job.bytes);
          await _save();
          await refreshStorage();
          lastSave = DateTime.now();
        }
      }
      await output.flush();
      await output.close();
      output = null;
      if (!_current(generation)) return;
      job.state = ShortplayCacheState.verifying;
      jobs.refresh();
      final path = part.path;
      final expected = job.total;
      job.digest = await Isolate.run(() => _inspectMp4(path, expected));
      if (!_current(generation)) return;
      await _save();
      await part.rename(_file(job).path);
      job.state = ShortplayCacheState.complete;
      job.message = '';
      notice.value = '${job.episode.displayTitle}缓存完成';
    } catch (error) {
      if (_current(generation)) {
        if (error is ShortplayCacheSpaceException ||
            error is FileSystemException &&
                [28, 112, 122].contains(error.osError?.errorCode)) {
          queueRunning.value = false;
          notice.value = '空间不足，缓存队列已暂停，已有进度保留';
        }
        job.state = error is _CacheIntegrityException
            ? ShortplayCacheState.invalid
            : ShortplayCacheState.failed;
        job.message = error is ShortplayCacheException
            ? error.message
            : '缓存失败，请检查网络或可用空间后重试';
      }
    } finally {
      try {
        await output?.close();
      } catch (_) {
        queueRunning.value = false;
        job.state = ShortplayCacheState.failed;
        job.message = '文件写入未完成，请检查空间后重试';
      }
      try {
        await _closeReader();
      } catch (_) {
        job.state = ShortplayCacheState.failed;
        job.message = '缓存资源清理未完成，请点击暂停重试清理';
        queueRunning.value = false;
      }
      if (job.state == ShortplayCacheState.downloading ||
          job.state == ShortplayCacheState.pausing ||
          job.state == ShortplayCacheState.verifying) {
        job.state = ShortplayCacheState.paused;
      }
      try {
        await _save();
      } catch (_) {
        notice.value = '缓存记录保存失败，原文件已保留';
      }
      _cancel = null;
      await refreshStorage();
      jobs.refresh();
    }
  }

  Future<void> _closeReader() async {
    final id = _readerId;
    if (id == null) return;
    await _reader.close(id);
    _readerId = null;
  }

  Future<void> _verifyPartial(
    ShortplayCacheJob job,
    File part,
    int length,
    String requestId,
    int generation,
  ) async {
    final input = await part.open();
    var covered = 0;
    try {
      for (final chunk in job._chunks) {
        if (!_current(generation)) return;
        if (chunk.offset != covered || covered + chunk.length > length) {
          throw const _CacheIntegrityException('部分缓存不完整，需重新缓存');
        }
        final bytes = await input.read(chunk.length);
        if (bytes.length != chunk.length ||
            sha256.convert(bytes).toString() != chunk.hash) {
          throw const _CacheIntegrityException('部分缓存已损坏，需重新缓存');
        }
        covered += chunk.length;
      }
      // 异常关闭可能留下尚未落入清单的尾块；逐字节与重新解析后的真实流核对，
      // 验证成功后继续保留这些字节，不丢弃它们或把重下伪装成续传。
      while (covered < length && _current(generation)) {
        final data = await _reader.read(
          requestId: requestId,
          offset: covered,
          length: (length - covered).clamp(1, 65536),
        );
        final saved = await input.read(data.length);
        if (data.isEmpty ||
            saved.length != data.length ||
            sha256.convert(saved).toString() !=
                sha256.convert(data).toString()) {
          throw const _CacheIntegrityException('部分缓存已损坏或来源变化，需重新缓存');
        }
        job._chunks.add(
          _CacheChunk(covered, data.length, sha256.convert(data).toString()),
        );
        covered += data.length;
      }
    } finally {
      await input.close();
    }
  }

  Future<void> waitIdle() async {
    while (true) {
      await _mutations;
      final pending = _running;
      if (pending == null) return;
      await pending;
      await Future<void>.value();
    }
  }

  Future<void> pause(String id, {bool automatic = false}) => _edit(() async {
    await _pauseJob(id, automatic: automatic);
    await _save();
    jobs.refresh();
  });
  Future<void> _pauseJob(String id, {bool automatic = false}) async {
    final job = find(id);
    if (job == null) return;
    if (!automatic && _resumeOnForeground == id) _resumeOnForeground = null;
    if (job.state == ShortplayCacheState.queued) {
      job.state = ShortplayCacheState.paused;
      return;
    }
    if (_activeId != id) return;
    if (job.state == ShortplayCacheState.complete) {
      await _running;
      return;
    }
    _generation++;
    _cancel?.cancel();
    job.state = ShortplayCacheState.pausing;
    jobs.refresh();
    await _running;
    if (_readerId != null) {
      await _closeReader();
      _activeId = null;
      // 文件可能已完成提交，只是流关闭失败；恢复其完成状态，避免重新下载。
      job.state = job.digest.isNotEmpty && await _validFile(job)
          ? ShortplayCacheState.complete
          : ShortplayCacheState.paused;
      job.message = '';
    }
  }

  Future<void> setForeground(bool value) {
    // 先同步捕获暂停目标；管理操作可能仍在等待播放停止，不能等到其后再取ID。
    if (!value &&
        queueRunning.value &&
        _activeId != null &&
        find(_activeId!)?.state != ShortplayCacheState.complete) {
      _resumeOnForeground = _activeId;
    }
    _foreground = value;
    return _edit(() async {
      if (!value) {
        final id = _activeId;
        if (id != null) {
          await _pauseJob(id, automatic: true);
        }
      } else {
        final id = _resumeOnForeground;
        _resumeOnForeground = null;
        if (id != null &&
            queueRunning.value &&
            find(id)?.state == ShortplayCacheState.paused) {
          find(id)!.state = ShortplayCacheState.queued;
        }
      }
      await _save();
      jobs.refresh();
    });
  }

  Future<void> setPlaybackPriority(Object owner, bool value) {
    final changed = value
        ? _playbackPriority.add(owner)
        : _playbackPriority.remove(owner);
    if (!changed || _closed) return Future.value();
    return _edit(() async {
      if (value && _activeId != null) {
        final job = find(_activeId!);
        if (job == null || job.state == ShortplayCacheState.complete) return;
        await _pauseJob(job.id, automatic: true);
        if (queueRunning.value && job.state == ShortplayCacheState.paused) {
          job.state = ShortplayCacheState.queued;
        }
        await _save();
        jobs.refresh();
      }
    });
  }

  bool get waitingForPlayback => _playbackPriority.isNotEmpty;
  Future<void> refreshStorage() {
    final existing = _storageRefresh;
    if (existing != null) return existing;
    final pending = () async {
      try {
        var size = 0;
        await for (final entity in _directory.list(followLinks: false)) {
          if (entity is File &&
              RegExp(r'/[0-9a-f]{64}\.(mp4|part)$').hasMatch(entity.path)) {
            size += await entity.length();
          }
        }
        usedBytes.value = size;
        if (_freeSpace != null) {
          final free = await _freeSpace();
          if (free < 0) throw StateError('capacity');
          availableBytes.value = free;
        }
        storageError.value = '';
      } catch (_) {
        availableBytes.value = null;
        storageError.value = '可用空间暂时无法读取';
      }
    }();
    _storageRefresh = pending;
    pending.whenComplete(() => _storageRefresh = null);
    return pending;
  }

  Future<void> _requireSpace(int remaining) async {
    if (_freeSpace == null) return;
    int free;
    try {
      free = await _freeSpace();
    } catch (_) {
      queueRunning.value = false;
      throw const ShortplayCacheException('无法读取剩余空间，队列已暂停，请重试');
    }
    if (free < 0) {
      queueRunning.value = false;
      throw const ShortplayCacheException('剩余空间读数无效，请重试');
    }
    availableBytes.value = free;
    if (free < remaining + 16 * 1024 * 1024) {
      throw const ShortplayCacheSpaceException('空间不足，请释放存储空间后继续；已有进度已保留');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // iOS 控制中心等 inactive 状态也停止新读取，不借助后台权限续传。
    setForeground(state == AppLifecycleState.resumed).catchError((Object e) {
      notice.value = '缓存状态恢复失败，请在缓存页继续';
    });
  }

  Future<bool> _validFile(ShortplayCacheJob job, {bool full = true}) async {
    if (job.digest.isEmpty || job.total <= 0) return false;
    try {
      final path = _file(job).path, total = job.total;
      if (!full) {
        return await _file(job).exists() && await _file(job).length() == total;
      }
      final digest = await Isolate.run(() => _inspectMp4(path, total));
      return digest == job.digest;
    } catch (_) {
      return false;
    }
  }

  Future<ShortplayMediaSource> localSource(
    String seriesId,
    String episodeId, {
    String? definition,
  }) async {
    final available = jobs
        .where(
          (j) =>
              j.series.id == seriesId &&
              j.episode.videoId == episodeId &&
              !_deleting.contains(j.id) &&
              j.state == ShortplayCacheState.complete,
        )
        .toList();
    final candidates = available
        .where((j) => definition == null || j.definition == definition)
        .toList();
    if (definition == null) {
      candidates.sort(
        (a, b) => (a.definition == '720p' ? 0 : 1).compareTo(
          b.definition == '720p' ? 0 : 1,
        ),
      );
    }
    ShortplayCacheJob? selected;
    var changed = false;
    for (final job in candidates) {
      final valid = await _validFile(job);
      if (_deleting.contains(job.id) ||
          !identical(find(job.id), job) ||
          job.state != ShortplayCacheState.complete) {
        continue;
      }
      if (valid) {
        selected = job;
        break;
      }
      job.state = ShortplayCacheState.invalid;
      job.message = '缓存文件丢失或损坏，需重新缓存';
      changed = true;
    }
    if (changed) {
      try {
        await _save();
      } catch (_) {
        // 磁盘写入失败不能阻止已有有效文件播放；内存中仍保留损坏标记。
      }
      jobs.refresh();
    }
    final job = selected;
    if (job == null ||
        _deleting.contains(job.id) ||
        !identical(find(job.id), job) ||
        job.state != ShortplayCacheState.complete) {
      throw ShortplayCacheException(
        changed ? '缓存文件丢失或损坏，需重新缓存' : '本集尚未缓存，请联网后缓存',
      );
    }
    return ShortplayMediaSource.local(
      file: _file(job).uri,
      definition: job.definition,
      definitions: available
          .where(
            (j) =>
                j.state == ShortplayCacheState.complete &&
                !_deleting.contains(j.id),
          )
          .map((j) => j.definition)
          .toList(),
    );
  }

  bool isCached(String seriesId, String episodeId, {String? definition}) =>
      jobs.any(
        (j) =>
            j.series.id == seriesId &&
            j.episode.videoId == episodeId &&
            !_deleting.contains(j.id) &&
            (definition == null || j.definition == definition) &&
            j.state == ShortplayCacheState.complete,
      );
  Future<void> remove(String id) async {
    final result = await removeMany([id]);
    if (result.errors.isNotEmpty) {
      throw ShortplayCacheException(result.errors.values.first);
    }
  }

  Future<ShortplayCacheBatchResult> removeMany(Iterable<String> ids) =>
      _edit(() async {
        final removed = <String>[], errors = <String, String>{};
        for (final id in ids.toSet()) {
          final job = find(id);
          if (job == null) continue;
          _deleting.add(id);
          try {
            await _pauseJob(id);
            if (_activeId == id) {
              throw const ShortplayCacheException('请等待缓存资源清理后再删除');
            }
            await _deleteFiles(job);
            jobs.remove(job);
            removed.add(id);
          } catch (error) {
            errors[id] = error is ShortplayCacheException
                ? error.message
                : '停止播放或删除文件失败，请重试';
          } finally {
            _deleting.remove(id);
          }
        }
        await _save();
        await refreshStorage();
        jobs.refresh();
        return ShortplayCacheBatchResult(removed, errors);
      });
  Future<void> _deleteFiles(ShortplayCacheJob job) async {
    for (final player in _players.values.toList()) {
      if (player.seriesId == job.series.id &&
          player.episodeId == job.episode.videoId) {
        await player.stop();
      }
    }
    for (final file in [_file(job), _file(job, partial: true)]) {
      if (await file.exists()) await file.delete();
    }
  }

  Future<void> restartInvalid(String id) => _edit(() async {
    final job = find(id);
    if (job == null || job.state != ShortplayCacheState.invalid) return;
    await _deleteFiles(job);
    job.bytes = 0;
    job.total = 0;
    job.prefixHash = '';
    job.digest = '';
    job._chunks.clear();
    job.message = '';
    job.state = ShortplayCacheState.queued;
    queueRunning.value = true;
    await _save();
    jobs.refresh();
  });
  Future<void> validateFiles() => _edit(() async {
    for (final job in jobs.where(
      (j) => j.state == ShortplayCacheState.complete,
    )) {
      if (!await _validFile(job)) {
        job.state = ShortplayCacheState.invalid;
        job.message = '缓存文件丢失或损坏，需重新缓存';
      }
    }
    await _save();
    await refreshStorage();
    jobs.refresh();
  });

  Future<void> shutdown() async {
    if (_closed) return;
    _closed = true;
    queueRunning.value = false;
    _generation++;
    _cancel?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    await _mutations;
    await _running;
    await _closeReader();
    await _writing;
    _disposeApi?.call();
    _players.clear();
  }

  @override
  void onClose() {
    shutdown().catchError((Object e) {});
    super.onClose();
  }
}

/// 检查完整盒边界、必要 MP4 结构及 SHA256；CPU 计算在独立 isolate。
Future<String> _inspectMp4(String path, int expected) async {
  final file = File(path);
  if (!await file.exists() || await file.length() != expected) {
    throw const ShortplayCacheException('缓存文件大小不完整');
  }
  final input = await file.open();
  final kinds = <String>{};
  try {
    var offset = 0;
    while (offset < expected) {
      await input.setPosition(offset);
      final bytes = await input.read(16);
      if (bytes.length < 8) throw const ShortplayCacheException('缓存文件结构无效');
      final view = ByteData.sublistView(Uint8List.fromList(bytes));
      var size = view.getUint32(0);
      var header = 8;
      final type = ascii.decode(bytes.sublist(4, 8), allowInvalid: true);
      if (size == 1) {
        if (bytes.length < 16) throw const ShortplayCacheException('缓存文件结构无效');
        size = view.getUint64(8);
        header = 16;
      }
      if (size == 0) size = expected - offset;
      if (size < header || offset + size > expected) {
        throw const ShortplayCacheException('缓存文件结构不完整');
      }
      if (type == 'mdat' && size == header) {
        throw const ShortplayCacheException('缓存没有视频数据');
      }
      kinds.add(type);
      offset += size;
    }
    if (!kinds.containsAll(['ftyp', 'moov', 'mdat'])) {
      throw const ShortplayCacheException('缓存不是完整 MP4');
    }
  } finally {
    await input.close();
  }
  return (await sha256.bind(file.openRead()).first).toString();
}
