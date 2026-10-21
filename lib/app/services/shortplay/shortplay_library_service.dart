import 'dart:async';
import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';
import '../../../app_session.dart';
import '../../data/shortplay/shortplay_playback_record.dart';

class ShortplayWatchSession {
  const ShortplayWatchSession._(
    this.partition,
    this.seriesId,
    this.identityRevision,
    this.policyRevision,
    this.clearRevision,
    this.recordRevision,
  );
  final String partition, seriesId;
  final int identityRevision, policyRevision, clearRevision, recordRevision;
}

/// 使用已初始化的主存储，独立版本化 key；不写入总历史或云端。
class ShortplayLibraryService extends GetxService {
  ShortplayLibraryService({
    required GetStorage storage,
    required String? Function() identity,
    required bool Function() historyEnabled,
    Stream<void>? identityChanges,
    Stream<bool>? historyChanges,
  }) : _storage = storage,
       _identity = identity,
       _enabled = historyEnabled,
       _identityChanges = identityChanges,
       _historyChanges = historyChanges {
    refreshIdentity();
  }
  static void register() {
    if (Get.isRegistered<ShortplayLibraryService>()) return;
    Get.put(
      ShortplayLibraryService(
        storage: app.storage,
        identity: () => app.supabase.client.auth.currentUser?.id,
        historyEnabled: () => app.isOpenHistory.value,
        identityChanges: app.supabase.client.auth.onAuthStateChange.map<void>(
          (_) {},
        ),
        historyChanges: app.isOpenHistory.stream,
      ),
      permanent: true,
    );
  }

  final GetStorage _storage;
  final String? Function() _identity;
  final bool Function() _enabled;
  final Stream<void>? _identityChanges;
  final Stream<bool>? _historyChanges;
  StreamSubscription<void>? _authSubscription;
  StreamSubscription<bool>? _policySubscription;
  final revision = 0.obs;
  final error = ''.obs;
  Future<void> _writes = Future.value();
  final _clearRevisions = <String, int>{},
      _recordRevisions = <String, int>{},
      _searchRevisions = <String, int>{};
  String _lastPartition = '';
  bool _lastEnabled = true, _closed = false;
  int _identityRevision = 0, _policyRevision = 0;
  int _resumeCardRevision = 0;
  int _pendingResumeSaves = 0;
  bool _resumeCardReadable = true;
  String get _partition {
    final id = _identity()?.trim() ?? '';
    return 'shortplay_local_v1_${id.isEmpty ? 'guest' : sha256.convert(utf8.encode(id))}';
  }

  static const _mobilePrewarmKey = 'shortplay_mobile_prewarm_v1';
  bool get mobilePrewarmEnabled {
    final raw = _storage.read(_mobilePrewarmKey);
    return raw is Map && raw['enabled'] == true;
  }

  Future<void> saveMobilePrewarm(bool value) =>
      _enqueue(() => _write(_mobilePrewarmKey, {'enabled': value}));

  static const _speedKey = 'shortplay_speed_v1';
  static const _danmakuKey = 'shortplay_danmaku_v1';
  bool get danmakuEnabled {
    final raw = _storage.read(_danmakuKey);
    return raw is Map && raw['enabled'] is bool ? raw['enabled'] as bool : true;
  }

  Future<void> saveDanmakuEnabled(bool value) =>
      _enqueue(() => _write(_danmakuKey, {'enabled': value}));
  static const speeds = [.5, .75, 1.0, 1.25, 1.5, 2.0];
  double get playbackSpeed {
    final raw = _storage.read(_speedKey);
    final value = raw is Map ? raw['speed'] : null;
    return value is num && speeds.contains(value.toDouble())
        ? value.toDouble()
        : 1;
  }

  Future<void> savePlaybackSpeed(double value) {
    if (!speeds.contains(value)) throw ArgumentError.value(value, 'speed');
    return _enqueue(() => _write(_speedKey, {'speed': value}));
  }

  bool get historyEnabled => _enabled();
  int get identityVersion => _identityRevision;
  String get resumeIdentityKey => _partition;

  static const _resumeCardKey = 'shortplay_resume_card_v1';

  /// 卡片只引用已有历史，不持有第二份播放进度或临时播放地址。
  Map<String, dynamic>? get resumeCardIndex {
    refreshIdentity();
    if (_closed || !_enabled() || !_resumeCardReadable) return null;
    final raw = _storage.read(_resumeCardKey);
    if (raw is! Map ||
        raw['schemaVersion'] != 1 ||
        raw['partition'] != _partition ||
        !_validResumeIndex(raw)) {
      return null;
    }
    final record = resumeRecord(raw['seriesId'] as String);
    if (record == null ||
        record.updatedAtMs < (raw['recordUpdatedAtMs'] as int)) {
      return null;
    }
    return Map<String, dynamic>.unmodifiable(raw);
  }

