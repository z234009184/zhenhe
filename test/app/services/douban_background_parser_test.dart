import 'package:zhenhe/app/services/douban_background_parser.dart';
import 'package:zhenhe/app/services/douban_html_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('后台详情解析保留影片、演员、剧照字段', () async {
    const html = '''
      <h1><span property="v:itemreviewed">测试影片</span></h1>
      <div id="info">语言: 汉语普通话</div>
      <div id="celebrities"><div class="celebrity">
        <a href="/celebrity/123/"><span class="name">演员</span></a>
      </div></div>
      <div id="related-pic"><img src="https://img.doubanio.com/view/photo/m/public/1.jpg"></div>
    ''';
    final actual = await DoubanBackgroundParser.movie(html, '42');
    final expected = DoubanHtmlParser.parseMovieDetail(html, '42');
    expect(actual?.toJson(), expected?.toJson());
    expect(actual?.actors, hasLength(1));
    expect(actual?.photos, hasLength(1));
    expect(
      await DoubanBackgroundParser.photos(html),
      DoubanHtmlParser.parsePhotoPage(html),
    );
    expect(
      (await DoubanBackgroundParser.cast(
        html,
      ))?.map((actor) => actor.toJson()).toList(),
      DoubanHtmlParser.parseCastPage(
        html,
      )?.map((actor) => actor.toJson()).toList(),
    );
  });

  test('后台短评和影人解析保留结果与失败语义', () async {
    const reviews =
        '<div id="comments"><div class="comment-item" data-cid="r1"><span class="short">短评</span></div></div>';
    final actual = await DoubanBackgroundParser.reviews(reviews, '42');
    final expected = DoubanHtmlParser.parseReviewPage(reviews, '42');
    expect(
      actual?.reviews.map((review) => review.toJson()).toList(),
      expected?.reviews.map((review) => review.toJson()).toList(),
    );
    expect(actual?.nextStart, expected?.nextStart);
    const celebrity =
        '<h1 class="subject-name">测试影人</h1><ul class="subject-property"></ul>';
    expect(
      (await DoubanBackgroundParser.celebrity(celebrity, '123'))?.toJson(),
      DoubanHtmlParser.parseCelebrityDetail(celebrity, '123')?.toJson(),
    );
    for (final html in ['<html>页面不完整</html>', '豆瓣安全中心']) {
      expect(await DoubanBackgroundParser.movie(html, '42'), isNull);
      expect(await DoubanBackgroundParser.celebrity(html, '123'), isNull);
      expect(await DoubanBackgroundParser.reviews(html, '42'), isNull);
      expect(await DoubanBackgroundParser.photos(html), isNull);
      expect(await DoubanBackgroundParser.cast(html), isNull);
    }
  });
}
