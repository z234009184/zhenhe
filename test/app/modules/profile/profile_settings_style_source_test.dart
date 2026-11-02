import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T27a 验收：我的、设置、账号、隐私、关于、会员、消息、收藏、历史与下载页样式源码检查。
void main() {
  test('我的与设置相关页面不含写死颜色与玻璃组件', () {
    expectStyleClean([
      for (final module in [
        'profile',
        'setting',
        'account_security',
        'privacy',
        'privacy_security',
        'about',
        'vip',
        'message',
        'favorite',
        'history',
        'download_page',
      ]) ...[
        'lib/app/modules/$module/views',
        if (module == 'profile') 'lib/app/modules/profile/widgets',
      ],
    ]);
  });
}
