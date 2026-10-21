import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app_session.dart';
import '../data/movie_detail_entity.dart';
import '../utils/extension.dart';

class HistoryResumeSession {
  const HistoryResumeSession._({
    required this.identityKey,
    required this.contentKey,
    required String storageKey,
    required int identityRevision,
    required int policyRevision,
    required int clearRevision,
    required int recordRevision,
  }) : _storageKey = storageKey,
       _identityRevision = identityRevision,
       _policyRevision = policyRevision,
       _clearRevision = clearRevision,
       _recordRevision = recordRevision;

  final String identityKey;
  final String contentKey;
  final String _storageKey;
  final int _identityRevision, _policyRevision, _clearRevision, _recordRevision;
}

class HistoryService {
  HistoryService({
    GetStorage? storage,
    String? Function()? identity,
    bool Function()? historyEnabled,
    bool Function()? isLoggedIn,
    SupabaseClient? supabaseClient,
  }) : _injectedStorage = storage,
       _identity = identity,
       _enabled = historyEnabled,
       _loggedIn = isLoggedIn,
       _injectedSupabaseClient = supabaseClient;

  static const int maxCount = 1000;
  static const String historyKey = 'videoHistoryKey';
  static const String _remoteTable = 'watch_progress';

  final GetStorage? _injectedStorage;
  final String? Function()? _identity;
  final bool Function()? _enabled;
  final bool Function()? _loggedIn;
  final SupabaseClient? _injectedSupabaseClient;
  final revision = 0.obs;
  final _clearRevisions = <String, int>{};
  final _recordRevisions = <String, int>{};
  final _writeRevisions = <String, int>{};
  final _visibleHistory = <String, Map<String, dynamic>>{};
  final _durableHistory = <String, dynamic>{};
  String? _lastStorageKey;
  bool? _lastHistoryEnabled;
  int _identityRevision = 0, _policyRevision = 0;
  Future<void> _localWriteQueue = Future.value();
  Future<void> _lastLocalWrite = Future.value();

  GetStorage get _storage => _injectedStorage ?? app.storage;
  SupabaseClient get _remoteClient =>
      _injectedSupabaseClient ?? app.supabase.client;
  String? get _currentUserId => _identity != null
      ? _identity()
      : app.supabase.client.auth.currentUser?.id;
  bool get _historyEnabled => _enabled?.call() ?? app.isOpenHistory.value;
  bool get _isLoggedIn => _loggedIn?.call() ?? app.isLogin();

  String get resumeIdentityKey {
    refreshResumeIdentity();
    return sha256.convert(utf8.encode(_storageKeyForCurrentUser())).toString();
  }

  /// 身份和历史策略变化只更新门禁，不为没有观看记录的会话创建磁盘任务。
  void refreshResumeIdentity() {
    final key = _storageKeyForCurrentUser();
    final enabled = _historyEnabled;
    var changed = false;
    if (_lastStorageKey != null && _lastStorageKey != key) {
      _identityRevision++;
      changed = true;
    }
    if (_lastHistoryEnabled != null && _lastHistoryEnabled != enabled) {
      _policyRevision++;
      changed = true;
    }
    _lastStorageKey = key;
    _lastHistoryEnabled = enabled;
    if (changed) revision.value++;
  }

  HistoryResumeSession beginResumeSession(MovieDetailEntity entity) {
    refreshResumeIdentity();
    final storageKey = _storageKeyForCurrentUser();
    final contentKey = buildContentKey(entity);
    return HistoryResumeSession._(
      identityKey: resumeIdentityKey,
      contentKey: contentKey,
      storageKey: storageKey,
      identityRevision: _identityRevision,
      policyRevision: _policyRevision,
      clearRevision: _clearRevisions[storageKey] ?? 0,
      recordRevision: _recordRevisions['$storageKey|$contentKey'] ?? 0,
    );
  }

  bool isResumeSessionValid(HistoryResumeSession session) {
    refreshResumeIdentity();
    return _historyEnabled &&
        session._storageKey == _storageKeyForCurrentUser() &&
        session._identityRevision == _identityRevision &&
        session._policyRevision == _policyRevision &&
        session._clearRevision == (_clearRevisions[session._storageKey] ?? 0) &&
        session._recordRevision ==
            (_recordRevisions['${session._storageKey}|${session.contentKey}'] ??
                0);
  }

