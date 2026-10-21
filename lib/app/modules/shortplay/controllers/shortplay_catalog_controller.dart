import 'dart:async';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../services/shortplay/shortplay_api.dart';
import '../../../services/shortplay/shortplay_api_factory.dart';

class ShortplayCategoryState {
  List<ShortplaySeries> items = const [];
  ShortplayAudience audience = ShortplayAudience.all;
  ShortplayCursor? cursor;
  bool loading = false, loaded = false;
  bool retryReplace = true;
  String error = '';
  double scrollOffset = 0;
  int generation = 0;
  CancelToken? cancel;
}

/// 目录只拥有浏览状态；播放器由独立路由管理。
class ShortplayCatalogController extends GetxController {
  ShortplayCatalogController({ShortplayCatalogApi? api}) : _api = api;
  ShortplayCatalogApi? _api;
  ShortplayCatalogApi get api => _api ??= createShortplayApi();
  final states = {
    for (final c in ShortplayCategory.values) c: ShortplayCategoryState(),
  };
  ShortplayCategory category = ShortplayCategory.recommend;
  ShortplayCategoryState get current => states[category]!;
  bool _closed = false;
  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  Future<void> selectCategory(ShortplayCategory value) async {
    if (_closed) return;
    category = value;
    update();
    if (!current.loaded && !current.loading) await load();
  }

  Future<void> selectAudience(
    ShortplayAudience value, {
    ShortplayCategory? target,
  }) async {
    final selected = target ?? category;
    final state = states[selected]!;
    if (_closed || !selected.hasAudience || state.audience == value) return;
    state.audience = value;
    state.items = const [];
    state.loaded = false;
    state.scrollOffset = 0;
    await refreshCatalog(target: selected);
  }

  Future<void> load() => _fetch(category, replace: true);
  Future<void> refreshCatalog({ShortplayCategory? target}) =>
      _fetch(target ?? category, replace: true, cancelPrevious: true);
  Future<void> loadMore({ShortplayCategory? target}) {
    final selected = target ?? category;
    final state = states[selected]!;
    return state.loaded && state.cursor != null && state.error.isEmpty
        ? _fetch(selected, replace: false)
        : Future.value();
  }

  Future<void> retry({ShortplayCategory? target}) {
    final selected = target ?? category;
    return _fetch(selected, replace: states[selected]!.retryReplace);
  }

  Future<void> _fetch(
    ShortplayCategory target, {
    required bool replace,
    bool cancelPrevious = false,
  }) async {
    final state = states[target]!;
    if (_closed || (state.loading && !cancelPrevious)) return;
    state.cancel?.cancel();
    final generation = ++state.generation;
    final token = state.cancel = CancelToken();
    final cursor = replace ? null : state.cursor;
    state.loading = true;
    state.retryReplace = replace;
    state.error = '';
    update();
    try {
      final page = await api.fetchCatalog(
        category: target,
        audience: state.audience,
        cursor: cursor,
        cancelToken: token,
      );
      if (_closed || generation != state.generation || token.isCancelled) {
        return;
      }
      final seen = <String>{};
      state.items = List.unmodifiable(
        [
          if (!replace) ...state.items,
          ...page.items,
        ].where((e) => seen.add(e.id)),
      );
      state.cursor = page.nextCursor;
      if (cursor != null && (page.nextCursor?.offset ?? -1) <= cursor.offset) {
        state.cursor = null;
      }
      if (page.items.isEmpty) state.cursor = null;
      state.loaded = true;
    } catch (error) {
      if (!_closed && generation == state.generation && !token.isCancelled) {
        state.error = error is ShortplayApiException
            ? error.message
            : '目录加载失败，请重试';
      }
    } finally {
      if (!_closed && generation == state.generation) {
        state.loading = false;
        state.cancel = null;
        update();
      }
    }
  }

  @override
  void onClose() {
    _closed = true;
    for (final state in states.values) {
      state.generation++;
      state.cancel?.cancel();
    }
    _api?.dispose();
    super.onClose();
  }
}
