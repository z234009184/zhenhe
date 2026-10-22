import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app_session.dart';
import 'package:get/get.dart';

class ShortDramaFollowService extends GetxService {
  final RxList<ShortDramaFollowEntry> follows = <ShortDramaFollowEntry>[].obs;
  final RxSet<String> followedKeys = <String>{}.obs;
  final RxBool isLoading = false.obs;
  final RxString error = ''.obs;

  bool get isLoggedIn => app.isLogin();

  String contentKeyFor(MovieDetailEntity drama) =>
      app.historyService.buildContentKey(drama);

  bool isFollowing(MovieDetailEntity drama) =>
      followedKeys.contains(contentKeyFor(drama));

  Future<void> loadFollows() async {
    if (!isLoggedIn) {
      follows.clear();
      followedKeys.clear();
      error.value = '';
      return;
    }

    try {
      isLoading.value = true;
      error.value = '';
      final userId = app.supabase.client.auth.currentUser!.id;
      final rows = await app.supabase.client
          .from('short_drama_follows')
          .select()
          .eq('user_id', userId)
          .order('updated_at', ascending: false);

      final entries = <ShortDramaFollowEntry>[];
      for (final rawRow in rows) {
        final row = Map<String, dynamic>.from(rawRow);
        final rawSnapshot = row['snapshot'];
        final snapshot = rawSnapshot is Map
            ? Map<String, dynamic>.from(rawSnapshot)
            : <String, dynamic>{};
        final drama = MovieDetailEntity.fromJson(snapshot)
          ..vodId = int.tryParse(row['vod_id']?.toString() ?? '')
          ..vodName =
              row['title']?.toString() ?? snapshot['vodName']?.toString()
          ..vodPic = row['poster']?.toString() ?? snapshot['vodPic']?.toString()
          ..vodRemarks =
              row['remarks']?.toString() ?? snapshot['vodRemarks']?.toString()
          ..isShortDrama = true
          ..shortDramaSourceCode = row['source_code']?.toString() ?? ''
          ..jxUrl = '';
        entries.add(
          ShortDramaFollowEntry(
            contentKey: row['content_key']?.toString() ?? '',
            sourceCode: row['source_code']?.toString() ?? '',
            vodId: row['vod_id']?.toString() ?? '',
            drama: drama,
            updatedAt:
                DateTime.tryParse(row['updated_at']?.toString() ?? '') ??
                DateTime.fromMillisecondsSinceEpoch(0),
          ),
        );
      }
      follows.assignAll(entries);
      followedKeys.assignAll(entries.map((item) => item.contentKey));
    } catch (exception) {
      error.value = '追剧列表加载失败';
      logger.w('加载短剧追剧列表失败: ${exception.runtimeType}');
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> toggleFollow(MovieDetailEntity drama) async {
    if (!isLoggedIn) {
      await Get.toNamed(Routes.LOGIN);
      return false;
    }
    return isFollowing(drama) ? unfollow(drama) : follow(drama);
  }

  Future<bool> follow(MovieDetailEntity drama) async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) return false;
    final contentKey = contentKeyFor(drama);
    final safeSnapshot =
        (MovieDetailEntity.fromJson(drama.toJson())
              ..sourceUrl = ''
              ..jxUrl = ''
              ..vodPlayUrl = '')
            .toJson();

    try {
      await app.supabase.client.from('short_drama_follows').upsert({
        'user_id': user.id,
        'content_key': contentKey,
        'source_code': drama.shortDramaSourceCode,
        'vod_id': drama.vodId?.toString() ?? '',
        'title': drama.vodName ?? '短剧',
        'poster': drama.vodPic ?? '',
        'remarks': drama.vodRemarks ?? '',
        'episode_count': drama.getEpisodeList().length,
        'snapshot': safeSnapshot,
        'updated_at': DateTime.now().toIso8601String(),
      }, onConflict: 'user_id,content_key');
      followedKeys.add(contentKey);
      await loadFollows();
      ToastUtil.show('已加入追剧');
      return true;
    } catch (exception) {
      logger.w('添加短剧追剧失败: ${exception.runtimeType}');
      ToastUtil.show('加入追剧失败，请稍后重试');
      return false;
    }
  }

  Future<bool> unfollow(MovieDetailEntity drama) async {
    final user = app.supabase.client.auth.currentUser;
    if (user == null) return false;
    final contentKey = contentKeyFor(drama);

    try {
      await app.supabase.client
          .from('short_drama_follows')
          .delete()
          .eq('user_id', user.id)
          .eq('content_key', contentKey);
      followedKeys.remove(contentKey);
      follows.removeWhere((item) => item.contentKey == contentKey);
      ToastUtil.show('已取消追剧');
      return true;
    } catch (exception) {
      logger.w('取消短剧追剧失败: ${exception.runtimeType}');
      ToastUtil.show('取消追剧失败，请稍后重试');
      return false;
    }
  }
}
