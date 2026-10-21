import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import 'resume_card_bridge.dart';

class ResumeCardTarget {
  const ResumeCardTarget({
    required this.kind,
    required this.contentId,
    required this.record,
    this.extra = const {},
  });
  final String kind, contentId;
  final Object record;
  final Map<String, dynamic> extra;
}

class ResumeCardSnapshot {
  const ResumeCardSnapshot({
    required this.kind,
    required this.contentId,
    required this.partition,
    required this.recordRevision,
    required this.payload,
    required this.isValid,
    this.extra = const {},
    this.persist,
  });
  final String kind, contentId, partition;
  final int recordRevision;
  final Map<String, Object?> payload, extra;
  final bool Function() isValid;
  final Future<bool> Function(Map<String, dynamic>)? persist;
}

class ResumeCardSource {
  const ResumeCardSource({
    required this.kind,
    required this.identity,
    required this.enabled,
    required this.revision,
    required this.resolve,
    this.legacyIndex,
  });
  final String kind;
  final String Function() identity;
  final bool Function() enabled;
  final RxInt revision;
  final ResumeCardTarget? Function(Map<String, dynamic>) resolve;
  final Map<String, dynamic>? Function()? legacyIndex;
}

abstract interface class ResumeCardIndexStore {
  Map<String, dynamic>? read();
  Future<bool> write(Map<String, dynamic> entry);
  Future<void> clear();
  bool get migrated;
  Future<void> markMigrated();
}

class MemoryResumeCardIndexStore implements ResumeCardIndexStore {
  Map<String, dynamic>? _entry;
  @override
  bool migrated = false;
  @override
  Map<String, dynamic>? read() => _entry == null ? null : Map.from(_entry!);
  @override
  Future<bool> write(Map<String, dynamic> entry) async {
    _entry = Map.from(entry);
    return true;
  }

  @override
  Future<void> clear() async {
    _entry = null;
  }

  @override
  Future<void> markMigrated() async {
    migrated = true;
  }
}

class StorageResumeCardIndexStore implements ResumeCardIndexStore {
  StorageResumeCardIndexStore(this.storage);
  final GetStorage storage;
  static const key = 'playback_resume_card_v2';
  static const _migrationKey = 'playback_resume_card_migrated_v2';
  Future<void> _writes = Future.value();
  String? _pendingKey;
  Object? _pendingPrevious;

  Object? _committedValue(String storageKey) => _pendingKey == storageKey
      ? _pendingPrevious
      : storage.read<Object?>(storageKey);

  @override
  bool get migrated => _committedValue(_migrationKey) == true;
  @override
  Map<String, dynamic>? read() {
    final raw = _committedValue(key);
    return raw is Map && raw['schemaVersion'] == 2
        ? Map<String, dynamic>.from(raw)
        : null;
  }

  Future<void> _serialize(Future<void> Function() action) {
    final next = _writes.then((_) => action());
    // 一次磁盘失败不阻塞下一次用户操作；调用方仍收到本次失败。
    _writes = next.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return next;
  }

