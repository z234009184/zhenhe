import 'package:zhenhe/app/data/video_source_entity.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rows = <Map<String, dynamic>>[
    {'name': '普通源', 'vip_only': false},
    {'name': '兼容旧数据源'},
    {'name': '会员源', 'vip_only': true},
  ];

  test('普通用户资源列表排除 VIP 专属源', () {
    final result = AppSession.filterAccessibleDefaultSourceRows(
      rows,
      isVip: false,
    );

    expect(result.map((row) => row['name']), ['普通源', '兼容旧数据源']);
  });

  test('VIP 用户包含专属源并将会员源排在普通源前', () {
    final result = AppSession.filterAccessibleDefaultSourceRows(
      rows,
      isVip: true,
    );

    expect(result.map((row) => row['name']), ['会员源', '普通源', '兼容旧数据源']);
  });

  test('VideoSourceEntity JSON 往返保留 vip_only', () {
    final source = VideoSourceEntity.fromJson(<String, dynamic>{
      'name': '会员源',
      'url': 'https://example.com/vip',
      'flag': 101,
      'vip_only': true,
    });

    expect(source.vipOnly, isTrue);
    expect(source.toJson()['vip_only'], isTrue);
  });
}
