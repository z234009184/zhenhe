class API {
  ///=== 豆瓣新
  /// ?type=movie&tag=最新&page_start=0&page_limit=30
  /// ?type=tv&tag=热门&sort=recommend&page_start=0&page_limit=20
  /// 例如: https://movie.douban.com/j/search_subjects?type=cartoon&tag=动漫&sort=recommend&page_start=0&page_limit=20
  static const String dbNewListUrl =
      'https://movie.douban.com/j/search_subjects';

  // sort 排序 默认U 热度T 评分S 最新R
  // range 每页数量 0,10
  // tags  电影 电视剧 动漫 综艺 纪录片 短片
  // genres 剧情 喜剧 动作 爱情 科幻 动画 悬疑 惊悚 恐怖 犯罪 同性 音乐 歌舞 传记 历史 战争 西部 奇幻 冒险 灾难 武侠
  // countries 中国大陆 美国 中国香港 中国台湾 英国 日本 泰国 韩国 法国 德国 西班牙 加拿大 意大利 印度 俄罗斯 伊朗 澳大利亚 爱尔兰 瑞典 巴西 丹麦
  // year_range=2020,2020
  // tags 电影,经典 (经典 青春 文艺 自定义等等)
  /// 例如: https://movie.douban.com/j/new_search_subjects?sort=U&range=0,10&tags=电影&year_range=2020,2020&countries=中国大陆&genres=动作&start=0
  static const String dbNewListUrl2 =
      'https://movie.douban.com/j/new_search_subjects';

  static const String maybeSearch =
      'https://movie.douban.com/j/subject_suggest';
}
