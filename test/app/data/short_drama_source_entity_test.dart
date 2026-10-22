import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ShortDramaSourceEntity', () {
    test('解析新配置并通过本地缓存往返保留解析器', () {
      final source = ShortDramaSourceEntity.fromJson({
        'id': 7,
        'code': 'primary',
        'name': '主源',
        'endpoint': 'https://example.com/api.php',
        'static_query': {'key': 'client-key', 'yuan': 2},
        'resolve_mode': 'always',
        'genre_aliases': [
          {
            'label': '都市',
            'keywords': ['都市', '职场'],
          },
        ],
        'parser': {
          'id': 8,
          'code': 'parser',
          'name': '解析器',
          'endpoint': 'https://example.com/parse',
          'static_query': {'key': 'parser-key'},
          'success_values': [200, 'ok'],
        },
      });

      final restored = ShortDramaSourceEntity.fromJson(source.toJson());

      expect(restored.code, 'primary');
      expect(restored.resolveMode, ShortDramaResolveMode.always);
      expect(restored.staticQuery['yuan'], 2);
      expect(restored.parser?.code, 'parser');
      expect(restored.parser?.staticQuery['key'], 'parser-key');
      expect(restored.genreAliases.single.label, '都市');
    });

    test('兼容旧 base_url need_parse parse_url 字段', () {
      final source = ShortDramaSourceEntity.fromJson({
        'id': 3,
        'name': '旧源',
        'base_url': 'https://example.com/legacy',
        'need_parse': true,
        'parse_url': 'https://example.com/parser?key=abc&url=',
      });

      expect(source.code, 'legacy-3');
      expect(source.endpoint, 'https://example.com/legacy');
      expect(source.resolveMode, ShortDramaResolveMode.always);
      expect(source.parser?.endpoint, 'https://example.com/parser');
      expect(source.parser?.staticQuery['key'], 'abc');
    });

    test('归一化剧名仅忽略常见空白与标点', () {
      expect(normalizeShortDramaText(' 重生：都市·归来！ '), '重生都市归来');
      expect(normalizeShortDramaText('重生都市归来'), '重生都市归来');
      expect(normalizeShortDramaText('重生都市归来2'), isNot('重生都市归来'));
    });
  });
}
