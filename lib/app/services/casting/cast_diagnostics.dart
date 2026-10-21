import 'dart:collection';

import 'cast_models.dart';

class CastDiagnosticRecord {
  const CastDiagnosticRecord({
    required this.createdAt,
    required this.protocol,
    required this.provider,
    required this.isLive,
    required this.mimeType,
    required this.usedRelay,
    required this.elapsed,
    this.failureStage,
    this.errorCode,
    this.httpStatusClass,
  });

  final DateTime createdAt;
  final CastProtocol protocol;
  final CastProviderKind provider;
  final bool isLive;
  final String mimeType;
  final bool usedRelay;
  final Duration elapsed;
  final CastFailureStage? failureStage;
  final String? errorCode;
  final String? httpStatusClass;

  String get summary {
    final result = failureStage == null ? '成功' : '失败:${failureStage!.name}';
    return <String>[
      '投屏诊断',
      '协议=${protocol.name}',
      'Provider=${provider.name}',
      '媒体=${isLive ? '直播' : '点播'}',
      'MIME=$mimeType',
      '链路=${usedRelay ? '本地代理' : '直连'}',
      '结果=$result',
      '耗时=${elapsed.inMilliseconds}ms',
      if (httpStatusClass != null) 'HTTP=$httpStatusClass',
      if (errorCode != null) '错误码=${_safeCode(errorCode!)}',
    ].join('\n');
  }

  static String _safeCode(String value) {
    if (value.contains('://') || value.contains('?') || value.contains('=')) {
      return 'redacted_error';
    }
    return value
        .replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '')
        .substring(
          0,
          value.replaceAll(RegExp(r'[^a-zA-Z0-9_.-]'), '').length.clamp(0, 48),
        );
  }
}

class CastDiagnostics {
  CastDiagnostics({this.capacity = 20});

  final int capacity;
  final Queue<CastDiagnosticRecord> _records = Queue<CastDiagnosticRecord>();

  List<CastDiagnosticRecord> get records =>
      List<CastDiagnosticRecord>.unmodifiable(_records);
  CastDiagnosticRecord? get latest => _records.isEmpty ? null : _records.last;

  void add(CastDiagnosticRecord record) {
    _records.addLast(record);
    while (_records.length > capacity) {
      _records.removeFirst();
    }
  }
}
