// 离线 Ed25519 密钥生成、manifest.json 签名与独立校验工具。
// 安全约定：
// - 私钥默认存放在仓库外 ~/.zhenhe-bundle-signing/ed25519_mvp.key（权限 0600），严禁入库；
// - 绝不向终端、日志或报告打印私钥明文，仅输出公钥 base64 与校验结果。
//
// 用法：
//   1. 生成密钥对：
//      fvm dart run tool/shortplay_bundle/sign_manifest.dart keygen [--key ~/.zhenhe-bundle-signing/ed25519_mvp.key]
//   2. 签名生成 manifest.json（双入口 v2 示例，仅落本地暂存目录）：
//      fvm dart run tool/shortplay_bundle/sign_manifest.dart sign \
//        --key ~/.zhenhe-bundle-signing/ed25519_mvp.key \
//        --bundle /tmp/zhenhe-bundle-v2-stage/2.0.0.bundle.js \
//        --version 2.0.0 \
//        --min-host 1.0.0 \
//        --contract-version 2 \
//        --capabilities resolve,fetchEpisodeList \
//        --bundle-file 2.0.0.bundle.js \
//        --bundle-url https://zhenhewenyin.top/shortplay-bundles/hongguo/2.0.0.bundle.js \
//        --out /tmp/zhenhe-bundle-v2-stage/manifest.json
//   3. 独立校验产物：
//      fvm dart run tool/shortplay_bundle/sign_manifest.dart verify \
//        --pubkey <base64_public_key> \
//        --manifest /tmp/zhenhe-bundle-v2-stage/manifest.json \
//        --bundle /tmp/zhenhe-bundle-v2-stage/2.0.0.bundle.js

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:ed25519_edwards/ed25519_edwards.dart' as ed;

String _defaultKeyPath() {
  final home = Platform.environment['HOME'] ?? '.';
  return '$home/.zhenhe-bundle-signing/ed25519_mvp.key';
}

/// Ed25519 规范化签名载荷必须保持 `version|sha256|minHostVersion`，
/// 确保与存量 `1.0.0+26112701` 客户端 100% 验签兼容。
String _canonicalPayload({
  required String version,
  required String sha256,
  required String minHostVersion,
}) => '$version|$sha256|$minHostVersion';

Map<String, String> _parseFlags(List<String> args) {
  final out = <String, String>{};
  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg.startsWith('--') && i + 1 < args.length) {
      out[arg.substring(2)] = args[++i];
    }
  }
  return out;
}

void _cmdKeygen(Map<String, String> flags) {
  final keyPath = flags['key'] ?? _defaultKeyPath();
  final keyFile = File(keyPath);
  if (keyFile.existsSync() && flags['force'] != 'true') {
    final seedBytes = base64.decode(keyFile.readAsStringSync().trim());
    final priv = ed.newKeyFromSeed(Uint8List.fromList(seedBytes));
    final pub = ed.public(priv);
    stdout.writeln('密钥文件已存在（未覆盖）: path=$keyPath');
    stdout.writeln('PUBLIC_KEY_BASE64=${base64.encode(pub.bytes)}');
    return;
  }
  final keyPair = ed.generateKey();
  final seedBytes = ed.seed(keyPair.privateKey);
  keyFile.parent.createSync(recursive: true);
  keyFile.writeAsStringSync('${base64.encode(seedBytes)}\n');
  if (!Platform.isWindows) {
    Process.runSync('chmod', ['600', keyFile.path]);
  }
  stdout.writeln('Ed25519 密钥对已生成（私钥已写入权限 600）: path=$keyPath');
  stdout.writeln('PUBLIC_KEY_BASE64=${base64.encode(keyPair.publicKey.bytes)}');
}

