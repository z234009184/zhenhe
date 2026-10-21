import 'package:get_storage/get_storage.dart';

class DoubanCacheHit<T> {
  final T data;
  final DateTime updatedAt;
  final bool isStale;

  const DoubanCacheHit({
    required this.data,
    required this.updatedAt,
    required this.isStale,
  });
}

class DoubanContentCache {
  static const String boxName = 'douban_content_cache';
  static const String legacyPhotoBoxName = 'douban_photo_cache';

  final GetStorage _storage;

  DoubanContentCache({GetStorage? storage})
    : _storage = storage ?? GetStorage(boxName);

  DoubanCacheHit<T>? read<T>({
    required String key,
    required Duration freshFor,
    required Duration staleFor,
    required T Function(dynamic data) decode,
  }) {
    try {
      final raw = _storage.read(key);
      if (raw is! Map) return null;
      final timestamp = raw['timestamp'];
      if (timestamp is! int) return null;

      final updatedAt = DateTime.fromMillisecondsSinceEpoch(timestamp);
      final age = DateTime.now().difference(updatedAt);
      if (age > staleFor) {
        _storage.remove(key);
        return null;
      }

      return DoubanCacheHit<T>(
        data: decode(raw['data']),
        updatedAt: updatedAt,
        isStale: age > freshFor,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> write(String key, dynamic data) {
    return _storage.write(key, {
      'version': 3,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'data': data,
    });
  }

  Future<void> remove(String key) => _storage.remove(key);

  Iterable<dynamic> get keys => _storage.getKeys();

  DoubanCacheHit<T>? readLegacy<T>({
    required GetStorage storage,
    required String key,
    required Duration freshFor,
    required Duration staleFor,
    required T Function(dynamic data) decode,
  }) {
    try {
      final raw = storage.read(key);
      if (raw is! Map) return null;
      final timestamp = raw['timestamp'];
      if (timestamp is! int) return null;

      final updatedAt = DateTime.fromMillisecondsSinceEpoch(timestamp);
      final age = DateTime.now().difference(updatedAt);
      if (age > staleFor) return null;
      return DoubanCacheHit<T>(
        data: decode(raw['data']),
        updatedAt: updatedAt,
        isStale: age > freshFor,
      );
    } catch (_) {
      return null;
    }
  }
}
