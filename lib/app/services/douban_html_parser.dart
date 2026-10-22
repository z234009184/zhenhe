import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/data/douban_review_entity.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:html/dom.dart';
import 'package:html/parser.dart' as html_parser;

class DoubanHtmlParser {
  static const List<String> _securityHints = [
    'sec.douban.com',
    '豆瓣安全中心',
    '验证你是不是机器人',
    '检测到有异常请求',
    'name="sec"',
    'id="sec"',
    'name="cha"',
  ];

  static bool isSecurityPage(String html, {String? url}) {
    final source = '${url ?? ''}\n$html';
    return _securityHints.any(source.contains);
  }

  static DoubanMovieDetailEntity? parseMovieDetail(
    String html,
    String doubanId,
  ) {
    if (isSecurityPage(html)) return null;
    final document = html_parser.parse(html);
    final title = _text(
      document.querySelector('h1 span[property="v:itemreviewed"]'),
    );
    if (title.isEmpty) return null;

    final info = document.querySelector('#info');
    final infoText = info?.text ?? '';
    final celebrities = _parseInfoCelebrities(info);

    return DoubanMovieDetailEntity(
      id: doubanId,
      title: title,
      originalTitle: _matchLine(infoText, '又名')?.split('/').first.trim(),
      year: _firstMatch(
        document.querySelector('h1 .year')?.text ?? '',
        RegExp(r'\d{4}'),
      ),
      rating: _text(document.querySelector('strong[property="v:average"]')),
      ratingCount: _text(document.querySelector('span[property="v:votes"]')),
      genres: document
          .querySelectorAll('span[property="v:genre"]')
          .map(_text)
          .where((value) => value.isNotEmpty)
          .toList(),
      duration: _text(document.querySelector('span[property="v:runtime"]')),
      countries: _splitInfoLine(_matchLine(infoText, '制片国家/地区')),
      languages: _splitInfoLine(_matchLine(infoText, '语言')),
      releaseDate: _matchLine(infoText, '上映日期'),
      summary: _text(document.querySelector('span[property="v:summary"]')),
      poster: _imageUrl(document.querySelector('#mainpic img')),
      directors: celebrities.directors,
      writers: celebrities.writers,
      actors: _parseCastDocument(document),
      photos: _parsePhotosDocument(document),
    );
  }

  static List<String> parsePhotos(String html) {
    if (isSecurityPage(html)) return const [];
    return _parsePhotosDocument(html_parser.parse(html));
  }

  static List<String> _parsePhotosDocument(Document document) {
    final seen = <String>{};
    final photos = <String>[];

    for (final image in document.querySelectorAll(
      '.pic-col5 img, .poster-col3 img, .related-pic-bd img, #related-pic img',
    )) {
      if (image.parent?.classes.contains('related-pic-video') == true) {
        continue;
      }
      final raw = _imageUrl(image);
      if (!raw.contains('doubanio.com')) continue;
      final normalized = _largePhotoUrl(raw);
      if (normalized.isNotEmpty && seen.add(normalized)) {
        photos.add(normalized);
      }
    }
    return photos;
  }

  static List<String>? parsePhotoPage(String html) {
    if (isSecurityPage(html)) return null;
    final document = html_parser.parse(html);
    final hasPhotoStructure =
        document.querySelector(
          '.pic-col5, .poster-col3, .related-pic-bd, #related-pic',
        ) !=
        null;
    final isRecognizableEmpty =
        document.body?.text.contains('暂无图片') == true ||
        document.body?.text.contains('暂无剧照') == true;
    if (!hasPhotoStructure && !isRecognizableEmpty) return null;
    return _parsePhotosDocument(document);
  }

  static List<DoubanCelebritySimple> parseCast(String html) {
    if (isSecurityPage(html)) return const [];
    return _parseCastDocument(html_parser.parse(html));
  }