  bool _validResumeIndex(Map raw) =>
      raw['token'] is String &&
      (raw['token'] as String).isNotEmpty &&
      raw['seriesId'] is String &&
      (raw['seriesId'] as String).isNotEmpty &&
      raw['recordUpdatedAtMs'] is int &&
      (raw['recordUpdatedAtMs'] as int) >= 0 &&
      raw['expiresAtMs'] is int &&
      (raw['expiresAtMs'] as int) > 0 &&
      raw['offlineOnly'] is bool &&
      (raw['cachedDefinition'] == null || raw['cachedDefinition'] is String);

  bool isWatchSessionValid(ShortplayWatchSession session) {
    refreshIdentity();
    return _valid(session);
  }

  Future<bool> saveResumeCardIndex(
    ShortplayWatchSession session,
    Map<String, dynamic> index,
  ) async {
    refreshIdentity();
    final generation = _resumeCardRevision;
    // 限制独立索引的持久化字段，避免调用方把临时 URL 或身份信息落盘。
    final value = <String, dynamic>{
      for (final key in const [
        'token',
        'seriesId',
        'recordUpdatedAtMs',
        'expiresAtMs',
        'offlineOnly',
        'cachedDefinition',
      ])
        key: index[key],
      'schemaVersion': 1,
      'partition': session.partition,
    };
    var saved = false;
    _pendingResumeSaves++;
    try {
      await _enqueue(() async {
        refreshIdentity();
        if (generation != _resumeCardRevision ||
            !_valid(session) ||
            !_validResumeIndex(value) ||
            value['seriesId'] != session.seriesId) {
          return;
        }
        final record = resumeRecord(session.seriesId);
        if (record == null ||
            record.updatedAtMs != value['recordUpdatedAtMs']) {
          return;
        }
        await _write(_resumeCardKey, value);
        refreshIdentity();
        if (generation != _resumeCardRevision || !_valid(session)) return;
        _resumeCardReadable = true;
        saved = true;
      });
    } finally {
      _pendingResumeSaves--;
    }
    return saved;
  }

  Future<void> clearResumeCardIndex() {
    _resumeCardRevision++;
    _resumeCardReadable = false;
    final raw = _storage.read(_resumeCardKey);
    // 没有索引或在途保存时只更新内存门禁，身份刷新不引入额外磁盘任务。
    if (_pendingResumeSaves == 0 &&
        (raw == null || (raw is Map && raw.isEmpty))) {
      return Future.value();
    }
    return _enqueue(() => _write(_resumeCardKey, <String, dynamic>{}));
  }

  void _invalidateResumeCard() {
    // 生命周期回调不能等待磁盘；内存门禁先失效，清理仍沿用持久化队列。
    unawaited(clearResumeCardIndex().catchError((Object _) {}));
  }

  @override
  void onInit() {
    super.onInit();
    _authSubscription = _identityChanges?.listen((_) => refreshIdentity());
    _policySubscription = _historyChanges?.listen((_) => refreshIdentity());
  }

  void refreshIdentity() {
    if (_closed) return;
    final partition = _partition, enabled = _enabled();
    var changed = false;
    var invalidateResume = false;
    if (partition != _lastPartition) {
      invalidateResume = _lastPartition.isNotEmpty;
      _lastPartition = partition;
      _identityRevision++;
      changed = true;
    }
    if (enabled != _lastEnabled) {
      invalidateResume = true;
      _lastEnabled = enabled;
      _policyRevision++;
      changed = true;
    }
    if (invalidateResume) _invalidateResumeCard();
    if (changed) revision.value++;
  }

  Map<String, dynamic> _read(String partition) {
    final raw = _storage.read(partition);
    if (raw == null) {
      return {
        'schemaVersion': 1,
        'search': <String>[],
        'records': <String, dynamic>{},
      };
    }
    if (raw is! Map ||
        raw['schemaVersion'] != 1 ||
        raw['search'] is! List ||
        raw['records'] is! Map) {
      throw const FormatException('短剧本地数据无法读取，原数据已保留');
    }
    return Map<String, dynamic>.from(raw);
  }

  List<String> get searchHistory => List.unmodifiable(
    (_read(_partition)['search'] as List).whereType<String>().take(20),
  );
  List<ShortplayPlaybackRecord> get records {
    final result = <ShortplayPlaybackRecord>[];
    for (final raw in (_read(_partition)['records'] as Map).values) {
      if (raw is! Map) continue;
      try {
        result.add(
          ShortplayPlaybackRecord.fromJson(Map<String, dynamic>.from(raw)),
        );
      } on FormatException {
        /* 个别记录无效不阻断其他有效记录。 */
      }
    }
    result.sort((a, b) => b.updatedAtMs.compareTo(a.updatedAtMs));
    return List.unmodifiable(result);
  }

