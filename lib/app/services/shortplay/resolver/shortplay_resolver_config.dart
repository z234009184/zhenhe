import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get_storage/get_storage.dart';

import '../shortplay_codec_family.dart';

/// 短剧取址服务（resolver）的开关、参数与本地快照缓存。
///
/// 取值优先级（高 -> 低）：
/// - **开关** [enabled]：编译期 `--dart-define=SHORTPLAY_RESOLVER=on|off` 强制；
///   否则取 Supabase `config` 行的 [enabledField]；再缺省为关闭。
/// - **地址** [baseUrl]：远程 [baseUrlField] > 编译期
///   `--dart-define=SHORTPLAY_RESOLVER_BASE_URL`。仅接受 `https`，唯一例外是
///   回环 `http://127.0.0.1` / `http://localhost` / `http://[::1]`（本机联调用）。
/// - **其余参数**（[primary]、[fallbackEnabled]、[timeoutMs]、[ttlSec]、[codecs]、
///   [episodesEnabled]、[prefer]）均读取远程 `config` 行，缺省或类型异常时回落默认。
///
/// 开关关闭或 `base_url` 缺失/非法时，工厂不包装取址装饰器，对象图与现版完全一致。
class ShortplayResolverConfig {
  ShortplayResolverConfig({
    String? compileTimeMode,
    String? compileTimeBaseUrl,
    void Function(String message)? log,
  }) : _compileTimeMode = compileTimeMode ?? _definedMode,
       _compileTimeBaseUrl = compileTimeBaseUrl ?? _definedBaseUrl,
       _log = log ?? debugPrint;

  /// 进程内共享实例；业务代码默认读取这里，测试可构造独立实例注入。
  static final ShortplayResolverConfig shared = ShortplayResolverConfig();

  /// GetStorage 中持久化的配置快照键名（仅保存下方 9 个白名单列）。
  static const String cacheKey = 'shortplay_resolver_config_v1';

  /// Supabase `config` 表的精确列名（对齐服务端裁剪子集 DDL）。
  static const String enabledField = 'shortplay_resolver_enabled';
  static const String primaryField = 'shortplay_resolver_primary';
  static const String fallbackEnabledField =
      'shortplay_resolver_fallback_enabled';
  static const String baseUrlField = 'shortplay_resolver_base_url';
  static const String timeoutMsField = 'shortplay_resolver_timeout_ms';
  static const String ttlSecField = 'shortplay_resolver_ttl_sec';
  static const String codecsField = 'shortplay_resolver_codecs';
  static const String episodesEnabledField =
      'shortplay_resolver_episodes_enabled';
  static const String preferField = 'shortplay_resolver_prefer';

  /// 全部白名单列名，持久化缓存时只保存这 9 列，避免混入无关字段。
  static const List<String> allFields = <String>[
    enabledField,
    primaryField,
    fallbackEnabledField,
    baseUrlField,
    timeoutMsField,
    ttlSecField,
    codecsField,
    episodesEnabledField,
    preferField,
  ];

  static const String _definedMode = String.fromEnvironment(
    'SHORTPLAY_RESOLVER',
    defaultValue: 'auto',
  );
  static const String _definedBaseUrl = String.fromEnvironment(
    'SHORTPLAY_RESOLVER_BASE_URL',
  );

  /// 默认单次取址超时（毫秒）；调用方另有 8s 总预算，实际取两者较小值。
  static const int defaultTimeoutMs = 15000;

  /// 默认客户端缓存时长字段（秒），与服务端 DDL 默认值对齐；一期仅透传保留。
  static const int defaultTtlSec = 300;

  /// 默认编码白名单：仅允许已验证可播的 h264/h265，过滤 vvc 等未知编码。
  static const List<String> defaultCodecs = <String>['h264', 'h265'];

  /// 合法编码标识：小写字母/数字/下划线，长度 2–16。
  static final RegExp _codecToken = RegExp(r'^[a-z0-9_]{2,16}$');

  final String _compileTimeMode;
  final String _compileTimeBaseUrl;
  final void Function(String) _log;

  bool? _remoteEnabled;
  String? _remotePrimary;
  bool? _remoteFallbackEnabled;
  String? _remoteBaseUrl;
  int? _remoteTimeoutMs;
  int? _remoteTtlSec;
  String? _remoteCodecs;
  bool? _remoteEpisodesEnabled;
  ShortplayResolverPrefer? _remotePrefer;
  bool _warnedMissingBaseUrl = false;