  @override
  Future<bool> write(Map<String, dynamic> entry) async {
    final snapshot = {...entry, 'schemaVersion': 2};
    try {
      await _serialize(() => _commit(key, snapshot));
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> clear() => _serialize(() async {
    if (storage.hasData(key)) await _commit(key, null, remove: true);
  });

  @override
  Future<void> markMigrated() => _serialize(() async {
    if (!migrated) await _commit(_migrationKey, true);
  });

  Future<void> _commit(
    String storageKey,
    Object? value, {
    bool remove = false,
  }) async {
    final completed = Completer<void>();
    final existed = storage.listenable.value.containsKey(storageKey);
    final previous = storage.read<Object?>(storageKey);
    _pendingKey = storageKey;
    _pendingPrevious = previous;
    void finish() {
      _pendingKey = null;
      _pendingPrevious = null;
    }

    void restore() {
      storage.writeInMemory(storageKey, previous);
      if (!existed) storage.listenable.value.remove(storageKey);
    }

    void failed(Object error, StackTrace stack) {
      if (!completed.isCompleted) {
        restore();
        finish();
        completed.completeError(error, stack);
      } else {
        // 主文件已经提交，不能因异步备份失败回滚已生效的新值。
        debugPrint('续播卡片本地备份保存失败：${error.runtimeType}');
      }
    }

    // GetStorage 2.1.1 的 save/write Future 不等待真实 flush；
    // Zone 接收本次主文件错误，队列屏障确认落盘，失败恢复原内存值。
    runZonedGuarded(() async {
      try {
        storage.writeInMemory(storageKey, value);
        if (remove) storage.listenable.value.remove(storageKey);
        await storage.save();
        await storage.queue.add(() async {});
        if (!completed.isCompleted) {
          finish();
          completed.complete();
        }
      } catch (error, stack) {
        failed(error, stack);
      }
    }, failed);
    await completed.future;
  }
}

/// 系统卡片只有一个所有者；内容、身份和播放器仍由各模块持有。
class PlaybackResumeCardService extends GetxService
    with WidgetsBindingObserver {
  PlaybackResumeCardService({
    required ShortplayResumeCardBridge bridge,
    required this.store,
    required List<ResumeCardSource> sources,
    required this.navigate,
    DateTime Function()? now,
    String Function()? tokenFactory,
    Future<bool> Function()? requestPermission,
    this.onNotice,
  }) : _bridge = bridge,
       _sources = {for (final source in sources) source.kind: source},
       _now = now ?? DateTime.now,
       _tokenFactory = tokenFactory ?? _randomToken,
       _requestPermission = requestPermission ?? bridge.requestPermission;
  final ShortplayResumeCardBridge _bridge;
  final ResumeCardIndexStore store;
  final Map<String, ResumeCardSource> _sources;
  final Future<void> Function(ResumeCardTarget, bool Function()) navigate;
  final DateTime Function() _now;
  final String Function() _tokenFactory;
  final Future<bool> Function() _requestPermission;
  final void Function(String)? onNotice;
  final notice = ''.obs;
  final _workers = <Worker>[];
  final _identities = <String, String>{};
  StreamSubscription<void>? _clickSubscription;
  Future<void> _operations = Future.value(), _clickOperations = Future.value();
  Object? _owner;
  String? _ownerKind, _contentId;
  Future<void> Function(ResumeCardTarget)? _resume;
  Map<String, dynamic>? _entry, _previousEntry;
  Map<String, Object?>? _payload;
  bool Function()? _entryValidity, _previousValidity;
  String? _pendingToken;
  final _consumed = <String>{};
  bool _closed = false, _initialized = false, _ready = false;
  bool _background = false,
      _resumed = true,
      _prepared = false,
      _shown = false,
      _permissionAttempted = false;
  int _revision = 0, _resumeRevision = 0;
  bool _storageReady = true;
  bool owns(Object owner) => identical(_owner, owner);
  static String _randomToken() {
    final r = Random.secure();
    return List.generate(
      24,
      (_) => r.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
  }

  Future<void> initialize() async {
    if (_initialized || _closed) return;
    _initialized = true;
    final state = WidgetsBinding.instance.lifecycleState;
    _resumed = state == null || state == AppLifecycleState.resumed;
    _background =
        state == AppLifecycleState.paused || state == AppLifecycleState.hidden;
    WidgetsBinding.instance.addObserver(this);
    for (final source in _sources.values) {
      _identities[source.kind] = source.identity();
      _workers.add(ever(source.revision, (_) => _checkSources()));
    }
    try {
      if (!store.migrated) {
        if (store.read() == null) {
          for (final source in _sources.values) {
            final old = source.legacyIndex?.call();
            if (old == null) continue;
            final entry = {
              ...old,
              'kind': source.kind,
              'contentId': old['seriesId'],
            };
            if (_resolve(entry) != null) {
              if (!await store.write(entry)) throw StateError('续播索引迁移失败');
              break;
            }
          }
        }
        await store.markMigrated();
      }
    } catch (_) {
      _storageReady = false;
      _notice('继续观看卡片暂不可用');
    }
    _clickSubscription = _bridge.clicks.listen((_) => _queueClick());
    await _queueClick();
    if (_resumed) await _schedule(_bridge.dismiss);
  }

  void setNavigationReady([bool ready = true]) {
    if (_closed) return;
    _ready = ready;
    if (ready) _queueClick();
  }

  void attach(
    Object owner, {
    required String kind,
    required Future<void> Function(ResumeCardTarget) resume,
  }) {
    if (_closed) return;
    if (!identical(_owner, owner)) {
      _resumeRevision++;
      if (_owner != null || store.read() != null || _previousEntry != null) {
        unawaited(invalidate());
      }
    }
    _owner = owner;
    _ownerKind = kind;
    _resume = resume;
  }

  Future<void> detach(Object owner, {bool preserveResumeIntent = false}) async {
    if (!identical(_owner, owner)) return;
    _owner = null;
    _ownerKind = null;
    _resume = null;
    await invalidate(cancelResume: !preserveResumeIntent);
  }

  Future<void> _schedule(Future<void> Function() action) {
    final pending = _operations.then((_) async {
      if (_closed) return;
      try {
        await action();
      } catch (_) {
        _notice('继续观看卡片暂不可用');
      }
    });
    _operations = pending;
    return pending;
  }

  void _notice(String value) {
    notice.value = value;
    try {
      onNotice?.call(value);
    } catch (_) {
      // 初始化时 UI 可能尚未挂载，提示失败不能阻断应用启动。
    }
  }

  Future<void> flush() async {
    while (true) {
      final a = _operations, b = _clickOperations;
      await a;
      await b;
      if (identical(a, _operations) && identical(b, _clickOperations)) return;
    }
  }

  Future<void> _queueClick() {
    final next = _clickOperations.then((_) async {
      if (_closed) return;
      try {
        await _drainClick();
      } catch (_) {
        _notice('继续观看恢复失败，请在 App 内重试');
      }
    });
    _clickOperations = next;
    return next;
  }

  bool _current(Object owner, int revision) =>
      !_closed && identical(_owner, owner) && revision == _revision;
  Future<void> update(Object owner, ResumeCardSnapshot snapshot) {
    final revision = _revision;
    return _schedule(() async {
      final source = _sources[snapshot.kind];
      bool valid() =>
          _storageReady &&
          _current(owner, revision) &&
          _ownerKind == snapshot.kind &&
          source != null &&
          source.enabled() &&
          source.identity() == snapshot.partition &&
          snapshot.isValid();
      if (!valid()) return;
      final existing =
          _entry?['kind'] == snapshot.kind &&
              _entry?['contentId'] == snapshot.contentId &&
              (_entry?['expiresAtMs'] as int? ?? 0) >
                  _now().millisecondsSinceEpoch
          ? _entry
          : null;
      final token = existing?['token'] as String? ?? _tokenFactory();
      final expiry =
          existing?['expiresAtMs'] as int? ??
          _now().add(const Duration(hours: 8)).millisecondsSinceEpoch;
      final entry = <String, dynamic>{
        ...snapshot.extra,
        'kind': snapshot.kind,
        'contentId': snapshot.contentId,
        'partition': snapshot.partition,
        'recordUpdatedAtMs': snapshot.recordRevision,
        'token': token,
        'expiresAtMs': expiry,
      };
      if (snapshot.persist != null && !await snapshot.persist!(entry)) return;
      if (!valid() || !await store.write(entry)) return;
      if (!valid()) {
        await store.clear();
        return;
      }
      _entry = entry;
      _entryValidity = snapshot.isValid;
      _contentId = snapshot.contentId;
      _payload = {...snapshot.payload, 'token': token, 'expiresAtMs': expiry};
      if (_background) return;
      if (!_permissionAttempted) {
        _permissionAttempted = true;
        if (!await _requestPermission() || !valid()) return;
      }
      if (!await _bridge.available() || !valid() || _background || !_resumed) {
        return;
      }
      _prepared = await _bridge.prepare(_payload!);
      if (!valid()) await _bridge.invalidate();
    });
  }

  Future<void> show(Object owner) => _schedule(() async {
    if (!identical(_owner, owner) ||
        !_background ||
        !_prepared ||
        _shown ||
        _payload == null ||
        _entryValidity?.call() == false ||
        _resolve(_entry) == null) {
      return;
    }
    _shown = await _bridge.show(_payload!);
  });
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_closed) return;
    _resumed = state == AppLifecycleState.resumed;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _background = true;
    } else if (_resumed) {
      final wasBackground = _background;
      _background = false;
      if (wasBackground) {
        _previousEntry = _entry;
        _previousValidity = _entryValidity;
        _entry = null;
        _entryValidity = null;
        _payload = null;
        _prepared = _shown = false;
        _revision++;
        _queueClick();
        _schedule(_bridge.dismiss);
      } else {
        _queueClick();
      }
    }
  }

