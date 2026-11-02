import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// T22 验收：认证模块视图与组件不再写死颜色、渐变、玻璃组件和旧装饰。
void main() {
  const forbidden = [
    'Color(0x',
    'LinearGradient',
    'LiquidGlass',
    'GlassButton',
    'AppGlassBackButton',
    'withOpacity(',
    'PowerAwareLottie',
    'ear_left',
    'ear_right',
  ];

  test('认证视图与组件源码不含禁用写法', () {
    final files = [
      for (final dir in ['views', 'widgets'])
        ...Directory(
          'lib/app/modules/auth/$dir',
        ).listSync().whereType<File>().where((f) => f.path.endsWith('.dart')),
    ];
    expect(files, isNotEmpty);
    for (final file in files) {
      final source = file.readAsStringSync();
      for (final token in forbidden) {
        expect(
          source.contains(token),
          isFalse,
          reason: '${file.path} 仍包含 $token',
        );
      }
    }
  });
}
