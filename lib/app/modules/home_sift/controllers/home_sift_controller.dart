import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/douban_proxy_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';

class HomeSiftController extends GetxController
    with
        ScrollMixin,
        StateMixin<List<MovieInfoEntity>>,
        GetTickerProviderStateMixin {
  List tagList = ['全部', '电影', '电视剧', '动漫', '综艺', '纪录片', '短片'];
  List typeList = [
    '全部',
    '剧情',
    '喜剧',
    '动作',
    '爱情',
    '科幻',
    '动画',
    '悬疑',
    '惊悚',
    '恐怖',
    '犯罪',
    '同性',
    '音乐',
    '歌舞',
    '传记',
    '历史',
    '战争',
    '西部',
    '奇幻',
    '冒险',
    '灾难',
    '武侠',
  ];
  List areaList = [
    '全部',
    '中国大陆',
    '美国',
    '中国香港',
    '中国台湾',
    '英国',
    '日本',
    '泰国',
    '韩国',
    '法国',
    '德国',
    '西班牙',
    '加拿大',
    '意大利',
    '印度',
    '俄罗斯',
    '伊朗',
    '澳大利亚',
    '爱尔兰',
    '瑞典',
    '巴西',
    '丹麦',
  ];
  List yearList = [
    '全部',
    '2026',
    '2025',
    '2024',
    '2023',
    '2022',
    '2021',
    '2020',
    '2015-2020',
    '2010-2015',
    '2000-2010',
    '1990-2000',
    '1949-1990',
  ];
  List sortList = ['默认', '热度', '评分', '最新'];

  late TabController tagTabController;
  late TabController typeTabController;
  late TabController areaTabController;
  late TabController yearTabController;
  late TabController sortTabController;

  List<MovieInfoEntity> dataList = [];
  int page = 0;
  final limit = 50;
  final String title = '分类筛选';

  @override
  void onInit() {
    super.onInit();
    tagTabController = TabController(vsync: this, length: tagList.length);
    typeTabController = TabController(vsync: this, length: typeList.length);
    areaTabController = TabController(vsync: this, length: areaList.length);
    yearTabController = TabController(vsync: this, length: yearList.length);
    sortTabController = TabController(vsync: this, length: sortList.length);

    requestData();
  }

  /// 加载视频数据
  Future requestData() async {
    String sort = 'U';
    switch (sortTabController.index) {
      case 0:
        sort = 'U';
        break;
      case 1:
        sort = 'T';
        break;
      case 2:
        sort = 'S';
        break;
      case 3:
        sort = 'R';
        break;
    }

    String yearRange = yearList[yearTabController.index];
    if (yearRange.contains('-')) {
      yearRange = yearRange.replaceAll('-', ',');
    } else {
      yearRange = '$yearRange,$yearRange';
    }

    Map<String, dynamic> params = {
      'sort': sort,
      'start': page * limit,
      'limit': limit,
      'range': '0,10',
      'tags': tagTabController.index == 0
          ? null
          : tagList[tagTabController.index],
      'genres': typeTabController.index == 0
          ? null
          : typeList[typeTabController.index],
      'countries': areaTabController.index == 0
          ? null
          : areaList[areaTabController.index],
      'year_range': yearTabController.index == 0 ? null : yearRange,
    };

    if (page == 0) {
      change(dataList, status: RxStatus.loading());
    } else {
      change(dataList, status: RxStatus.loadingMore());
    }
    try {
      // 通过共享缓存请求豆瓣
      Map? resMap =
          await DoubanProxyService.request(
                '/j/new_search_subjects',
                API.dbNewListUrl2,
                params,
              )
              as Map?;

      if (resMap == null) {
        change(dataList, status: RxStatus.error());
        return;
      }

      List resList = resMap['data'] ?? [];
      List<MovieInfoEntity> movies = resList
          .map((e) => MovieInfoEntity.fromJson(e as Map<String, dynamic>))
          .toList();

      if (page == 0) {
        dataList = movies;
      } else {
        dataList += movies;
      }

      if (movies.length < limit) {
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

  void onJumpSearch([String? name]) {
    HapticFeedback.lightImpact();
    Get.toNamed(Routes.SEARCH, arguments: name);
  }

  @override
  void onClose() {
    tagTabController.dispose();
    typeTabController.dispose();
    areaTabController.dispose();
    yearTabController.dispose();
    sortTabController.dispose();
    super.onClose();
  }

  @override
  Future<void> onEndScroll() async {
    requestData();
  }

  @override
  Future<void> onTopScroll() async {}
}
