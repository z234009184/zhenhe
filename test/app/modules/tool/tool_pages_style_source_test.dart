import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T27b 验收：其余工具类页面样式源码检查。
void main() {
  test('工具类页面不含写死颜色与玻璃组件', () {
    expectStyleClean([
      for (final module in [
        'timer',
        'exception',
        'unit_converter',
        'webpage',
        'super_webview',
        'tool',
        'vip_admin',
        'data_center',
        'app_lock',
        'analytics',
        'device_support',
      ])
        'lib/app/modules/$module/views',
    ]);
  });
}
