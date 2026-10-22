import 'package:zhenhe/app/services/douban_celebrity_service.dart';
import 'package:zhenhe/app/services/douban_movie_service.dart';
import 'package:logger/logger.dart';

/// 清除影人相关缓存的工具
///
/// 使用方法：
/// 1. 在 main.dart 中调用 clearAllCelebrityCaches()
/// 2. 或在开发过程中需要刷新缓存时调用
void clearAllCelebrityCaches() {
  final logger = Logger();

  logger.i('🗑️  开始清除所有影人相关缓存...');

  // 清除影人详情缓存
  DoubanCelebrityService().clearAllCache();
  logger.i('✅ 影人详情缓存已清除');

  // 清除影视详情缓存
  DoubanMovieService().clearAllCache();
  logger.i('✅ 影视详情缓存已清除');

  logger.i('🎉 所有缓存清除完成！');
}

/// 清除指定影人的缓存
void clearCelebrityCache(String celebrityId) {
  final logger = Logger();

  logger.i('🗑️  清除影人缓存: $celebrityId');

  DoubanCelebrityService().clearCache(celebrityId);

  logger.i('✅ 缓存清除完成');
}