  MovieDetailEntity? readResumeRecord(String contentKey) {
    refreshResumeIdentity();
    if (!_historyEnabled) return null;
    try {
      final raw = getHistoryMap()[contentKey];
      if (raw is! Map) return null;
      final entity = MovieDetailEntity.fromJson(Map<String, dynamic>.from(raw));
      return _validResumeEntity(entity) && buildContentKey(entity) == contentKey
          ? entity
          : null;
    } catch (_) {
      return null;
    }
  }

  bool _validResumeEntity(MovieDetailEntity entity) =>
      entity.vodId != null &&
      !entity.isShortDrama &&
      entity.historyTime > 0 &&
      entity.historyPosition >= 0 &&
      entity.historyDuration > 0 &&
      entity.getEpisodeList().isNotEmpty;

  Future<bool> saveHistoryForResume(
    HistoryResumeSession session,
    MovieDetailEntity entity,
  ) async {
    if (!isResumeSessionValid(session) ||
        session.contentKey != buildContentKey(entity) ||
        !_validResumeEntity(entity)) {
      return false;
    }
    await _saveHistoryLocal(entity);
    return isResumeSessionValid(session);
  }

  /// 仅等待已经发生的本地变更；读取或身份刷新不隐式创建空写入。
  Future<void> flushLocalWrites() => _lastLocalWrite;

  void removeHistory(MovieDetailEntity entity) {
    refreshResumeIdentity();
    final storageKey = _storageKeyForCurrentUser();
    final userId = _currentUserId;
    final key = buildContentKey(entity);
    final revisionKey = '$storageKey|$key';
    _recordRevisions[revisionKey] = (_recordRevisions[revisionKey] ?? 0) + 1;
    Map<String, dynamic> historyMap = getHistoryMap();
    if (historyMap.containsKey(key)) {
      historyMap.remove(key);
      _observeLocalWrite(_writeHistoryMapForStorageKey(storageKey, historyMap));
    } else {
      _writeRevisions[storageKey] = (_writeRevisions[storageKey] ?? 0) + 1;
      revision.value++;
    }

    if (_isLoggedIn) {
      unawaited(_deleteRemoteRecord(contentKey: key, expectedUserId: userId));
    }
  }

  Future<void> clearHistory() async {
    refreshResumeIdentity();
    final userId = _currentUserId;
    final storageKey = _storageKeyForCurrentUser();
    _clearRevisions[storageKey] = (_clearRevisions[storageKey] ?? 0) + 1;
    if (getHistoryMap().isNotEmpty) {
      await _writeHistoryMapForStorageKey(storageKey, {});
    } else {
      _writeRevisions[storageKey] = (_writeRevisions[storageKey] ?? 0) + 1;
      revision.value++;
    }

    if (!_isLoggedIn || userId == null || _currentUserId != userId) {
      return;
    }

    try {
      await _remoteClient.from(_remoteTable).delete().eq('user_id', userId);
    } catch (e) {
      logger.w('清空云端观看记录失败: ${e.runtimeType}');
    }
  }

  // 存储视频纪录到本地
  void saveHistory(MovieDetailEntity entity) {
    _observeLocalWrite(_saveHistoryLocal(entity));
  }

  Future<void> _saveHistoryLocal(MovieDetailEntity entity) {
    refreshResumeIdentity();
    if (!_historyEnabled || entity.vodId == null) return Future.value();

    final contentKey = buildContentKey(entity);
    final storageKey = _storageKeyForCurrentUser();
    final userId = _currentUserId;
    Map<String, dynamic> historyMap = getHistoryMap();
    historyMap[contentKey] = _snapshotJson(entity);

    // 最多保留 maxCount 条历史纪录，多余的移除
    if (historyMap.length > maxCount) {
      Map<String, dynamic>? lruMap;
      for (var values in historyMap.values) {
        if (lruMap == null || lruMap['historyTime'] > values['historyTime']) {
          lruMap = values;
        }
      }
      if (lruMap != null) {
        final removeEntity = MovieDetailEntity.fromJson(
          Map<String, dynamic>.from(lruMap),
        );
        historyMap.remove(buildContentKey(removeEntity));
      }
    }
    final written = _writeHistoryMapForStorageKey(storageKey, historyMap);

    if (_isLoggedIn) {
      final snapshot = MovieDetailEntity.fromJson(_snapshotJson(entity));
      unawaited(_upsertRemoteRecord(snapshot, expectedUserId: userId));
    }
    return written;
  }

