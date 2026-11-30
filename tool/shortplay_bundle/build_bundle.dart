// 可复现的红果短剧双入口（分集列表 + 播放取流）单文件 JS Bundle 构建脚本。
// 用法：
//   fvm dart run tool/shortplay_bundle/build_bundle.dart \
//     --version 2.0.0 \
//     --out assets/shortplay_bundles/hongguo_playback_builtin.bundle.js

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;

const _moduleFiles = <String>[
  'sm3.js',
  'playback-signature.js',
  'playback-v5.js',
  'playback-v5-expanded.js',
  'app_source_codec.js',
  'json_int64.js',
  'episode_list_resolver.js',
  'playback_resolver.js',
];

void main(List<String> args) {
  var version = '2.0.0';
  var outPath = 'assets/shortplay_bundles/hongguo_playback_builtin.bundle.js';
  var upstreamDir = 'tool/shortplay_bundle/upstream_js';

  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--version':
        if (i + 1 < args.length) version = args[++i];
      case '--out':
        if (i + 1 < args.length) outPath = args[++i];
      case '--upstream-dir':
        if (i + 1 < args.length) upstreamDir = args[++i];
    }
  }

  final sb = StringBuffer()
    ..writeln('// SPDX-License-Identifier: GPL-3.0-only')
    ..writeln('//')
    ..writeln(
      '// zhenhe 红果短剧双入口（分集列表 + 播放取流）单文件 JS Bundle（由 build_bundle.dart 自动生成）',
    )
    ..writeln('// Bundle Version: $version')
    ..writeln('// Contract Version: 2 (100% 向后兼容 1.0.0+26112701 单入口客户端)')
    ..writeln('// 上游溯源：')
    ..writeln(
      '//   - jackotom/hongguo-drama v8.4.0–v8.5 (commits 6816bf56f6cc692158a031724e961376a0b9cdc7,',
    )
    ..writeln('//     94423cb3fb31b71c92fc30fa723cf98c01a506f9):')
    ..writeln(
      '//     src/native/{sm3,playback-signature,playback-v5,playback-device,app-source,hongguo}.js',
    )
    ..writeln(
      '//   - N3urda/hongguoTV commits 69f219ef9c (36-field Medusa v5 device envelope),',
    )
    ..writeln(
      '//     615b0c5b5e3fc5202512da6c279ba4498736bbea (episode directory completeness & fallback),',
    )
    ..writeln(
      '//     7444bb01aec7b0420740103e551c45f1f66101c9, 18c37c2afd0567520135abcae312352542f09083,',
    )
    ..writeln('//     eea73e6a45569a2cbbb9440f7cd5290c459b0b70')
    ..writeln(
      '//   - beilunyang/openhongguo (Apache-2.0): public anonymous API path conventions',
    )
    ..writeln(
      '//   - woshishiq1/drpys commit 22261adfa31435e3b3ef5a730b8a2a75bcaf1715',
    )
    ..writeln('//')
    ..writeln('(function (global) {')
    ..writeln("  'use strict';")
    ..writeln('  if (typeof global.__registerModule !== "function") {')
    ..writeln('    throw new Error("ShortplayJsRuntime shim not loaded");')
    ..writeln('  }');

  for (final name in _moduleFiles) {
    final file = File('$upstreamDir/$name');
    if (!file.existsSync()) {
      stderr.writeln('缺少上游模块文件: ${file.path}');
      exitCode = 1;
      return;
    }
    final source = file.readAsStringSync();
    if (!source.contains('SPDX-License-Identifier: GPL-3.0-only')) {
      stderr.writeln('合规检查失败：${file.path} 缺少 GPL-3.0-only SPDX 协议头');
      exitCode = 1;
      return;
    }
    sb
      ..writeln('')
      ..writeln('  // ---- module: $name ----')
      ..writeln(
        '  global.__registerModule(${jsonEncode(name)}, function (require, module, exports) {',
      )
      ..writeln(source)
      ..writeln('  });');
  }

  sb
    ..writeln('')
    ..writeln('  var __resolver = global.require("./playback_resolver");')
    ..writeln('  global.__shortplayBundle = {')
    ..writeln('    version: ${jsonEncode(version)},')
    ..writeln('    contractVersion: 2,')
    ..writeln('    capabilities: ["resolve", "fetchEpisodeList"],')
    ..writeln('    resolver: __resolver,')
    ..writeln('    resolve: __resolver.resolve,')
    ..writeln('    fetchEpisodeList: __resolver.fetchEpisodeList,')
    ..writeln('  };')
    ..writeln('})(globalThis);');

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  final content = sb.toString();
  outFile.writeAsStringSync(content);
  final sha256 = crypto.sha256.convert(utf8.encode(content)).toString();
  stdout.writeln(
    'Bundle 已生成: path=${outFile.path} version=$version bytes=${utf8.encode(content).length} sha256=$sha256',
  );
}
