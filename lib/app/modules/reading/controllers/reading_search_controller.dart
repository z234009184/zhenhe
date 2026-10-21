import 'dart:async';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import '../../../data/reading/reading_book.dart';
import '../../../services/reading/reading_engine.dart';
import 'reading_session.dart';

class ReadingSearchController extends GetxController {
  ReadingSearchController(this.session);
  final ReadingSession session;
  final results = <ReadingBook>[].obs;
  final failures = <String, String>{}.obs;
  final loginRequired = <String, String>{}.obs;
  final searching = false.obs, searched = false.obs;
  final completed = 0.obs, total = 0.obs;
  CancelToken? _token;
  int _generation = 0, _page = 1;
  String _keyword = '';

  int _nameRank(ReadingBook book, String keyword) {
    final name = book.name.trim().toLowerCase();
    if (name == keyword) return 0;
    if (name.startsWith(keyword)) return 1;
    if (name.contains(keyword)) return 2;
    return 3;
  }

  void cancel() {
    _generation++;
    if (_token != null && !_token!.isCancelled) _token!.cancel();
    _token = null;
    searching.value = false;
  }

  void clear() {
    cancel();
    _keyword = '';
    _page = 1;
    results.clear();
    failures.clear();
    loginRequired.clear();
    searching.value = false;
    searched.value = false;
    completed.value = 0;
    total.value = 0;
  }

  Future<void> search(String value, {bool more = false}) async {
    final keyword = value.trim();
    if (keyword.isEmpty) return;
    final generation = ++_generation;
    if (_token != null && !_token!.isCancelled) _token!.cancel();
    await session.ready;
    if (isClosed || !session.active || generation != _generation) return;
    final t = session.token();
    _token = t;
    final append = more && keyword == _keyword;
    _page = append ? _page + 1 : 1;
    _keyword = keyword;
    if (!append) results.clear();
    failures.clear();
    loginRequired.clear();
    searching.value = true;
    searched.value = true;
    completed.value = 0;
    final sources = [...session.sources];
    total.value = sources.length;
    var index = 0;
    Future<void> worker() async {
      while (index < sources.length && !t.isCancelled) {
        final src = sources[index++];
        try {
          final books = await session.engine.search(
            src,
            keyword,
            token: t,
            page: _page,
          );
          if (isClosed ||
              generation != _generation ||
              !session.active ||
              t.isCancelled) {
            return;
          }
          final merged = [...results];
          final ids = merged.map((b) => b.id).toSet();
          merged.addAll(books.where((b) => ids.add(b.id)));
          if (merged.length != results.length) {
            final order = <String, int>{
              for (var i = 0; i < merged.length; i++) merged[i].id: i,
            };
            final normalizedKeyword = keyword.toLowerCase();
            merged.sort((a, b) {
              final rank = _nameRank(
                a,
                normalizedKeyword,
              ).compareTo(_nameRank(b, normalizedKeyword));
              return rank != 0 ? rank : order[a.id]!.compareTo(order[b.id]!);
            });
            results.assignAll(merged);
          }
        } catch (e) {
          if (!isClosed &&
              generation == _generation &&
              session.active &&
              !t.isCancelled) {
            failures[src.name] = ReadingSession.message(e);
            if (e is ReadingSiteLoginRequired) {
              loginRequired[src.name] = e.sourceId;
            }
          }
        } finally {
          if (!isClosed && generation == _generation && session.active) {
            completed.value++;
          }
        }
      }
    }

    await Future.wait(
      List.generate(sources.length.clamp(0, 4), (_) => worker()),
    );
    session.release(t);
    if (!isClosed && generation == _generation) searching.value = false;
  }

  Future<void> more() => search(_keyword, more: true);
  @override
  void onClose() {
    _generation++;
    if (_token != null && !_token!.isCancelled) _token!.cancel();
    super.onClose();
  }
}
