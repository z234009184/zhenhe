import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T25 验收：短剧目录、剧集卡片与直播自定义源页面样式源码检查。
void main() {
  test('短剧目录、剧集卡片与直播自定义源不含写死颜色与玻璃组件', () {
    expectStyleClean([
      'lib/app/modules/shortplay/views/shortplay_catalog_view.dart',
      'lib/app/modules/shortplay/views/shortplay_series_tile.dart',
      'lib/app/modules/live/views/custom_live_resource.dart',
    ]);
  });
}
