import 'dart:convert';
import 'package:zhenhe/app/data/shortplay/shortplay_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('目录保留字符串长 ID、可空封面与已有字段兼容', () {
    final a = ShortplaySeries.fromJson({
      'series_id': '9876543210987654321',
      'title': '真实剧名',
      'cover': null,
    });
    expect(a.id, '9876543210987654321');
    expect(a.cover, isNull);
    final b = ShortplaySeries.fromJson({
      'book_id': 12,
      'book_name': '第二部',
      'thumb_url': 'https://example.invalid/c.jpg',
    });
    expect(b.id, '12');
    expect(b.cover?.scheme, 'https');
  });
  test('剧集索引为零基，标题空时给出合理名称', () {
    final e = ShortplayEpisode.fromJson('s', 1, {
      'item_id': 'v2',
      'title': null,
    });
    expect(e.index, 1);
    expect(e.title, '第2集');
    expect(e.videoId, 'v2');
  });
  test('简介形式的title保留原字段，选集标题始终显示对应集数', () {
    final e = ShortplayEpisode.fromJson('s', 2, {
      'item_id': 'v3',
      'title': '接口返回的整剧简介',
    });
    expect(e.title, '接口返回的整剧简介');
    expect(e.displayTitle, '第3集');
  });
  test('临时 source 不支持 JSON 序列化且字符串不包含秘密', () {
    final source = ShortplayMediaSource(
      url: Uri.parse('https://private.invalid/sentinel-url'),
      keyHex: 'sentinel-secret-key',
      codec: 'h264',
    );
    expect(source.toString(), isNot(contains('sentinel')));
    expect(
      () => jsonEncode(source),
      throwsA(isA<JsonUnsupportedObjectError>()),
    );
  });
}