  // 获取观看历史纪录 数组
  List<MovieDetailEntity> getHistoryList() {
    Map<String, dynamic> historyMap = getHistoryMap();
    List<MovieDetailEntity> historyList = [];
    historyMap.forEach((key, value) {
      if (value is! Map) return;
      final entity = MovieDetailEntity.fromJson(
        Map<String, dynamic>.from(value),
      );
      historyList.add(entity);
    });
    historyList.sort((e1, e2) {
      return e2.historyTime.compareTo(e1.historyTime);
    });
    return historyList;
  }

  // 获取观看历史纪录 Map
  Map<String, dynamic> getHistoryMap() {
    refreshResumeIdentity();
    return _getHistoryMapByStorageKey(_storageKeyForCurrentUser());
  }

  int resolveHistoryEpisodeIndex(MovieDetailEntity entity) {
    final episodes = entity.getEpisodeList();
    if (episodes.isEmpty) {
      return 0;
    }

    if (entity.historyPlayIndex < 0) {
      return 0;
    }
    if (entity.historyPlayIndex >= episodes.length) {
      return episodes.length - 1;
    }
    return entity.historyPlayIndex;
  }

  double calculateWatchProgressPercent(MovieDetailEntity entity) {
    if (entity.historyDuration <= 0 || entity.historyPosition <= 0) {
      return 0;
    }

    final percent = entity.historyPosition / entity.historyDuration * 100;
    return percent.clamp(0, 100).toDouble();
  }

  String formatHistoryEpisodeLabel(MovieDetailEntity entity) {
    final episodes = entity.getEpisodeList();
    if (episodes.isEmpty) {
      return '继续播放';
    }

    final safeIndex = resolveHistoryEpisodeIndex(entity);
    if (entity.isShortDrama) {
      return '第 ${safeIndex + 1} 集';
    }
    return episodes[safeIndex].name;
  }

  String formatRemainingWatchTime(MovieDetailEntity entity) {
    final duration = entity.historyDuration;
    final position = entity.historyPosition;
    if (duration <= 0 || position <= 0 || position >= duration) {
      return '';
    }

    final remainingSeconds = duration - position;
    if (remainingSeconds < 60) {
      return '剩余不到 1 分钟';
    }

    final remainingMinutes = (remainingSeconds / 60).ceil();
    if (remainingMinutes < 60) {
      return '剩余 $remainingMinutes 分钟';
    }

    final hours = remainingMinutes ~/ 60;
    final minutes = remainingMinutes % 60;
    if (minutes == 0) {
      return '剩余 $hours 小时';
    }
    return '剩余 $hours 小时 $minutes 分钟';
  }

  String formatHistoryProgressSummary(MovieDetailEntity entity) {
    final percent = calculateWatchProgressPercent(entity).ceil();
    final remainingText = formatRemainingWatchTime(entity);
    if (remainingText.isEmpty) {
      return '已看 $percent%';
    }
    return '已看 $percent%，$remainingText';
  }

  String formatLastWatchTime(MovieDetailEntity entity) {
    if (entity.historyTime <= 0) {
      return '刚刚看过';
    }

    final watchedAt = DateTime.fromMillisecondsSinceEpoch(entity.historyTime);
    final difference = DateTime.now().difference(watchedAt);
    if (difference.inMinutes < 1) {
      return '刚刚看过';
    }
    if (difference.inHours < 1) {
      return '${difference.inMinutes}分钟前看过';
    }
    if (difference.inDays < 1) {
      return '${difference.inHours}小时前看过';
    }
    return '${difference.inDays}天前看过';
  }

  int countUnfinishedHistory(List<MovieDetailEntity> historyList) {
    return historyList.where((entity) => !isHistoryCompleted(entity)).length;
  }

  bool isHistoryCompleted(MovieDetailEntity entity) {
    final duration = entity.historyDuration;
    if (duration <= 0) {
      return false;
    }

    final progress = entity.historyPosition / duration;
    return entity.historyPosition >= duration - 3 || progress >= 0.95;
  }