  /// 是否启用取址服务；编译期取值可强制覆盖远程开关，缺省关闭。
  bool get enabled {
    final forced = parseBool(_compileTimeMode);
    if (forced != null) return forced;
    return _remoteEnabled ?? false;
  }

  /// 生效的服务地址（去掉末尾 `/`）；null 表示未配置或地址非法。
  String? get baseUrl =>
      validBaseUrl(_remoteBaseUrl) ?? validBaseUrl(_compileTimeBaseUrl);

  /// 服务端偏好主线名称，客户端仅保留透传。
  String get primary => _remotePrimary?.trim() ?? '';

  /// 服务端是否启用备线；客户端本地旧链路始终兜底。
  bool get fallbackEnabled => _remoteFallbackEnabled ?? false;

  /// 单次取址超时（毫秒），限制在 200..60000。
  int get timeoutMs =>
      _parseInt(_remoteTimeoutMs, defaultTimeoutMs, 200, 60000);

  /// 客户端缓存时长字段（秒），限制在 60..86400；一期仅透传保留。
  int get ttlSec => _parseInt(_remoteTtlSec, defaultTtlSec, 60, 86400);

  /// 生效的编码白名单（归一后的家族名、去重、保持顺序）。
  List<String> get codecs => _parseCodecs(_remoteCodecs);

  /// 分集端点独立开关，默认关闭。
  bool get episodesEnabled => _remoteEpisodesEnabled ?? false;

  /// 选流排序策略，缺省或非法回落 [ShortplayResolverPrefer.quality]。
  ShortplayResolverPrefer get prefer =>
      _remotePrefer ?? ShortplayResolverPrefer.quality;

  /// 应用 Supabase `config` 表拉取结果；字段缺省/null/类型异常安全回落，绝不抛异常。
  void applyRemoteConfig(Map<String, dynamic>? row) {
    try {
      _remoteEnabled = parseBool(row?[enabledField]);
      _remotePrimary = _parseString(row?[primaryField]);
      _remoteFallbackEnabled = parseBool(row?[fallbackEnabledField]);
      _remoteBaseUrl = _parseString(row?[baseUrlField]);
      _remoteTimeoutMs = _parseRawInt(row?[timeoutMsField]);
      _remoteTtlSec = _parseRawInt(row?[ttlSecField]);
      final codecs = row?[codecsField];
      _remoteCodecs = codecs is String ? codecs : null;
      _remoteEpisodesEnabled = parseBool(row?[episodesEnabledField]);
      final rawPrefer = row?[preferField];
      _remotePrefer = ShortplayResolverPrefer.tryParse(rawPrefer);
      final blankPrefer = rawPrefer is String && rawPrefer.trim().isEmpty;
      if (rawPrefer != null && !blankPrefer && _remotePrefer == null) {
        _log('短剧取址 prefer 字段无效，按默认 quality 处理');
      }
    } catch (_) {
      clearRemote();
    }
    _warnedMissingBaseUrl = false;
  }

  /// 从本地 [GetStorage] 恢复上一次保存的配置快照；损坏或缺失时静默忽略。
  void restoreCache(GetStorage storage) {
    try {
      final cached = storage.read(cacheKey);
      if (cached is! Map) return;
      applyRemoteConfig(Map<String, dynamic>.from(cached));
    } catch (_) {
      clearRemote();
    }
  }

  /// 将当前远程配置白名单快照写入本地 [GetStorage]；异常静默忽略。
  Future<void> persistCache(GetStorage storage) async {
    try {
      await storage.write(cacheKey, toCacheSnapshot());
    } catch (_) {
      // 持久化失败不影响内存态生效。
    }
  }