  static List<DoubanCelebritySimple> _parseCastDocument(Document document) {
    final actorElements = <Element>[];

    for (final wrapper in document.querySelectorAll('.list-wrapper')) {
      final heading = _text(wrapper.querySelector('h2'));
      if (RegExp(r'演员|Cast', caseSensitive: false).hasMatch(heading)) {
        actorElements.addAll(wrapper.querySelectorAll('.celebrity'));
      }
    }
    if (actorElements.isEmpty) {
      actorElements.addAll(
        document.querySelectorAll('#celebrities .celebrity'),
      );
    }

    final seen = <String>{};
    final actors = <DoubanCelebritySimple>[];
    for (final element in actorElements) {
      final link =
          element.querySelector('a[href*="/personage/"]') ??
          element.querySelector('a[href*="/celebrity/"]') ??
          element.querySelector('a');
      final href = link?.attributes['href'] ?? '';
      final id = _celebrityId(href);
      final name = _text(
        element.querySelector('.name a') ??
            element.querySelector('.name') ??
            link,
      );
      if (id.isEmpty || name.isEmpty || !seen.add(id)) continue;

      var avatar = _imageUrl(element.querySelector('.avatar img, img'));
      if (avatar.isEmpty) {
        final style = element.querySelector('.avatar')?.attributes['style'];
        avatar = _firstMatch(
          style ?? '',
          RegExp(r'''url\((?:['"])?([^)'"]+)'''),
          group: 1,
        );
      }
      avatar = _largeCelebrityUrl(avatar);

      final roleElement =
          element.querySelector('.role') ?? element.querySelector('.meta');
      final rawRole =
          roleElement?.attributes['title'] ?? roleElement?.text.trim() ?? '';
      final roleTitle = _firstMatch(
        rawRole,
        RegExp(r'饰\s*([^\)）/]+)'),
        group: 1,
      );

      actors.add(
        DoubanCelebritySimple(
          id: id,
          name: name,
          avatar: avatar,
          role: '演员',
          roleTitle: roleTitle,
        ),
      );
    }
    return actors;
  }

  static List<DoubanCelebritySimple>? parseCastPage(String html) {
    if (isSecurityPage(html)) return null;
    final document = html_parser.parse(html);
    final hasCastStructure =
        document.querySelector('.list-wrapper, #celebrities') != null;
    final isRecognizableEmpty =
        document.body?.text.contains('暂无演职员') == true ||
        document.body?.text.contains('暂无演员') == true;
    if (!hasCastStructure && !isRecognizableEmpty) return null;
    return _parseCastDocument(document);
  }

  static DoubanReviewPage? parseReviewPage(String html, String doubanId) {
    if (isSecurityPage(html)) return null;
    final document = html_parser.parse(html);
    final items = document.querySelectorAll('.comment-item');
    final reviews = <DoubanReviewEntity>[];
    final seen = <String>{};

    for (var index = 0; index < items.length; index++) {
      final element = items[index];
      final content = _text(
        element.querySelector('.short, .comment-content, p'),
      );
      if (content.isEmpty) continue;

      final id = element.attributes['data-cid'] ?? '$doubanId-comment-$index';
      if (!seen.add(id)) continue;
      final ratingClass =
          element.querySelector('[class*="allstar"]')?.className ?? '';
      final ratingValue = int.tryParse(
        _firstMatch(ratingClass, RegExp(r'allstar(\d+)'), group: 1),
      );
      final voteText = _text(element.querySelector('.votes'));
      final usefulCount = int.tryParse(_firstMatch(voteText, RegExp(r'\d+')));

      reviews.add(
        DoubanReviewEntity(
          id: id,
          author: _text(element.querySelector('.comment-info a')).isEmpty
              ? '豆瓣用户'
              : _text(element.querySelector('.comment-info a')),
          authorAvatar: _imageUrl(
            element.querySelector('.avatar img, .comment-avatar img'),
          ),
          rating: ratingValue == null || ratingValue <= 0
              ? null
              : ratingValue / 10,
          publishTime: _text(element.querySelector('.comment-time')),
          usefulCount: usefulCount,
          reviewUrl: 'https://movie.douban.com/subject/$doubanId/comments',
          content: content,
        ),
      );
    }

    final nextLink =
        document.querySelector('.paginator .next a') ??
        document.querySelector('a.next');
    final nextUri = Uri.tryParse(nextLink?.attributes['href'] ?? '');
    final nextStart = int.tryParse(nextUri?.queryParameters['start'] ?? '');

    final hasRecognizablePage =
        items.isNotEmpty ||
        document.querySelector('#comments, .mod-bd, .comment-list') != null ||
        document.body?.text.contains('暂无短评') == true;
    if (!hasRecognizablePage) return null;

    return DoubanReviewPage(reviews: reviews, nextStart: nextStart);
  }

