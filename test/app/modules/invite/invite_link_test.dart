import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/utils/invite_link.dart';

void main() {
  test('规范化邀请码生成固定官网链接', () {
    expect(
      InviteLink.build(' ab23cd '),
      'https://zhenhewenyin.top/invite/?code=AB23CD',
    );
    expect(
      InviteLink.shareText('AB23CD'),
      contains(InviteLink.build('AB23CD')),
    );
    expect(InviteLink.shareText('AB23CD'), contains('自动关联邀请'));
  });

  test('拒绝缺失、无效字符和跳转注入', () {
    for (final code in [
      '',
      'ABC',
      'IO01LL',
      'AB23CD&next=https://example.com',
    ]) {
      expect(InviteLink.build(code), isNull);
      expect(InviteLink.shareText(code), isNull);
    }
  });
}
