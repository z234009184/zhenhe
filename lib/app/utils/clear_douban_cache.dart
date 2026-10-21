import 'package:get_storage/get_storage.dart';

/// 清除豆瓣缓存的工具函数
Future<void> clearDoubanCache() async {
  final movieCache = GetStorage('douban_movie_cache');
  final celebrityCache = GetStorage('douban_celebrity_cache');

  await movieCache.erase();
  await celebrityCache.erase();

  print('✅ 豆瓣缓存已清除');
}

/// 清除特定影视的缓存
Future<void> clearMovieCache(String doubanId) async {
  final movieCache = GetStorage('douban_movie_cache');
  await movieCache.remove('movie_$doubanId');
  print('✅ 影视 $doubanId 的缓存已清除');
}