  static DoubanCelebrityDetailEntity? parseCelebrityDetail(
    String html,
    String celebrityId,
  ) {
    if (isSecurityPage(html)) return null;
    final document = html_parser.parse(html);
    final content = document.querySelector('#content') ?? document.body;
    if (content == null) return null;

    final fullName = _text(
      content.querySelector('h1.subject-name') ??
          content.querySelector('h1[itemprop="name"]') ??
          content.querySelector('h1'),
    );
    if (fullName.isEmpty) return null;
    final names = _splitCelebrityName(fullName);
    final properties = <String, String>{};

    for (final item in content.querySelectorAll(
      'ul.subject-property li, .subject-property li',
    )) {
      final label = _text(
        item.querySelector('.label, .pl'),
      ).replaceAll(RegExp(r'[:：]\s*$'), '');
      final value = _text(item.querySelector('.value, .attrs'));
      if (label.isNotEmpty && value.isNotEmpty) {
        properties[label] = value;
      }
    }

    final photos = <String>{};
    for (final picture in content.querySelectorAll(
      '.subject-picture li.picture, .subject-picture [style*="url("]',
    )) {
      final style = picture.attributes['style'] ?? '';
      final url = _firstMatch(
        style,
        RegExp(r'''url\((?:['"])?([^)'"]+)'''),
        group: 1,
      );
      final normalized = _largeCelebrityPhotoUrl(url);
      if (normalized.isNotEmpty) photos.add(normalized);
    }
    for (final image in content.querySelectorAll(
      '.subject-picture img, .celebrity-photos img, #photos img',
    )) {
      final normalized = _largeCelebrityPhotoUrl(_imageUrl(image));
      if (normalized.isNotEmpty) photos.add(normalized);
    }

    final topWorks = <DoubanWorkSimple>[];
    final workIds = <String>{};
    final cooperators = <DoubanCelebritySimple>[];
    final cooperatorIds = <String>{};
    for (final section in content.querySelectorAll(
      'section, .section, .subject-mod',
    )) {
      final heading = _text(section.querySelector('h2, h3, .hd'));
      if (RegExp(r'代表作|影视作品|作品').hasMatch(heading)) {
        for (final link in section.querySelectorAll('a[href*="/subject/"]')) {
          final id = _firstMatch(
            link.attributes['href'] ?? '',
            RegExp(r'/subject/(\d+)'),
            group: 1,
          );
          if (id.isEmpty || !workIds.add(id)) continue;
          final item = _closestListItem(link) ?? link.parent ?? link;
          final title = _text(
            item.querySelector('.title, .subject-title') ?? link,
          );
          if (title.isEmpty) continue;
          final poster = _imageUrl(item.querySelector('img'));
          topWorks.add(
            DoubanWorkSimple(
              id: id,
              title: title,
              poster: _largePhotoUrl(poster),
              rating: _text(
                item.querySelector('.rating_nums, .rating-info .rating'),
              ),
              year: _firstMatch(item.text, RegExp(r'(?:19|20)\d{2}')),
              role: _text(item.querySelector('.role')),
            ),
          );
          if (topWorks.length >= 12) break;
        }
      }

      if (heading.contains('合作')) {
        for (final link in section.querySelectorAll(
          'a[href*="/personage/"], a[href*="/celebrity/"]',
        )) {
          final id = _celebrityId(link.attributes['href'] ?? '');
          if (id.isEmpty || !cooperatorIds.add(id)) continue;
          final item = _closestListItem(link) ?? link.parent ?? link;
          final name = _text(item.querySelector('.name, .title') ?? link);
          if (name.isEmpty) continue;
          cooperators.add(
            DoubanCelebritySimple(
              id: id,
              name: name,
              avatar: _largeCelebrityUrl(_imageUrl(item.querySelector('img'))),
              role: _text(item.querySelector('.role')),
            ),
          );
          if (cooperators.length >= 12) break;
        }
      }
    }

    final avatar = _largeCelebrityUrl(
      _imageUrl(
        content.querySelector(
          '.avatar-container img.avatar, .avatar img, #headline .pic img',
        ),
      ),
    );
    final summaryElement =
        content.querySelector('.subject-intro .desc .content') ??
        content.querySelector('.subject-intro .desc') ??
        content.querySelector('#intro .bd') ??
        _sectionContent(content, '人物简介');
    final summary = _text(summaryElement);

    return DoubanCelebrityDetailEntity(
      id: celebrityId,
      name: names.$1,
      nameEn: names.$2,
      avatar: avatar,
      gender: properties['性别'],
      birthDate: properties['出生日期'],
      birthPlace: properties['出生地'],
      constellation: properties['星座'],
      profession: properties['职业'],
      aka: _splitInfoLine(properties['更多中文名']),
      akaEn: _splitInfoLine(properties['更多外文名']),
      imdb: properties['IMDb编号'] ?? properties['IMDb'],
      summary: summary,
      photos: photos.toList(),
      topWorks: topWorks,
      cooperators: cooperators,
    );
  }

