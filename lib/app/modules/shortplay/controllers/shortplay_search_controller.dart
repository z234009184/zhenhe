import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../services/shortplay/shortplay_api.dart';
import '../../../services/shortplay/shortplay_api_factory.dart';
import '../../../services/shortplay/shortplay_library_service.dart';

class ShortplaySearchController extends GetxController {
  ShortplaySearchController({
    required this.library,
    ShortplaySearchApi? api,
    String initialKeyword = '',
  }) : _api = api {
    input.text = initialKeyword.trim();
  }
  final ShortplayLibraryService library;
  ShortplaySearchApi? _api;
  ShortplaySearchApi get api => _api ??= createShortplayApi();
  final input = TextEditingController();
  List<ShortplaySeries> items = const [];
  String keyword = '', error = '', storageError = '';
  bool loading = false,
      submitted = false,
      _closed = false,
      _retryReplace = true;
  int? nextOffset;
  int _generation = 0, _identityVersion = 0;
  CancelToken? _cancel;
  Worker? _libraryWorker, _errorWorker;
  List<String> _history = const [];
  List<String> get history => _history;
  void _readHistory() {
    try {
      _history = library.searchHistory;
      storageError = library.error.value;
    } catch (_) {
      _history = const [];
      storageError = '搜索历史无法读取，原数据已保留';
    }
  }

  @override
  void onInit() {
    super.onInit();
    _readHistory();
    _identityVersion = library.identityVersion;
    _libraryWorker = ever(library.revision, (_) {
      if (_identityVersion != library.identityVersion) {
        _identityVersion = library.identityVersion;
        clear();
      }
      if (!_closed) {
        _readHistory();
        update();
      }
    });
    _errorWorker = ever(library.error, (_) {
      if (!_closed) {
        _readHistory();
        update();
      }
    });
  }

  void clear() {
    _generation++;
    _cancel?.cancel();
    _cancel = null;
    keyword = '';
    items = const [];
    nextOffset = null;
    loading = false;
    submitted = false;
    error = '';
    storageError = '';
    input.clear();
    if (!_closed) update();
  }

  Future<void> search(String value) async {
    if (_closed) return;
    final key = value.trim();
    clear();
    if (key.isEmpty) return;
    input.text = key;
    keyword = key;
    submitted = true;
    final storing = library.addSearch(key);
    final fetching = _fetch(replace: true);
    final generation = _generation;
    try {
      await storing;
    } catch (_) {
      if (!_closed && generation == _generation) {
        storageError = '搜索历史保存失败';
        update();
      }
    }
    await fetching;
  }

  Future<void> loadMore() => nextOffset != null && !loading && error.isEmpty
      ? _fetch(replace: false)
      : Future.value();
  Future<void> retry() => _fetch(replace: _retryReplace);
  Future<void> _fetch({required bool replace}) async {
    if (_closed || loading || keyword.isEmpty) return;
    if (_api == null && !ShortplayPlatformPolicy.isEnabled()) {
      error = '当前平台暂不支持新短剧搜索';
      update();
      return;
    }
    final generation = ++_generation;
    final token = _cancel = CancelToken();
    final offset = replace ? 0 : nextOffset;
    if (offset == null) return;
    loading = true;
    error = '';
    _retryReplace = replace;
    update();
    try {
      final page = await api.searchSeries(
        keyword,
        offset: offset,
        cancelToken: token,
      );
      if (_closed || token.isCancelled || generation != _generation) return;
      final seen = <String>{};
      items = List.unmodifiable(
        [if (!replace) ...items, ...page.items].where((s) => seen.add(s.id)),
      );
      nextOffset = page.nextOffset != null && page.nextOffset! > offset
          ? page.nextOffset
          : null;
    } catch (e) {
      if (!_closed && !token.isCancelled && generation == _generation) {
        error = e is ShortplayApiException ? e.message : '搜索加载失败，请重试';
      }
    } finally {
      if (!_closed && generation == _generation) {
        loading = false;
        _cancel = null;
        update();
      }
    }
  }

  Future<void> removeHistory(String keyword) =>
      _historyOperation(() => library.removeSearch(keyword));
  Future<void> clearHistory() => _historyOperation(library.clearSearchHistory);
  Future<void> _historyOperation(Future<void> Function() operation) async {
    try {
      await operation();
      storageError = '';
    } catch (_) {
      storageError = '搜索历史修改失败，请重试';
    }
    if (!_closed) update();
  }

  @override
  void onClose() {
    _closed = true;
    _generation++;
    _cancel?.cancel();
    _libraryWorker?.dispose();
    _errorWorker?.dispose();
    _api?.dispose();
    input.dispose();
    super.onClose();
  }
}