  Future<void> syncAfterLogin() async {
    refreshResumeIdentity();
    if (!_isLoggedIn || _currentUserId == null) return;
    final userId = _currentUserId!;
    final identityRevision = _identityRevision;

    try {
      final guestMap = _getHistoryMapByStorageKey(_storageKeyForUserId(null));
      final userMap = getHistoryMap();
      final mergedLocalMap = _mergeHistoryMaps(userMap, guestMap);

      if (mergedLocalMap.isNotEmpty) {
        final writing = _writeHistoryMapForUser(userId, mergedLocalMap);
        final storageKey = _storageKeyForUserId(userId);
        final localRevision = _writeRevisions[storageKey] ?? 0;
        await writing;
        bool isCurrent() =>
            _identityMatches(userId, identityRevision) &&
            localRevision == (_writeRevisions[storageKey] ?? 0);
        if (!isCurrent()) return;
        await _pushLocalMapToRemote(mergedLocalMap, userId, isCurrent);
        if (!isCurrent()) return;
      }

      if (!_identityMatches(userId, identityRevision)) return;
      await refreshHistoryFromRemote();
    } catch (e) {
      logger.w('登录后同步观看记录失败: ${e.runtimeType}');
    }
  }

  void onSignedOut() {
    refreshResumeIdentity();
    // 读取始终按当前身份选择分区，登出无需把同一份游客记录再写一次。
    _identityRevision++;
    revision.value++;
  }

  Future<void> refreshHistoryFromRemote() async {
    refreshResumeIdentity();
    if (!_isLoggedIn || _currentUserId == null) return;
    final userId = _currentUserId!;
    final identityRevision = _identityRevision;
    final storageKey = _storageKeyForUserId(userId);
    final localRevision = _writeRevisions[storageKey] ?? 0;

    try {
      final records = await _remoteClient
          .from(_remoteTable)
          .select()
          .eq('user_id', userId)
          .order('history_time', ascending: false)
          .limit(maxCount);

      if (!_identityMatches(userId, identityRevision) ||
          localRevision != (_writeRevisions[storageKey] ?? 0)) {
        return;
      }

      final remoteMap = <String, dynamic>{};
      for (final item in records) {
        final row = Map<String, dynamic>.from(item);
        final entity = _entityFromRemoteRow(row);
        final contentKey =
            row['content_key']?.toString() ?? buildContentKey(entity);
        remoteMap[contentKey] = entity.toJson();
      }

      final mergedMap = _mergeHistoryMaps(getHistoryMap(), remoteMap);
      if (mergedMap.isNotEmpty || getHistoryMap().isNotEmpty) {
        await _writeHistoryMapForUser(userId, mergedMap);
      }
    } catch (e) {
      logger.w('拉取云端观看记录失败: ${e.runtimeType}');
    }
  }

  String buildContentKey(MovieDetailEntity entity) {
    final doubanId = entity.vodDoubanId;
    if (doubanId != null && doubanId > 0) {
      return 'douban_$doubanId';
    }

    final name = _normalizeToken(entity.vodName ?? entity.vodSub ?? '');
    final year = _normalizeToken(entity.vodYear ?? '');
    if (name.isNotEmpty) {
      return year.isNotEmpty ? 'name_${name}_$year' : 'name_$name';
    }

    final sourceUrl = _normalizeToken(entity.sourceUrl);
    final vodId = entity.vodId?.toString() ?? '';
    return 'source_${sourceUrl}_$vodId';
  }

  String _storageKeyForCurrentUser() {
    return _storageKeyForUserId(_currentUserId);
  }

  String _storageKeyForUserId(String? userId) {
    final suffix = userId?.isNotEmpty == true ? userId! : 'guest';
    return '${historyKey}_$suffix';
  }

  Map<String, dynamic> _getHistoryMapByStorageKey(String storageKey) {
    final data =
        _visibleHistory[storageKey] ?? _storage.read<dynamic>(storageKey);
    if (data is Map) {
      return _normalizeHistoryMap(Map<String, dynamic>.from(data));
    }
    return {};
  }

  Future<void> _writeHistoryMapForUser(
    String? userId,
    Map<String, dynamic> historyMap,
  ) => _writeHistoryMapForStorageKey(_storageKeyForUserId(userId), historyMap);

