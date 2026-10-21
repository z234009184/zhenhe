import 'dart:async';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import 'package:dio/dio.dart';
import '../../data/shortplay/shortplay_models.dart';

typedef ShortplayPrewarmResolve =
    Future<ShortplayMediaSource> Function(
      ShortplayEpisode episode,
      CancelToken cancel,
    );

class _Entry {
  _Entry(this.source, this.expires);
  final ShortplayMediaSource source;
  final DateTime expires;
  ShortplayMediaSource? warmed;
  bool header = false, data = false;
}

/// 路由持有的有界内存队列；串行预热数据，就绪后由路由决定是否准备下一集播放器。
class ShortplayPrewarmService {
  ShortplayPrewarmService({
    required ShortplayPrewarm native,
    required ShortplayPrewarmResolve resolve,
    DateTime Function()? now,
    this.preparePlayer,
    this.onPolicyBlocked,
  }) : _native = native,
       _resolve = resolve,
       _now = now ?? DateTime.now;
  final Future<void> Function(ShortplayEpisode, ShortplayMediaSource)?
  preparePlayer;
  final void Function()? onPolicyBlocked;
  final ShortplayPrewarm _native;
  final ShortplayPrewarmResolve _resolve;
  final DateTime Function() _now;
  static int _sequence = 0;
  static final _session = DateTime.now().microsecondsSinceEpoch;
  final _entries = <String, _Entry>{};
  final _attempts = <String>{};
  List<ShortplayEpisode> _episodes = const [];
  int _index = -1, _version = 0;
  bool _active = false, _mobile = false, _closed = false;
  bool Function(ShortplayEpisode) _cached = (_) => false;
  ShortplayNetwork _network = ShortplayNetwork.unknown;
  StreamSubscription<ShortplayNetwork>? _subscription;
  Future<void>? _running;
  CancelToken? _cancel;
  String? _request, _workingKey, _workingAttempt, _cancelSent;
  int hits = 0, parsedHits = 0;
  int get readyCount => _entries.length;
  bool get _allowed =>
      _network == ShortplayNetwork.wifi ||
      _network == ShortplayNetwork.cellular && _mobile;
  String _key(ShortplayEpisode e) => '${e.seriesId}:${e.videoId}';
  void start() {
    _subscription ??= _native.networks.listen(
      (network) {
        if (_closed || network == _network) return;
        _network = network;
        _version++;
        _attempts.clear();
        _cancelWork();
        if (!_allowed) {
          onPolicyBlocked?.call();
          unawaited(clear());
        } else {
          _pump();
        }
      },
      onError: (Object error) {
        _network = ShortplayNetwork.unknown;
        onPolicyBlocked?.call();
        unawaited(clear());
      },
    );
  }

  void update({
    required List<ShortplayEpisode> episodes,
    required int index,
    required bool active,
    required bool mobileAllowed,
    required bool Function(ShortplayEpisode) isCached,
  }) {
    if (_closed) return;
    final changed =
        index != _index ||
        episodes.length != _episodes.length ||
        (index >= 0 &&
            index < episodes.length &&
            index < _episodes.length &&
            _key(episodes[index]) != _key(_episodes[index]));
    _episodes = List.of(episodes);
    _index = index;
    _active = active;
    _mobile = mobileAllowed;
    _cached = isCached;
    if (changed) {
      _version++;
      _attempts.clear();
      _cancelWork();
    }
    if (!_allowed) {
      onPolicyBlocked?.call();
      unawaited(clear());
      return;
    }
    if (!active) {
      _cancelWork();
      return;
    }
    _prune();
    _pump();
  }

  void _prune() {
    final wanted = _targets().map((e) => _key(e)).toSet();
    _entries.removeWhere(
      (key, e) => !wanted.contains(key) || !_now().isBefore(e.expires),
    );
  }

  Iterable<ShortplayEpisode> _targets() sync* {
    if (_index < 0 || _index >= _episodes.length) return;
    final count = _network == ShortplayNetwork.wifi ? 2 : 1;
    for (var offset = 1; offset <= count; offset++) {
      final i = _index + offset;
      if (i < _episodes.length && !_cached(_episodes[i])) yield _episodes[i];
    }
  }

