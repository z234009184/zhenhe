import 'dart:math';

import 'package:zhenhe/app/services/douban_proxy_service.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../data/movie_info_entity.dart';

class HomeMoreController extends GetxController
    with ScrollMixin, StateMixin<List<MovieInfoEntity>> {
  List<MovieInfoEntity> dataList = [];
  int page = 0;
  final limit = 50;
  late String type;
  late String tag;

  String get appBarImg {
    if (dataList.isNotEmpty) {
      return dataList[Random().nextInt(dataList.length)].cover;
    } else {
      return '';
    }
  }

  /// 加载类型列表
  Future<void> requestData() async {
    if (status.isLoading || status.isLoadingMore) return;
    try {
      Map<String, dynamic> params = {
        'type': type,
        'tag': tag,
        'sort': 'recommend',
        'page_start': page * limit,
        'page_limit': limit,
      };
      if (page == 0) {
        change(dataList, status: RxStatus.loading());
      } else {
        change(dataList, status: RxStatus.loadingMore());
      }

      // 通过共享缓存请求豆瓣
      Map? resMap =
          await DoubanProxyService.request(
                '/j/search_subjects',
                API.dbNewListUrl,
                params,
              )
              as Map?;

      if (resMap == null) {
        change(dataList, status: RxStatus.error());
        return;
      }

      List resList = resMap['subjects'] ?? [];
      List<MovieInfoEntity> movies = resList
          .map((e) => MovieInfoEntity.fromJson(e as Map<String, dynamic>))
          .toList();

      if (page == 0) {
        dataList = movies;
      } else {
        dataList += movies;
      }

      if (movies.length < limit) {
        update();
      } else {
        page++;
      }

      if (dataList.isEmpty) {
        change(dataList, status: RxStatus.empty());
      } else {
        change(dataList, status: RxStatus.success());
      }
    } catch (e) {
      change(dataList, status: RxStatus.error());
      logger.e(e);
    }
  }

  @override
  void onInit() {
    super.onInit();
    type = Get.arguments['type'];
    tag = Get.arguments['tag'];
    change(dataList, status: RxStatus.success());
    requestData();
  }

  @override
  void onClose() {
    super.onClose();
    scroll.dispose();
  }

  @override
  Future<void> onEndScroll() async {
    requestData();
  }

  @override
  Future<void> onTopScroll() async {}
}