  ResumeCardTarget? _resolve(Map<String, dynamic>? entry) {
    if (entry == null) return null;
    final source = _sources[entry['kind']], expiry = entry['expiresAtMs'];
    final token = entry['token'], id = entry['contentId'];
    if (!_storageReady ||
        token is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(token) ||
        id is! String ||
        id.isEmpty) {
      return null;
    }
    if (source == null ||
        !source.enabled() ||
        entry['partition'] != source.identity() ||
        expiry is! int ||
        expiry <= _now().millisecondsSinceEpoch ||
        expiry > _now().add(const Duration(hours: 8)).millisecondsSinceEpoch) {
      return null;
    }
    return source.resolve(entry);
  }

  void _checkSources() {
    if (_closed) return;
    bool identityChanged = false;
    for (final source in _sources.values) {
      final current = source.identity();
      identityChanged |= _identities[source.kind] != current;
      _identities[source.kind] = current;
    }
    final entry = _entry ?? _previousEntry ?? store.read();
    final validity = _entry != null ? _entryValidity : _previousValidity;
    if (identityChanged ||
        entry != null &&
            (_resolve(entry) == null || validity?.call() == false)) {
      if (entry != null) _notice('继续观看记录已失效');
      unawaited(invalidate());
    }
  }

  Future<void> invalidate({bool cancelResume = true}) {
    _revision++;
    if (cancelResume) _resumeRevision++;
    // 先撤销进程内消费资格，磁盘/原生队列清理可以稍后完成。
    for (final entry in [_entry, _previousEntry, store.read()]) {
      final token = entry?['token'];
      if (token is String) _consumed.add(token);
    }
    while (_consumed.length > 32) {
      _consumed.remove(_consumed.first);
    }
    _entry = _previousEntry = null;
    _entryValidity = _previousValidity = null;
    _payload = null;
    _contentId = null;
    _pendingToken = null;
    _prepared = _shown = false;
    return _schedule(() async {
      try {
        await store.clear();
      } finally {
        await _bridge.invalidate();
      }
    });
  }

