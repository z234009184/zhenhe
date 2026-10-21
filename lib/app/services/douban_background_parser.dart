import 'package:flutter/foundation.dart';

import '../data/douban_movie_detail_entity.dart';
import 'douban_html_parser.dart';
import 'douban_load_models.dart';

/// 只把 HTML 和内容 ID 交给工作 isolate，避免复制 Service、缓存或 WebView。
abstract final class DoubanBackgroundParser {
  static Future<DoubanMovieDetailEntity?> movie(String html, String id) =>
      compute(_movie, (html: html, id: id), debugLabel: 'douban-movie-parse');

  static Future<DoubanCelebrityDetailEntity?> celebrity(
    String html,
    String id,
  ) => compute(_celebrity, (
    html: html,
    id: id,
  ), debugLabel: 'douban-celebrity-parse');

  static Future<DoubanReviewPage?> reviews(String html, String id) => compute(
    _reviews,
    (html: html, id: id),
    debugLabel: 'douban-reviews-parse',
  );

  static Future<List<String>?> photos(String html) => compute(
    DoubanHtmlParser.parsePhotoPage,
    html,
    debugLabel: 'douban-photos-parse',
  );

  static Future<List<DoubanCelebritySimple>?> cast(String html) => compute(
    DoubanHtmlParser.parseCastPage,
    html,
    debugLabel: 'douban-cast-parse',
  );

  static DoubanMovieDetailEntity? _movie(({String html, String id}) input) =>
      DoubanHtmlParser.parseMovieDetail(input.html, input.id);

  static DoubanCelebrityDetailEntity? _celebrity(
    ({String html, String id}) input,
  ) => DoubanHtmlParser.parseCelebrityDetail(input.html, input.id);

  static DoubanReviewPage? _reviews(({String html, String id}) input) =>
      DoubanHtmlParser.parseReviewPage(input.html, input.id);
}
