import 'package:zhenhe/app/services/douban_html_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DoubanHtmlParser', () {
    test('解析影视详情、演职员和懒加载图片', () {
      const html = '''
        <html><body>
          <h1><span property="v:itemreviewed">测试影片</span><span class="year">(2026)</span></h1>
          <strong property="v:average">8.8</strong>
          <span property="v:votes">12345</span>
          <span property="v:genre">剧情</span>
          <span property="v:runtime">120分钟</span>
          <div id="mainpic"><img data-src="https://img.doubanio.com/poster.jpg"></div>
          <div id="info">
            <span class="pl">导演:</span>
            <span class="attrs"><a href="/celebrity/1001/">导演甲</a></span>
            <span class="pl">编剧:</span>
            <span class="attrs"><a href="/personage/1002/">编剧乙</a></span>
            制片国家/地区: 中国大陆 / 中国香港
            语言: 汉语普通话
            上映日期: 2026-01-01
            又名: 测试原名 / Test
          </div>
          <span property="v:summary">这是一段剧情简介。</span>
          <div id="celebrities">
            <div class="celebrity">
              <a href="/personage/2001/"></a>
              <div class="avatar" style="background-image:url('https://img.doubanio.com/view/personage/m/public/p1.jpg')"></div>
              <div class="name"><a>演员甲</a></div>
              <div class="role" title="演员 Actor 饰 角色甲"></div>
            </div>
          </div>
          <div class="related-pic-bd">
            <img data-src="https://img.doubanio.com/view/photo/m/public/p100.webp">
          </div>
        </body></html>
      ''';

      final detail = DoubanHtmlParser.parseMovieDetail(html, '1292052');

      expect(detail, isNotNull);
      expect(detail!.title, '测试影片');
      expect(detail.year, '2026');
      expect(detail.rating, '8.8');
      expect(detail.directors?.single.name, '导演甲');
      expect(detail.writers?.single.name, '编剧乙');
      expect(detail.actors?.single.id, '2001');
      expect(detail.actors?.single.roleTitle, '角色甲');
      expect(
        detail.actors?.single.avatar,
        contains('/view/personage/l/public/'),
      );
      expect(detail.photos?.single, endsWith('/view/photo/l/public/p100.jpg'));
    });

    test('解析短评、星级、有用数和真实下一页', () {
      const html = '''
        <html><body><div id="comments">
          <div class="comment-item" data-cid="c1">
            <div class="avatar"><img src="https://img.doubanio.com/a.jpg"></div>
            <div class="comment-info">
              <a>用户甲</a>
              <span class="allstar40"></span>
              <span class="comment-time">2026-07-23</span>
            </div>
            <span class="votes">18</span>
            <span class="short">真实短评内容</span>
          </div>
          <div class="paginator">
            <span class="next"><a href="?start=20&amp;limit=20">后页</a></span>
          </div>
        </div></body></html>
      ''';

      final page = DoubanHtmlParser.parseReviewPage(html, '1292052');

      expect(page, isNotNull);
      expect(page!.reviews.single.id, 'c1');
      expect(page.reviews.single.author, '用户甲');
      expect(page.reviews.single.rating, 4);
      expect(page.reviews.single.usefulCount, 18);
      expect(page.nextStart, 20);
    });

    test('识别真实无短评页面', () {
      const html = '''
        <html><body><div id="comments"><p>暂无短评</p></div></body></html>
      ''';

      final page = DoubanHtmlParser.parseReviewPage(html, '1292052');

      expect(page, isNotNull);
      expect(page!.reviews, isEmpty);
      expect(page.hasMore, isFalse);
    });

    test('安全验证页和无目标结构不冒充空数据', () {
      const securityHtml = '''
        <html><body><form name="sec" id="sec"><input name="cha"></form></body></html>
      ''';
      const unrelatedHtml = '<html><body><p>未知页面</p></body></html>';

      expect(DoubanHtmlParser.isSecurityPage(securityHtml), isTrue);
      expect(DoubanHtmlParser.parseReviewPage(securityHtml, '1292052'), isNull);
      expect(
        DoubanHtmlParser.parseReviewPage(unrelatedHtml, '1292052'),
        isNull,
      );
      expect(DoubanHtmlParser.parsePhotoPage(unrelatedHtml), isNull);
      expect(DoubanHtmlParser.parseCastPage(unrelatedHtml), isNull);
    });

    test('剧照页兼容 poster-col3 懒加载结构', () {
      const html = '''
        <html><body><div class="poster-col3">
          <img data-src="https://img.doubanio.com/view/photo/s/public/p200.webp">
        </div></body></html>
      ''';

      final photos = DoubanHtmlParser.parsePhotoPage(html);

      expect(photos, isNotNull);
      expect(photos!.single, endsWith('/view/photo/l/public/p200.jpg'));
    });

    test('演职员页兼容 celebrity 与 personage 两种链接', () {
      const html = '''
        <html><body><div class="list-wrapper">
          <h2>演员 Cast</h2>
          <div class="celebrity">
            <div class="name"><a href="/celebrity/1001/">演员甲</a></div>
          </div>
          <div class="celebrity">
            <div class="name"><a href="/personage/1002/">演员乙</a></div>
          </div>
        </div></body></html>
      ''';

      final cast = DoubanHtmlParser.parseCastPage(html);

      expect(cast, isNotNull);
      expect(cast!.map((person) => person.id), ['1001', '1002']);
    });

    test('解析新版影人详情、作品、图片和合作影人', () {
      const html = '''
        <html><body><div id="content">
          <h1 class="subject-name">黄轩 Xuan Huang</h1>
          <div class="avatar-container">
            <img class="avatar" data-src="https://img.doubanio.com/view/personage/m/public/p1.jpg">
          </div>
          <ul class="subject-property">
            <li><span class="label">性别：</span><span class="value">男</span></li>
            <li><span class="label">出生日期:</span><span class="value">1985-03-03</span></li>
            <li><span class="label">职业:</span><span class="value">演员</span></li>
            <li><span class="label">更多中文名:</span><span class="value">轩哥 / 小轩</span></li>
          </ul>
          <section class="subject-mod subject-intro">
            <div class="desc"><div class="content">这是一段人物简介。</div></div>
          </section>
          <section class="subject-mod subject-picture">
            <h2>人物图片</h2>
            <li class="picture" style="background-image:url('https://img.doubanio.com/photo/photo/p2.webp')"></li>
          </section>
          <section class="section">
            <h2>代表作品</h2>
            <div class="item">
              <a href="/subject/1292052/"><img data-src="https://img.doubanio.com/view/photo/m/public/p3.jpg"></a>
              <a class="title" href="/subject/1292052/">测试作品</a>
              <span class="rating_nums">8.9</span><span>2026</span>
            </div>
          </section>
          <section class="section">
            <h2>合作影人</h2>
            <div class="celebrity-item">
              <a href="/personage/1002/"><img src="https://img.doubanio.com/view/personage/m/public/p4.jpg"></a>
              <a class="name" href="/personage/1002/">演员乙</a>
            </div>
          </section>
        </div></body></html>
      ''';

      final celebrity = DoubanHtmlParser.parseCelebrityDetail(html, '1001');

      expect(celebrity, isNotNull);
      expect(celebrity!.name, '黄轩');
      expect(celebrity.nameEn, 'Xuan Huang');
      expect(celebrity.gender, '男');
      expect(celebrity.profession, '演员');
      expect(celebrity.aka, ['轩哥', '小轩']);
      expect(celebrity.summary, '这是一段人物简介。');
      expect(celebrity.avatar, contains('/view/personage/l/public/'));
      expect(celebrity.photos!.single, endsWith('/photo/l/p2.jpg'));
      expect(celebrity.topWorks!.single.id, '1292052');
      expect(celebrity.topWorks!.single.title, '测试作品');
      expect(celebrity.cooperators!.single.id, '1002');
    });

    test('影人安全验证页和缺失姓名页面返回解析失败', () {
      const securityHtml = '''
        <html><body><form id="sec" name="sec"><input name="cha"></form></body></html>
      ''';
      const missingNameHtml = '''
        <html><body><div id="content"><p>页面结构未知</p></div></body></html>
      ''';

      expect(
        DoubanHtmlParser.parseCelebrityDetail(securityHtml, '1001'),
        isNull,
      );
      expect(
        DoubanHtmlParser.parseCelebrityDetail(missingNameHtml, '1001'),
        isNull,
      );
    });
  });
}
