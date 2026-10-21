import 'dart:async';
import 'dart:math' as math;
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_danmaku.dart';
import '../models/shortplay_danmaku_timeline.dart';

typedef ShortplayDanmakuFetch =
    Future<ShortplayDanmakuPage> Function({
      required String episodeId,
      required int durationMs,
      required int startOffsetMs,
      String? cursor,
      required CancelToken cancelToken,
    });

class _LoadedDanmakuPage {
  const _LoadedDanmakuPage(this.start, this.end, this.page);
  final int start, end;
  final ShortplayDanmakuPage page;
}

/// 路由持有的弹幕任务；与播放解析使用独立取消令牌，不接管播放器。
class ShortplayDanmakuController {
  ShortplayDanmakuController({
    required this.fetch,
    bool initiallyEnabled = true,
    this.saveEnabled,
  }) {
    enabled.value = initiallyEnabled;
  }
  final ShortplayDanmakuFetch fetch;
  final Future<void> Function(bool)? saveEnabled;
  final enabled = true.obs, loading = false.obs;
  final message = ''.obs;
  final comments = <ShortplayDanmakuComment>[].obs;
  final _pages = <_LoadedDanmakuPage>[];
  final _failed = <int>{};
  String? _episode;
  int _position = 0, _duration = 0, _generation = 0;
  bool _active = false, _closed = false;
  CancelToken? _cancel;

  Future<void> update({
    required String? episodeId,
    required int positionMs,
    required int durationMs,
    required bool active,
  }) {
    if (_closed) return Future.value();
    final changed = _episode != episodeId;
    final jumped =
        positionMs < _position - 750 || positionMs > _position + 5000;
    if (changed) {
      _cancelRequest();
      _pages.clear();
      _failed.clear();
      comments.clear();
      message.value = '';
      _episode = episodeId;
    } else if (jumped) {
      _cancelRequest();
    }
    _position = math.max(0, positionMs);
    _duration = durationMs;
    _active = active;
    if (!active || !enabled.value) {
      _cancelRequest();
      return Future.value();
    }
    return _drive();
  }

  _LoadedDanmakuPage? _at(int position) {
    for (final page in _pages.reversed) {
      if (page.start <= position && position < page.end) return page;
    }
    return null;
  }

  Future<void> _drive() {
    if (_closed ||
        !enabled.value ||
        !_active ||
        _episode == null ||
        _episode!.isEmpty ||
        _duration <= 0 ||
        _position >= _duration ||
        _cancel != null) {
      return Future.value();
    }
    final current = _at(_position);
    // 分段边界续播时，上一段仍可能有评论位于当前六秒显示窗口。
    final windowStart = math.max(
      0,
      _position - ShortplayDanmakuTimeline.durationMs,
    );
    var start =
        ((_at(windowStart) == null ? windowStart : _position) ~/ 30000) * 30000;
    String? cursor;
    if (_at(windowStart) != null && current != null) {
      if (!current.page.hasMore ||
          current.end >= _duration ||
          _position + 15000 < current.end ||
          _at(current.end) != null) {
        return Future.value();
      }
      start = current.end;
      cursor = current.page.cursor;
    }
    if (_failed.contains(start)) return Future.value();
    return _load(start, cursor);
  }

  Future<void> _load(int start, String? cursor) async {
    final generation = _generation, episode = _episode!, token = CancelToken();
    _cancel = token;
    loading.value = true;
    var loaded = false;
    try {
      final page = await fetch(
        episodeId: episode,
        durationMs: _duration,
        startOffsetMs: start,
        cursor: cursor,
        cancelToken: token,
      );
      if (!_current(generation, token)) return;
      final end = !page.hasMore
          ? _duration
          : math.min(page.endOffsetMs, _duration);
      if (end <= start || page.hasMore && page.endOffsetMs <= start) {
        throw const FormatException('弹幕游标未前进');
      }
      _pages.removeWhere((p) => p.start == start);
      _pages.add(
        _LoadedDanmakuPage(
          page.cursor.isEmpty ? start : math.min(start, page.startOffsetMs),
          end,
          page,
        ),
      );
      if (_pages.length > 12) _pages.removeAt(0);
      final all = <String, ShortplayDanmakuComment>{};
      for (final p in _pages) {
        for (final comment in p.page.comments) {
          if (comment.offsetMs < _duration) {
            all.putIfAbsent(comment.id, () => comment);
          }
        }
      }
      final sorted = all.values.toList()
        ..sort((a, b) => a.offsetMs.compareTo(b.offsetMs));
      comments.assignAll(sorted.take(1500));
      message.value = '';
      loaded = true;
    } catch (_) {
      if (_current(generation, token)) {
        _failed.add(start);
        message.value = '弹幕暂时加载失败，可重试';
      }
    } finally {
      if (_current(generation, token)) {
        _cancel = null;
        loading.value = false;
        // 暂停时 seek 不一定再收到 progress，完成后也要按最新位置补驱动。
        if (loaded) unawaited(_drive());
      }
    }
  }

  bool _current(int generation, CancelToken token) =>
      !_closed &&
      enabled.value &&
      _active &&
      generation == _generation &&
      identical(_cancel, token) &&
      !token.isCancelled;
  void _cancelRequest() {
    _generation++;
    _cancel?.cancel('弹幕任务已失效');
    _cancel = null;
    loading.value = false;
  }

  Future<void> setEnabled(bool value) async {
    if (_closed) return;
    enabled.value = value;
    if (!value) {
      _cancelRequest();
    } else {
      unawaited(_drive());
    }
    try {
      await saveEnabled?.call(value);
    } catch (_) {
      if (!_closed) message.value = '弹幕开关未能保存，本次选择仍有效';
    }
  }

  Future<void> retry() {
    if (_closed) return Future.value();
    _failed.clear();
    message.value = '';
    return _drive();
  }

  void close() {
    if (_closed) return;
    _cancelRequest();
    _closed = true;
    _pages.clear();
    comments.clear();
    _failed.clear();
  }
}
