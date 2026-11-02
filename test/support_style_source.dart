import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 阶段 4 样式源码检查：视图不再写死颜色、玻璃组件；渐变只允许 scrim 压暗或品牌色渐变。
const _forbidden = ['Color(0x', 'withOpacity(', 'LiquidGlass', 'GlassButton'];

// 前面不能紧跟字母，避免把 AppColors / ZhColors 误判为 Material 颜色。
final _namedColor = RegExp(r'(?<![A-Za-z])Colors\.(?!transparent\b)[a-zA-Z]+');

void expectStyleClean(List<String> paths) {
  final files = <File>[
    for (final path in paths)
      if (FileSystemEntity.isDirectorySync(path))
        ...Directory(path)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))
      else
        File(path),
  ];
  expect(files, isNotEmpty);
  for (final file in files) {
    final source = file.readAsStringSync();
    for (final token in _forbidden) {
      expect(
        source.contains(token),
        isFalse,
        reason: '${file.path} 仍包含 $token',
      );
    }
    final named = _namedColor.firstMatch(source);
    expect(named, isNull, reason: '${file.path} 仍包含 ${named?.group(0)}');
    for (final match in RegExp(r'LinearGradient\(').allMatches(source)) {
      final window = source.substring(
        match.start,
        (match.start + 400).clamp(0, source.length),
      );
      expect(
        window.contains('scrim') || window.contains('brand'),
        isTrue,
        reason: '${file.path} 的渐变须使用 ZhColors.scrim 或 brand',
      );
    }
  }
}