  /// 仅导出 9 个白名单列组成的持久化快照（不含任何凭据或无关业务字段）。
  Map<String, dynamic> toCacheSnapshot() => <String, dynamic>{
    if (_remoteEnabled != null) enabledField: _remoteEnabled,
    if (_remotePrimary != null) primaryField: _remotePrimary,
    if (_remoteFallbackEnabled != null)
      fallbackEnabledField: _remoteFallbackEnabled,
    if (_remoteBaseUrl != null) baseUrlField: _remoteBaseUrl,
    if (_remoteTimeoutMs != null) timeoutMsField: _remoteTimeoutMs,
    if (_remoteTtlSec != null) ttlSecField: _remoteTtlSec,
    if (_remoteCodecs != null) codecsField: _remoteCodecs,
    if (_remoteEpisodesEnabled != null)
      episodesEnabledField: _remoteEpisodesEnabled,
    if (_remotePrefer != null) preferField: _remotePrefer!.name,
  };

  /// 清除全部远程覆写，回落编译期与默认值。
  void clearRemote() {
    _remoteEnabled = null;
    _remotePrimary = null;
    _remoteFallbackEnabled = null;
    _remoteBaseUrl = null;
    _remoteTimeoutMs = null;
    _remoteTtlSec = null;
    _remoteCodecs = null;
    _remoteEpisodesEnabled = null;
    _remotePrefer = null;
    _warnedMissingBaseUrl = false;
  }

  /// 已开启但 `base_url` 缺失/非法时记录一条 warn（每个配置周期只记一次，不含地址明文）。
  void warnIfMisconfigured() {
    if (!enabled || baseUrl != null || _warnedMissingBaseUrl) return;
    _warnedMissingBaseUrl = true;
    _log('短剧取址服务已开启但 base_url 未配置，按关闭处理');
  }

  /// 宽松解析布尔：`on/true/1` -> true，`off/false/0` -> false，其余 -> null。
  static bool? parseBool(Object? raw) {
    if (raw is bool) return raw;
    if (raw is num) {
      if (raw == 1) return true;
      if (raw == 0) return false;
      return null;
    }
    if (raw is String) {
      return switch (raw.trim().toLowerCase()) {
        'on' || 'true' || '1' => true,
        'off' || 'false' || '0' => false,
        _ => null,
      };
    }
    return null;
  }

  /// 仅接受 https，或回环地址的 http（`127.0.0.1` / `localhost` / `::1`）。
  static String? validBaseUrl(Object? raw) {
    if (raw is! String) return null;
    final text = raw.trim();
    if (text.isEmpty) return null;
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty || uri.userInfo.isNotEmpty) {
      return null;
    }
    final host = uri.host.toLowerCase();
    final loopback = const {'127.0.0.1', 'localhost', '::1'}.contains(host);
    final allowed = uri.scheme == 'https' || (uri.scheme == 'http' && loopback);
    if (!allowed) return null;
    return text.endsWith('/') ? text.substring(0, text.length - 1) : text;
  }

  /// 逗号分隔的编码白名单：任一标识非法或结果为空时整体回落默认。
  static List<String> _parseCodecs(Object? raw) {
    if (raw is! String) return defaultCodecs;
    final tokens = <String>[];
    for (final part in raw.split(',')) {
      final token = part.trim().toLowerCase();
      if (token.isEmpty) continue;
      if (!_codecToken.hasMatch(token)) return defaultCodecs;
      final canonical = ShortplayCodecFamily.canonical(token);
      if (canonical.isNotEmpty && !tokens.contains(canonical)) {
        tokens.add(canonical);
      }
    }
    return tokens.isEmpty ? defaultCodecs : List.unmodifiable(tokens);
  }

  static String? _parseString(Object? raw) {
    if (raw is! String) return null;
    final text = raw.trim();
    return text.isEmpty ? null : text;
  }

  static int? _parseRawInt(Object? raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.toInt();
    if (raw is String) return int.tryParse(raw.trim());
    return null;
  }

  static int _parseInt(int? raw, int fallback, int min, int max) {
    if (raw == null) return fallback;
    return raw.clamp(min, max);
  }
}

/// 取址选流排序策略；远程 `shortplay_resolver_prefer` 可热切换。
enum ShortplayResolverPrefer {
  /// 清晰度优先，同清晰度内 h264 优先（默认）。
  quality,

  /// h264 优先，同编码内按清晰度降序（兼容旧机）。
  compat;

  /// 解析远程字段；缺失或非法返回 null，由调用方回落默认。
  static ShortplayResolverPrefer? tryParse(Object? raw) {
    if (raw is! String) return null;
    return switch (raw.trim().toLowerCase()) {
      'quality' => quality,
      'compat' => compat,
      _ => null,
    };
  }
}