  ShortplayPlaybackRecord? resumeRecord(String id) => historyEnabled
      ? records.where((r) => r.series.id == id).firstOrNull
      : null;
  ShortplayWatchSession beginWatching(String seriesId) {
    refreshIdentity();
    final p = _partition;
    return ShortplayWatchSession._(
      p,
      seriesId,
      _identityRevision,
      _policyRevision,
      _clearRevisions[p] ?? 0,
      _recordRevisions['$p|$seriesId'] ?? 0,
    );
  }

  bool _valid(ShortplayWatchSession s) =>
      !_closed &&
      _enabled() &&
      s.partition == _partition &&
      s.identityRevision == _identityRevision &&
      s.policyRevision == _policyRevision &&
      s.clearRevision == (_clearRevisions[s.partition] ?? 0) &&
      s.recordRevision ==
          (_recordRevisions['${s.partition}|${s.seriesId}'] ?? 0);
  Future<void> _enqueue(Future<void> Function() operation) {
    final next = _writes.then((_) async {
      if (_closed) return;
      try {
        await operation();
        error.value = '';
        revision.value++;
      } catch (_) {
        error.value = '短剧本地数据保存失败，请重试';
        rethrow;
      }
    });
    _writes = next.then<void>((_) {}, onError: (Object e, StackTrace s) {});
    return next;
  }

  Future<void> _write(String partition, Map<String, dynamic> data) async {
    final completed = Completer<void>();
    final previous = _storage.read(partition);
    void failed(Object error, StackTrace stack) {
      if (!completed.isCompleted) {
        _storage.writeInMemory(partition, previous);
        completed.completeError(error, stack);
      } else if (!_closed) {
        this.error.value = '短剧本地备份保存失败，请重试';
      }
    }

    // GetStorage 2.1.1 丢弃实际 flush Future。边界仅接收本次写入创建的
    // 异步错误；队列屏障确认主文件结束，失败回滚内存而不报告成功。
    runZonedGuarded(() async {
      try {
        await _storage.write(partition, data);
        await _storage.queue.add(() async {});
        if (!completed.isCompleted) completed.complete();
      } catch (error, stack) {
        failed(error, stack);
      }
    }, failed);
    await completed.future;
  }

  Future<void> addSearch(String keyword) {
    final key = keyword.trim();
    if (key.isEmpty) return Future.value();
    final p = _partition, version = _searchRevisions[_partition] ?? 0;
    return _enqueue(() async {
      if (version != (_searchRevisions[p] ?? 0)) return;
      final data = _read(p);
      data['search'] = [
        key,
        ...(data['search'] as List).whereType<String>().where((s) => s != key),
      ].take(20).toList();
      await _write(p, data);
    });
  }

  Future<void> removeSearch(String keyword) =>
      _changeSearch((s) => s.where((e) => e != keyword).toList());
  Future<void> clearSearchHistory() => _changeSearch((_) => []);
  Future<void> _changeSearch(List<String> Function(List<String>) change) {
    final p = _partition;
    _searchRevisions[p] = (_searchRevisions[p] ?? 0) + 1;
    return _enqueue(() async {
      final data = _read(p);
      data['search'] = change(
        (data['search'] as List).whereType<String>().toList(),
      );
      await _write(p, data);
    });
  }

  Future<void> saveProgress(
    ShortplayWatchSession session,
    ShortplayPlaybackRecord record,
  ) => _enqueue(() async {
    refreshIdentity();
    if (!_valid(session) || session.seriesId != record.series.id) return;
    final data = _read(session.partition);
    final values = Map<String, dynamic>.from(data['records'] as Map);
    values[record.series.id] = record.toJson();
    if (values.length > 1000) {
      final keys = values.keys.toList()
        ..sort(
          (a, b) => ((values[b] as Map)['updatedAtMs'] as int? ?? 0).compareTo(
            (values[a] as Map)['updatedAtMs'] as int? ?? 0,
          ),
        );
      values.removeWhere((k, _) => !keys.take(1000).contains(k));
    }
    data['records'] = values;
    await _write(session.partition, data);
  });
  Future<void> deleteRecord(String id) {
    final p = _partition, key = '$_partition|$id';
    _recordRevisions[key] = (_recordRevisions[key] ?? 0) + 1;
    final resume = _storage.read(_resumeCardKey);
    if (resume is Map && resume['partition'] == p && resume['seriesId'] == id) {
      _invalidateResumeCard();
    }
    return _enqueue(() async {
      final data = _read(p);
      data['records'] = Map<String, dynamic>.from(data['records'] as Map)
        ..remove(id);
      await _write(p, data);
    });
  }

  Future<void> clearRecords() {
    final p = _partition;
    _clearRevisions[p] = (_clearRevisions[p] ?? 0) + 1;
    _invalidateResumeCard();
    return _enqueue(() async {
      final data = _read(p);
      data['records'] = <String, dynamic>{};
      await _write(p, data);
    });
  }

  @override
  void onClose() {
    _closed = true;
    _authSubscription?.cancel().catchError((Object e) {});
    _policySubscription?.cancel().catchError((Object e) {});
    super.onClose();
  }
}
