import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// T30 验收：移除全部 Lottie 动画与自带字体，统一使用系统字体。
void main() {
  final libFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('pubspec 不再声明 lottie、Lottie 资源目录与自带字体', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(RegExp(r'^\s+lottie:', multiLine: true).hasMatch(pubspec), isFalse);
    expect(pubspec.contains('assets/other/'), isFalse);
    expect(pubspec.contains('assets/fonts/'), isFalse);
    expect(RegExp(r'^\s+fonts:', multiLine: true).hasMatch(pubspec), isFalse);
  });

  test('Lottie 资源与字体文件已删除', () {
    expect(Directory('assets/other').existsSync(), isFalse);
    expect(Directory('assets/fonts').existsSync(), isFalse);
  });

  test('lib 不再引用 Lottie 与自定义字体', () {
    final customFont = RegExp(r"fontFamily:\s*'(?!monospace')[^']+'");
    for (final file in libFiles) {
      final source = file.readAsStringSync();
      expect(source.contains('package:lottie/'), isFalse, reason: file.path);
      expect(source.contains('Lottie'), isFalse, reason: file.path);
      expect(source.contains('assets/other/'), isFalse, reason: file.path);
      expect(
        customFont.firstMatch(source)?.group(0),
        isNull,
        reason: file.path,
      );
      for (final family in [
        'HarmonyOS_Sans',
        'DINPro',
        'DIN-BlackItalic',
        'Montserrat',
        'TTXiChaoYuanJ',
      ]) {
        expect(
          source.contains(family),
          isFalse,
          reason: '${file.path} $family',
        );
      }
    }
  });
}
