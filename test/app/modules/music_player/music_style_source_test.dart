import 'package:flutter_test/flutter_test.dart';

import '../../../support_style_source.dart';

/// T26 验收：音乐发现、资料库与下载管理页样式源码检查。
void main() {
  test('音乐列表页不含写死颜色与玻璃组件', () {
    expectStyleClean([
      'lib/app/modules/music_player/views/music_home_view.dart',
      'lib/app/modules/music_player/views/music_discover_view.dart',
      'lib/app/modules/music_player/views/music_library_view.dart',
      'lib/app/modules/music_player/views/mini_player_widget.dart',
      'lib/app/modules/music_player/views/music_download_view.dart',
    ]);
  });
}
