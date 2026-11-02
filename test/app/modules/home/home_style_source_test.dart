import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T23 验收：首页、筛选、更多与搜索视图样式源码检查。
void main() {
  test('首页、筛选、更多与搜索视图不含写死颜色与玻璃组件', () {
    expectStyleClean([
      'lib/app/modules/home/views',
      'lib/app/modules/home_sift/views',
      'lib/app/modules/home_more/views',
      'lib/app/modules/search/views',
    ]);
  });
}