  Future<void> _drainClick() async {
    final incoming = await _bridge.takePendingClick();
    if (incoming != null) _pendingToken = incoming;
    if (!_ready || !_resumed || _pendingToken == null) return;
    final token = _pendingToken!;
    _pendingToken = null;
    if (_consumed.contains(token)) return;
    _consumed.add(token);
    if (_consumed.length > 32) _consumed.remove(_consumed.first);
    var entry = store.read();
    if (entry?['token'] != token &&
        _previousEntry?['token'] == token &&
        _previousValidity?.call() != false) {
      entry = _previousEntry;
    }
    final target = entry?['token'] == token ? _resolve(entry) : null;
    if (target == null) {
      _notice('继续观看记录已失效');
      await _schedule(_bridge.dismiss);
      return;
    }
    _previousEntry = entry;
    _previousValidity = _entryValidity ?? _previousValidity;
    _entry = null;
    _entryValidity = null;
    _payload = null;
    _prepared = _shown = false;
    _revision++;
    final resumeRevision = ++_resumeRevision;
    bool isCurrent() =>
        !_closed &&
        _ready &&
        _resumed &&
        resumeRevision == _resumeRevision &&
        _resolve(entry) != null;
    await _schedule(_bridge.dismiss);
    if (!isCurrent()) return;
    if (_owner != null &&
        _ownerKind == target.kind &&
        _contentId == target.contentId &&
        _resume != null) {
      await _resume!(target);
    } else {
      await navigate(target, isCurrent);
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _revision++;
    WidgetsBinding.instance.removeObserver(this);
    for (final worker in _workers) {
      worker.dispose();
    }
    await _clickSubscription?.cancel();
    await _operations;
    await _clickOperations;
    if (_bridge is MethodChannelShortplayResumeCard) await _bridge.close();
  }

  @override
  void onClose() {
    unawaited(close());
    super.onClose();
  }
}