  static (String, String?) _splitCelebrityName(String fullName) {
    final compact = fullName.replaceAll(RegExp(r'\s+'), ' ').trim();
    final match = RegExp(r'^(.+?)(?:\s+([A-Za-z].*))?$').firstMatch(compact);
    final name = match?.group(1)?.trim() ?? compact;
    final nameEn = match?.group(2)?.trim();
    return (name, nameEn == null || nameEn.isEmpty ? null : nameEn);
  }

  static Element? _sectionContent(Element content, String headingText) {
    for (final section in content.querySelectorAll(
      'section, .section, .subject-mod',
    )) {
      final heading = _text(section.querySelector('h2, h3, .hd'));
      if (heading.contains(headingText)) {
        return section.querySelector('.bd, .intro, .desc, .content');
      }
    }
    return null;
  }

  static Element? _closestListItem(Element element) {
    Element? current = element.parent;
    while (current != null && current.localName != 'body') {
      if (current.localName == 'li' ||
          current.classes.contains('item') ||
          current.classes.contains('subject-item') ||
          current.classes.contains('celebrity-item')) {
        return current;
      }
      current = current.parent;
    }
    return null;
  }

  static _InfoCelebrities _parseInfoCelebrities(Element? info) {
    final directors = <DoubanCelebritySimple>[];
    final writers = <DoubanCelebritySimple>[];
    if (info == null) {
      return const _InfoCelebrities([], []);
    }

    for (final attrs in info.querySelectorAll('span.attrs')) {
      final previousText = attrs.previousElementSibling?.text ?? '';
      final isDirector = previousText.contains('导演');
      final isWriter = previousText.contains('编剧');
      if (!isDirector && !isWriter) continue;

      for (final link in attrs.querySelectorAll('a')) {
        final id = _celebrityId(link.attributes['href'] ?? '');
        final name = _text(link);
        if (id.isEmpty || name.isEmpty) continue;
        final person = DoubanCelebritySimple(
          id: id,
          name: name,
          role: isDirector ? '导演' : '编剧',
        );
        if (isDirector) {
          directors.add(person);
        } else {
          writers.add(person);
        }
      }
    }
    return _InfoCelebrities(directors, writers);
  }

  static String _text(Element? element) {
    return element?.text.replaceAll(RegExp(r'\s+'), ' ').trim() ?? '';
  }

  static String _imageUrl(Element? image) {
    return (image?.attributes['data-src'] ?? image?.attributes['src'] ?? '')
        .trim();
  }

  static String _largePhotoUrl(String value) {
    return value
        .replaceAll('/view/photo/sqxs/public/', '/view/photo/l/public/')
        .replaceAll('/view/photo/m/public/', '/view/photo/l/public/')
        .replaceAll('/view/photo/s/public/', '/view/photo/l/public/')
        .replaceAll(RegExp(r'\.webp$'), '.jpg');
  }

  static String _largeCelebrityUrl(String value) {
    return value
        .replaceAll('/view/personage/m/public/', '/view/personage/l/public/')
        .replaceAll('/view/celebrity/m/public/', '/view/celebrity/l/public/')
        .replaceAll('/view/personage/s/public/', '/view/personage/l/public/')
        .replaceAll('/view/celebrity/s/public/', '/view/celebrity/l/public/');
  }

  static String _largeCelebrityPhotoUrl(String value) {
    if (!value.contains('doubanio.com')) return '';
    return value
        .replaceAll('/photo/photo/', '/photo/l/')
        .replaceAll('/view/photo/m/public/', '/view/photo/l/public/')
        .replaceAll('/view/photo/s/public/', '/view/photo/l/public/')
        .replaceAll(RegExp(r'\.webp$'), '.jpg');
  }

  static String _celebrityId(String href) {
    return _firstMatch(
      href,
      RegExp(r'/(?:celebrity|personage)/(\d+)'),
      group: 1,
    );
  }

  static String _firstMatch(String value, RegExp pattern, {int group = 0}) {
    return pattern.firstMatch(value)?.group(group)?.trim() ?? '';
  }

  static String? _matchLine(String infoText, String label) {
    final match = RegExp(
      '${RegExp.escape(label)}\\s*:\\s*([^\\n]+)',
    ).firstMatch(infoText);
    final value = match?.group(1)?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  static List<String> _splitInfoLine(String? value) {
    if (value == null || value.isEmpty) return const [];
    return value
        .split('/')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
  }
}

class _InfoCelebrities {
  final List<DoubanCelebritySimple> directors;
  final List<DoubanCelebritySimple> writers;

  const _InfoCelebrities(this.directors, this.writers);
}