  Future<void> _writeHistoryMapForStorageKey(
    String storageKey,
    Map<String, dynamic> historyMap,
  ) {
    final storage = _storage;
    _durableHistory.putIfAbsent(
      storageKey,
      () => storage.read<dynamic>(storageKey),
    );
    final writeRevision = (_writeRevisions[storageKey] ?? 0) + 1;
    _writeRevisions[storageKey] = writeRevision;
    // 保留旧 void API 的同步可读语义。服务读取最新快照，磁盘按快照顺序写入；
    // 排队中的旧保存不覆盖随后的删除/新进度，失败只回退到真正完成的快照。
    _visibleHistory[storageKey] = historyMap;
    storage.writeInMemory(storageKey, historyMap);
    revision.value++;
    final written = _localWriteQueue.then((_) async {
      try {
        await _flushStorage(storage, storageKey, historyMap);
        _durableHistory[storageKey] = historyMap;
      } catch (_) {
        if (_writeRevisions[storageKey] == writeRevision) {
          final durable = _durableHistory[storageKey];
          _visibleHistory[storageKey] = durable is Map
              ? Map<String, dynamic>.from(durable)
              : <String, dynamic>{};
          revision.value++;
        }
        rethrow;
      } finally {
        storage.writeInMemory(storageKey, _visibleHistory[storageKey]);
      }
    });
    _lastLocalWrite = written;
    _localWriteQueue = written.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return written;
  }

  void _observeLocalWrite(Future<void> written) {
    unawaited(
      written.catchError((Object error) {
        logger.w('保存本地观看记录失败: ${error.runtimeType}');
      }),
    );
  }

  Future<void> _flushStorage(
    GetStorage storage,
    String storageKey,
    Map<String, dynamic> snapshot,
  ) async {
    final completed = Completer<void>();
    void failed(Object error, StackTrace stack) {
      if (!completed.isCompleted) {
        completed.completeError(error, stack);
      } else {
        logger.w('保存观看记录备份失败: ${error.runtimeType}');
      }
    }

    // GetStorage 2.1.1 未返回真实 flush Future；以队列屏障确认主文件完成，
    // 并在本次写入所属 Zone 接收异步失败，不能把内存更新当成落盘成功。
    runZonedGuarded(() async {
      try {
        await storage.write(storageKey, snapshot);
        await storage.queue.add(() async {});
        if (!completed.isCompleted) completed.complete();
      } catch (error, stack) {
        failed(error, stack);
      }
    }, failed);
    await completed.future;
  }

  bool _identityMatches(String userId, int identityRevision) {
    refreshResumeIdentity();
    return _isLoggedIn &&
        _currentUserId == userId &&
        _identityRevision == identityRevision;
  }

  Map<String, dynamic> _normalizeHistoryMap(Map<String, dynamic> historyMap) {
    final normalized = <String, dynamic>{};
    historyMap.forEach((key, value) {
      if (value is! Map) return;
      final entity = MovieDetailEntity.fromJson(
        Map<String, dynamic>.from(value),
      );
      normalized[buildContentKey(entity)] = entity.toJson();
    });
    return normalized;
  }

  Map<String, dynamic> _mergeHistoryMaps(
    Map<String, dynamic> primary,
    Map<String, dynamic> secondary,
  ) {
    final merged = <String, dynamic>{};

    void putAll(Map<String, dynamic> source) {
      source.forEach((key, value) {
        if (value is! Map) return;
        final incoming = MovieDetailEntity.fromJson(
          Map<String, dynamic>.from(value),
        );
        final existingValue = merged[key];
        if (existingValue is! Map) {
          merged[key] = incoming.toJson();
          return;
        }

        final existing = MovieDetailEntity.fromJson(
          Map<String, dynamic>.from(existingValue),
        );
        merged[key] = _pickNewerEntity(existing, incoming).toJson();
      });
    }

    putAll(primary);
    putAll(secondary);

    final list =
        merged.values
            .whereType<Map>()
            .map(
              (item) =>
                  MovieDetailEntity.fromJson(Map<String, dynamic>.from(item)),
            )
            .toList()
          ..sort((a, b) => b.historyTime.compareTo(a.historyTime));

    if (list.length > maxCount) {
      list.removeRange(maxCount, list.length);
    }

    return {
      for (final entity in list) buildContentKey(entity): entity.toJson(),
    };
  }

  MovieDetailEntity _pickNewerEntity(
    MovieDetailEntity current,
    MovieDetailEntity incoming,
  ) {
    if (incoming.historyTime > current.historyTime) {
      return incoming;
    }
    if (incoming.historyTime < current.historyTime) {
      return current;
    }
    if (incoming.historyPosition >= current.historyPosition) {
      return incoming;
    }
    return current;
  }