void _cmdSign(Map<String, String> flags) {
  final keyPath = flags['key'] ?? _defaultKeyPath();
  final bundlePath = flags['bundle'] ?? '';
  final version = flags['version'] ?? '2.0.0';
  final minHostVersion = flags['min-host'] ?? '1.0.0';
  final contractVersion = int.tryParse(flags['contract-version'] ?? '2') ?? 2;
  final capabilitiesRaw = flags['capabilities'] ?? 'resolve,fetchEpisodeList';
  final capabilities = capabilitiesRaw
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList(growable: false);
  final bundleFileName = flags['bundle-file'] ?? '$version.bundle.js';
  final bundleUrl =
      flags['bundle-url'] ??
      'https://zhenhewenyin.top/shortplay-bundles/hongguo/$bundleFileName';
  final outPath = flags['out'] ?? '';

  if (bundlePath.isEmpty || outPath.isEmpty) {
    stderr.writeln('缺少必填参数: --bundle 与 --out');
    exitCode = 2;
    return;
  }

  final keyFile = File(keyPath);
  final bundleFile = File(bundlePath);
  if (!keyFile.existsSync()) {
    stderr.writeln('私钥文件不存在: $keyPath');
    exitCode = 1;
    return;
  }
  if (!bundleFile.existsSync()) {
    stderr.writeln('Bundle 文件不存在: $bundlePath');
    exitCode = 1;
    return;
  }

  final seedBytes = base64.decode(keyFile.readAsStringSync().trim());
  final privateKey = ed.newKeyFromSeed(Uint8List.fromList(seedBytes));
  final publicKey = ed.public(privateKey);

  final bundleBytes = bundleFile.readAsBytesSync();
  final sha256Hex = crypto.sha256.convert(bundleBytes).toString();
  final canonical = _canonicalPayload(
    version: version,
    sha256: sha256Hex,
    minHostVersion: minHostVersion,
  );
  final sigBytes = ed.sign(
    privateKey,
    Uint8List.fromList(utf8.encode(canonical)),
  );
  final sigBase64 = base64.encode(sigBytes);

  final manifest = <String, dynamic>{
    'version': version,
    'contractVersion': contractVersion,
    'capabilities': capabilities,
    'bundleFile': bundleFileName,
    'bundleUrl': bundleUrl,
    'sha256': sha256Hex,
    'minHostVersion': minHostVersion,
    'signature': sigBase64,
  };

  final outFile = File(outPath);
  outFile.parent.createSync(recursive: true);
  outFile.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(manifest)}\n',
  );
  stdout.writeln(
    'Manifest 已签名生成: path=${outFile.path} version=$version '
    'contractVersion=$contractVersion capabilities=${capabilities.join("+")} '
    'bundleBytes=${bundleBytes.length} sha256=$sha256Hex '
    'pubKey=${base64.encode(publicKey.bytes)}',
  );
}

void _cmdVerify(Map<String, String> flags) {
  final pubKeyBase64 = flags['pubkey'] ?? '';
  final manifestPath = flags['manifest'] ?? '';
  final bundlePath = flags['bundle'] ?? '';

  if (pubKeyBase64.isEmpty || manifestPath.isEmpty || bundlePath.isEmpty) {
    stderr.writeln('缺少必填参数: --pubkey, --manifest, --bundle');
    exitCode = 2;
    return;
  }

  final manifest =
      jsonDecode(File(manifestPath).readAsStringSync()) as Map<String, dynamic>;
  final version = manifest['version'] as String;
  final sha256Hex = (manifest['sha256'] as String).toLowerCase();
  final minHostVersion = manifest['minHostVersion'] as String;
  final signatureBase64 = manifest['signature'] as String;
  final contractVersion = manifest['contractVersion'] ?? 1;
  final capabilities = (manifest['capabilities'] is List)
      ? (manifest['capabilities'] as List).join('+')
      : 'resolve';

  final pubKey = ed.PublicKey(base64.decode(pubKeyBase64.trim()));
  final canonical = _canonicalPayload(
    version: version,
    sha256: sha256Hex,
    minHostVersion: minHostVersion,
  );
  final sigOk = ed.verify(
    pubKey,
    Uint8List.fromList(utf8.encode(canonical)),
    Uint8List.fromList(base64.decode(signatureBase64.trim())),
  );
  if (!sigOk) {
    stderr.writeln('VERIFY_FAILED: Ed25519 签名校验失败');
    exitCode = 1;
    return;
  }

  final actualSha = crypto.sha256
      .convert(File(bundlePath).readAsBytesSync())
      .toString();
  if (actualSha != sha256Hex) {
    stderr.writeln('VERIFY_FAILED: SHA256 不匹配 (actual=$actualSha)');
    exitCode = 1;
    return;
  }

  stdout.writeln(
    'VERIFY_OK: version=$version contractVersion=$contractVersion '
    'capabilities=$capabilities minHostVersion=$minHostVersion '
    'sha256=$actualSha ed25519=valid',
  );
}

void main(List<String> args) {
  if (args.isEmpty) {
    stderr.writeln('用法: sign_manifest.dart <keygen|sign|verify> [flags]');
    exitCode = 2;
    return;
  }
  final cmd = args.first;
  final flags = _parseFlags(args.sublist(1));
  switch (cmd) {
    case 'keygen':
      _cmdKeygen(flags);
    case 'sign':
      _cmdSign(flags);
    case 'verify':
      _cmdVerify(flags);
    default:
      stderr.writeln('未知子命令: $cmd');
      exitCode = 2;
  }
}
