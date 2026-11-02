import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T24 验收：详情页（不含播放器）样式源码检查。
void main() {
  test('详情页视图与控制器不含写死颜色与玻璃组件', () {
    expectStyleClean([
      'lib/app/modules/video_detail/views',
      'lib/app/modules/video_detail/controllers/video_detail_controller.dart',
    ]);
  });
}
