import 'package:zhenhe/app/utils/network/http_manager.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uncached 请求使用内存 Store 且持久缓存清理走 Store API', () async {
    final persistentStore = _RecordingCacheStore();
    final http = Http()
      ..cacheStore = persistentStore
      ..cacheOptions = CacheOptions(
        store: persistentStore,
        policy: CachePolicy.request,
      );

    final options = http.buildUncachedOptions();
    final requestCacheOptions = options.extra?[extraKey] as CacheOptions?;

    expect(requestCacheOptions, isNotNull);
    expect(requestCacheOptions!.policy, CachePolicy.noCache);
    expect(requestCacheOptions.store, isA<MemCacheStore>());
    expect(requestCacheOptions.store, isNot(same(persistentStore)));

    await http.clearPersistentCache();

    expect(persistentStore.cleanCount, 1);
    expect(persistentStore.lastStaleOnly, isFalse);

    await http.dispose();
    expect(persistentStore.closeCount, 1);
  });

  test('持久缓存清理失败会向调用方返回错误', () async {
    final persistentStore = _RecordingCacheStore()
      ..cleanError = StateError('x');
    final http = Http()
      ..cacheStore = persistentStore
      ..cacheOptions = CacheOptions(store: persistentStore);

    await expectLater(http.clearPersistentCache(), throwsA(isA<StateError>()));
    expect(persistentStore.cleanCount, 1);

    await http.dispose();
  });
}

class _RecordingCacheStore extends CacheStore {
  int cleanCount = 0;
  int closeCount = 0;
  bool? lastStaleOnly;
  Object? cleanError;
  final Map<String, CacheResponse> _values = <String, CacheResponse>{};

  @override
  Future<void> clean({
    CachePriority priorityOrBelow = CachePriority.high,
    bool staleOnly = false,
  }) async {
    cleanCount++;
    lastStaleOnly = staleOnly;
    final error = cleanError;
    if (error != null) throw error;
    _values.clear();
  }

  @override
  Future<void> close() async {
    closeCount++;
  }

  @override
  Future<void> delete(String key, {bool staleOnly = false}) async {
    _values.remove(key);
  }

  @override
  Future<void> deleteFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) async {}

  @override
  Future<bool> exists(String key) async => _values.containsKey(key);

  @override
  Future<CacheResponse?> get(String key) async => _values[key];

  @override
  Future<List<CacheResponse>> getFromPath(
    RegExp pathPattern, {
    Map<String, String?>? queryParams,
  }) async {
    return <CacheResponse>[];
  }

  @override
  Future<void> set(CacheResponse response) async {
    _values[response.key] = response;
  }
}
