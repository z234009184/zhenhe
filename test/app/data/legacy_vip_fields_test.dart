import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/data/app_config_entity.dart';
import 'package:zhenhe/app/data/user_profile_entity.dart';

/// 任务 7.1 验收：删除旧会员字段后，实体容忍旧响应且不再输出这些字段。
void main() {
  test('UserProfileEntity 忽略 cdkey 与 vip_level', () {
    final profile = UserProfileEntity.fromJson({
      'id': 'u1',
      'email': 'bob@test.local',
      'cdkey': 'OLD-KEY',
      'vip_status': true,
      'vip_expire_at': '2026-12-31T00:00:00Z',
      'vip_level': 1,
    });
    expect(profile.vipStatus, isTrue);
    expect(profile.vipExpireAt, '2026-12-31T00:00:00Z');
    final json = profile.toJson();
    expect(json.containsKey('cdkey'), isFalse);
    expect(json.containsKey('vip_level'), isFalse);
    expect(json['vip_status'], isTrue);
  });

  test('AppConfigEntity 忽略按月定价与支付类型，保留收款码', () {
    final config = AppConfigEntity.fromJson({
      'vip_price_monthly': '19',
      'vip_pay_type': 1,
      'vip_qrcode_wx': 'https://example.com/wx.png',
    });
    expect(config.vipQrcodeWx, 'https://example.com/wx.png');
    final json = config.toJson();
    expect(json.containsKey('vip_price_monthly'), isFalse);
    expect(json.containsKey('vip_pay_type'), isFalse);
    expect(json['vip_qrcode_wx'], 'https://example.com/wx.png');
  });
}