  void _cancelWork() {
    final token = _cancel;
    if (token != null && !token.isCancelled) {
      token.cancel();
      // 主动抢占可在恢复后重排；真实失败保留尝试标记，避免无限重试。
      if (_workingAttempt != null) _attempts.remove(_workingAttempt);
    }
    final id = _request;
    if (id != null && _cancelSent != id) {
      _cancelSent = id;
      unawaited(_native.cancel(id).catchError((Object e) {}));
    }
  }

  Future<void> clear() async {
    _version++;
    _entries.clear();
    _attempts.clear();
    _cancelWork();
  }

  /// 不等待正在执行的预热：已解析来源立即回退原地址，迟到结果自然失效。
  ShortplayMediaSource? take(ShortplayEpisode episode, {String? definition}) {
    final key = _key(episode), e = _entries[key];
    if (e == null || !_now().isBefore(e.expires)) {
      _entries.remove(key);
      return null;
    }
    if (definition != null && definition != e.source.definition) return null;
    _entries.remove(key);
    final warming = _workingKey == key && _request != null;
    if (_workingKey == key) _cancelWork();
    if (e.warmed != null && !warming) {
      hits++;
      return e.warmed;
    }
    parsedHits++;
    return e.source;
  }

  void _pump() {
    if (_closed || !_active || !_allowed || _running != null) return;
    _prune();
    final targets = _targets().toList();
    for (final episode in targets) {
      final key = _key(episode), entry = _entries[key];
      final data = episode.index == _index + 1;
      if (entry != null && (data ? entry.data : entry.header)) continue;
      final mode = entry?.header == true && data
          ? 'seed'
          : data
          ? 'data'
          : 'header';
      final attempt = '$key:$mode';
      if (!_attempts.add(attempt)) continue;
      final cancel = _cancel = CancelToken();
      final version = _version;
      _workingKey = key;
      _workingAttempt = attempt;
      final future = _run(episode, key, mode, entry, cancel, version);
      _running = future;
      // _run catches domain failures; the queue only continues after native cleanup.
      unawaited(
        future.whenComplete(() {
          if (identical(_running, future)) {
            _running = null;
            _cancel = null;
            _request = null;
            _workingKey = null;
            _pump();
          }
        }),
      );
      break;
    }
  }

  Future<void> _run(
    ShortplayEpisode episode,
    String key,
    String mode,
    _Entry? entry,
    CancelToken cancel,
    int version,
  ) async {
    bool valid() =>
        !_closed &&
        !cancel.isCancelled &&
        version == _version &&
        _active &&
        _allowed;
    try {
      if (entry == null) {
        final source = await Future.any<ShortplayMediaSource>([
          _resolve(episode, cancel),
          cancel.whenCancel.then<ShortplayMediaSource>((e) => throw e),
        ]);
        if (!valid() || source.isLocal) return;
        entry = _Entry(source, _now().add(const Duration(minutes: 3)));
        _entries[key] = entry;
      }
      if (!valid()) return;
      final alias =
          entry.warmed?.url ??
          entry.source.url.replace(
            fragment: 'danbo-prewarm-$_session-${++_sequence}',
          );
      final id = _request = 'warm-$_session-${++_sequence}';
      final success = await _native.warm(
        requestId: id,
        url: alias.toString(),
        keyHex: entry.source.keyHex,
        mode: mode,
      );
      if (!valid() || !identical(_entries[key], entry) || !success) return;
      entry.header = true;
      entry.data = mode != 'header';
      entry.warmed = ShortplayMediaSource(
        url: alias,
        keyHex: entry.source.keyHex,
        codec: entry.source.codec,
        definition: entry.source.definition,
        definitions: entry.source.definitions,
      );
      if (entry.data && preparePlayer != null && valid()) {
        // warm 已完成并释放原生所有者，才允许同一隔离来源进入预备播放器。
        _request = null;
        _workingKey = null;
        await preparePlayer!(episode, entry.warmed!);
      }
    } catch (_) {
      /* 预热失败不阻塞当前视频或普通切集。 */
    }
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _active = false;
    await clear();
    await _subscription?.cancel();
    _subscription = null;
    // 切走不等待不可控的底层超时；原生独立所有者负责结束，无回写资格。
  }
}