  MovieDetailEntity _entityFromRemoteRow(Map<String, dynamic> row) {
    final snapshotRaw = row['snapshot'];
    final snapshot = snapshotRaw is Map
        ? Map<String, dynamic>.from(snapshotRaw)
        : <String, dynamic>{};
    final entity = MovieDetailEntity.fromJson(snapshot);
    entity.historyTime = (row['history_time'] as num?)?.toInt() ?? 0;
    entity.historyPlayIndex = (row['episode_index'] as num?)?.toInt() ?? 0;
    entity.historyPosition = (row['position_seconds'] as num?)?.toInt() ?? 0;
    entity.historyDuration = (row['duration_seconds'] as num?)?.toInt() ?? 0;
    entity.isShortDrama = (row['is_short_drama'] ?? false) as bool;
    entity.shortDramaSourceCode =
        row['short_drama_source_code']?.toString() ??
        entity.shortDramaSourceCode;
    entity.sourceName = row['source_name']?.toString() ?? entity.sourceName;
    entity.sourceUrl = row['source_url']?.toString() ?? entity.sourceUrl;
    entity.jxUrl = row['jx_url']?.toString() ?? entity.jxUrl;
    if ((entity.vodPic ?? '').isEmpty) {
      entity.vodPic = row['vod_pic']?.toString();
    }
    if ((entity.vodName ?? '').isEmpty) {
      entity.vodName = row['vod_name']?.toString();
    }
    return entity;
  }

  Future<void> _pushLocalMapToRemote(
    Map<String, dynamic> historyMap,
    String userId,
    bool Function() isCurrent,
  ) async {
    for (final value in historyMap.values) {
      if (value is! Map) continue;
      final entity = MovieDetailEntity.fromJson(
        Map<String, dynamic>.from(value),
      );
      if (!isCurrent()) return;
      await _upsertRemoteRecord(entity, expectedUserId: userId);
    }
  }

  Future<void> _upsertRemoteRecord(
    MovieDetailEntity entity, {
    String? expectedUserId,
  }) async {
    if (!_isLoggedIn ||
        _currentUserId == null ||
        (expectedUserId != null && _currentUserId != expectedUserId)) {
      return;
    }

    try {
      final userId = _currentUserId!;
      final episodes = entity.getEpisodeList();
      final safeIndex = entity.historyPlayIndex < 0
          ? 0
          : entity.historyPlayIndex >= episodes.length
          ? episodes.isEmpty
                ? 0
                : episodes.length - 1
          : entity.historyPlayIndex;
      final episodeName = episodes.isNotEmpty ? episodes[safeIndex].name : '';
      final payload = {
        'user_id': userId,
        'content_key': buildContentKey(entity),
        'vod_id': entity.vodId?.toString(),
        'vod_name': entity.vodName,
        'vod_pic': entity.vodPic,
        'source_name': entity.sourceName,
        'source_url': entity.isShortDrama ? '' : entity.sourceUrl,
        'jx_url': entity.isShortDrama ? '' : entity.jxUrl,
        'short_drama_source_code': entity.shortDramaSourceCode,
        'episode_index': safeIndex,
        'episode_name': episodeName,
        'position_seconds': entity.historyPosition,
        'duration_seconds': entity.historyDuration,
        'history_time': entity.historyTime,
        'is_short_drama': entity.isShortDrama,
        'is_completed':
            entity.historyDuration > 0 &&
            entity.historyPosition >= entity.historyDuration,
        'snapshot': _snapshotJson(entity),
      };

      await _remoteClient
          .from(_remoteTable)
          .upsert(payload, onConflict: 'user_id,content_key');
    } catch (e) {
      logger.w('上报云端观看记录失败: ${e.runtimeType}');
    }
  }

  Map<String, dynamic> _snapshotJson(MovieDetailEntity entity) {
    if (!entity.isShortDrama) return entity.toJson();
    return (MovieDetailEntity.fromJson(entity.toJson())
          ..sourceUrl = ''
          ..jxUrl = '')
        .toJson();
  }

  Future<void> _deleteRemoteRecord({
    required String contentKey,
    String? expectedUserId,
  }) async {
    if (!_isLoggedIn ||
        _currentUserId == null ||
        (expectedUserId != null && _currentUserId != expectedUserId)) {
      return;
    }

    try {
      final userId = _currentUserId!;
      await _remoteClient
          .from(_remoteTable)
          .delete()
          .eq('user_id', userId)
          .eq('content_key', contentKey);
    } catch (e) {
      logger.w('删除云端观看记录失败: ${e.runtimeType}');
    }
  }

  String _normalizeToken(String value) {
    return value.trimAll().toLowerCase().replaceAll(RegExp(r'\s+'), '');
  }
}
