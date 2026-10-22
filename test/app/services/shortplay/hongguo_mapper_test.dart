import 'package:zhenhe/app/services/shortplay/hongguo/hongguo_mapper.dart';
import 'package:zhenhe/app/services/shortplay/shortplay_api.dart';
import 'package:flutter_test/flutter_test.dart';

const spade = 'orwsx1e/KvBRix/HUrwv93+NAsN7uQLEebwE83mOMsNhuymjow==';
const contentKey = 'cedbf8ce755de37df7acaebae7de249b';

Map<String, dynamic> mediaRow({
  required String codec,
  required String definition,
  String url = 'https://cdn.test/video.mp4',
  String? spadeValue = spade,
}) => {
  'main_url': url,
  'video_meta': {
    'codec_type': codec,
    'definition': definition,
    'vheight': int.parse(definition.replaceAll('p', '')),
  },
  'encrypt_info': {'spade_a': spadeValue},
};

void main() {
  test('目录行兼容嵌套 video_data 与分类补充字段', () {
    final series = HongguoMapper.series({
      'video_data': {
        'series_id_str': '7679367796244892696',
        'series_title': '示例短剧',
        'series_cover': 'https://img.test/cover.jpg',
        'series_intro': '剧情简介',
        'episode_cnt': '80',
        'series_status': '1',
        'category_list': [
          {'name': '都市'},
          {'name': '逆袭'},
        ],
        'category_schema':
            '[{"category_id":1,"name":"爱情"},{"category_id":2,"name":"都市"}]',
        'series_play_cnt': '12345',
      },
    });
    expect(series, isNotNull);
    expect(series!.id, '7679367796244892696');
    expect(series.title, '示例短剧');
    expect(series.episodeCount, 80);
    expect(series.status, '已完结');
    expect(series.tags, ['都市', '逆袭', '爱情']);
    expect(series.cover, Uri.parse('https://img.test/cover.jpg'));
  });

  test('目录行缺少身份或标题时跳过，重复 ID 只保留一次', () {
    final items = HongguoMapper.seriesList([
      {'series_id': '7679367796244892696', 'series_title': '一'},
      {'series_id': '7679367796244892696', 'series_title': '重复'},
      {'series_id': 'abc', 'series_title': '非法'},
      {'series_id': '7692043430955863102'},
    ]);
    expect(items.map((item) => item.title), ['一']);
  });

  test('分集按 vid_index 升序且从零基编号', () {
    final directory = HongguoMapper.directory('7679367796244892696', {
      'data': {
        'video_data': {
          'series_id_str': '7679367796244892696',
          'series_title': '示例',
          'video_list': [
            {'vid': '7679367796244892697', 'vid_index': '2', 'series_id': '1'},
            {'vid': '7679367796244892698', 'vid_index': '1', 'series_id': '1'},
            {'vid': 'bad', 'vid_index': '3'},
          ],
        },
      },
    });
    expect(directory.episodes.map((item) => item.videoId), [
      '7679367796244892698',
      '7679367796244892697',
    ]);
    expect(directory.episodes.first.index, 0);
    expect(directory.episodes.last.displayTitle, '第2集');
    expect(directory.series?.episodeCount, 2);
  });

  test('详情返回其他剧集或没有分集时拒绝', () {
    expect(
      () => HongguoMapper.directory('7679367796244892696', {
        'data': {
          'video_data': {
            'series_id': '7692043430955863102',
            'video_list': [
              {'vid': '7679367796244892698', 'vid_index': '1'},
            ],
          },
        },
      }),
      throwsA(isA<ShortplayApiException>()),
    );
    expect(
      () => HongguoMapper.directory('7679367796244892696', {
        'data': {
          'video_data': {
            'series_id': '7679367796244892696',
            'video_list': const [],
          },
        },
      }),
      throwsA(isA<ShortplayApiException>()),
    );
  });

  test('媒体映射跳过 bytevc2，保留 bytevc1 并解出密钥', () {
    final sources = HongguoMapper.media({
      'data': {
        'video_model': {
          'video_list': [
            mediaRow(codec: 'bytevc2', definition: '720p'),
            mediaRow(codec: 'bytevc1', definition: '1080p'),
          ],
        },
      },
    });
    expect(sources, hasLength(1));
    final source = sources.single;
    expect(source.codec, 'bytevc1');
    expect(source.definition, '1080p');
    expect(source.keyHex, contentKey);
    expect(source.definitions, ['1080p']);
    expect(source.url.toString(), 'https://cdn.test/video.mp4');
  });

  test('media 支持 JSON 字符串形态并按优先级选择', () {
    final sources = HongguoMapper.media({
      'data': {
        'video_model':
            '{"video_list":[{"main_url":"https://cdn.test/a.mp4","video_meta":{"codec_type":"h265","definition":"540p"},"encrypt_info":{"spade_a":"$spade"}},'
            '{"main_url":"https://cdn.test/b.mp4","video_meta":{"codec_type":"h264","definition":"720p"},"encrypt_info":{"spade_a":"$spade"}}]}',
      },
    });
    expect(sources.single.definition, '720p');
    expect(sources.single.definitions, ['720p', '540p']);
  });

  test('指定档位不存在或密钥无效时给出明确错误', () {
    final response = {
      'data': {
        'video_model': {
          'video_list': [mediaRow(codec: 'bytevc1', definition: '1080p')],
        },
      },
    };
    expect(
      () => HongguoMapper.media(response, definition: '720p'),
      throwsA(
        isA<ShortplayApiException>().having(
          (error) => error.message,
          'message',
          contains('清晰度'),
        ),
      ),
    );
    expect(
      () => HongguoMapper.media({
        'data': {
          'video_model': {
            'video_list': [
              mediaRow(
                codec: 'bytevc1',
                definition: '1080p',
                spadeValue: 'not-base64',
              ),
            ],
          },
        },
      }),
      throwsA(
        isA<ShortplayApiException>().having(
          (error) => error.message,
          'message',
          contains('密钥'),
        ),
      ),
    );
  });

  test('内容密钥解码结果与真实来源一致', () {
    expect(HongguoMapper.contentKey(spade), contentKey);
    expect(HongguoMapper.contentKey(''), isNull);
    expect(HongguoMapper.contentKey('AAAA'), isNull);
  });

  test('非法媒体地址被忽略', () {
    expect(HongguoMapper.mediaUrl('file:///tmp/a.mp4'), isNull);
    expect(HongguoMapper.mediaUrl('https://u:p@cdn.test/a.mp4'), isNull);
    expect(
      HongguoMapper.mediaUrl('aHR0cHM6Ly9jZG4udGVzdC9hLm1wNA==').toString(),
      'https://cdn.test/a.mp4',
    );
  });
}
