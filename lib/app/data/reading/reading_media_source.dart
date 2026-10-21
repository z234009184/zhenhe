import 'reading_source.dart';

enum ReadingMediaKind { comic, audio }

/// 媒体源单独读取，旧版文字客户端永远不会看到此表。
class ReadingMediaSource {
  const ReadingMediaSource({
    required this.kind,
    required this.textCompatibleRules,
    required this.minEngineVersion,
  });

  static const engineVersion = 2;
  final ReadingMediaKind kind;
  final ReadingSource textCompatibleRules;
  final int minEngineVersion;
  String get id => textCompatibleRules.id;
  String get name => textCompatibleRules.name;
  String get sourceUrl => textCompatibleRules.sourceUrl;
  int get version => textCompatibleRules.version;
  Map<String, String> get headers => textCompatibleRules.headers;

  factory ReadingMediaSource.fromRow(Map<String, dynamic> row) {
    final kind = ReadingMediaKind.values
        .where((value) => value.name == row['source_type'])
        .firstOrNull;
    if (kind == null) throw const FormatException('媒体书源类型不支持');
    final minimum = (row['min_engine_version'] as num?)?.toInt() ?? 1;
    if (minimum < 1 || minimum > engineVersion) {
      throw const FormatException('媒体书源需要更新版本的阅读引擎');
    }
    final definition = Map<String, dynamic>.from(row['definition'] as Map);
    final type = definition['bookSourceType'];
    if (type != (kind == ReadingMediaKind.comic ? 2 : 1)) {
      throw const FormatException('媒体书源类型与定义不符');
    }
    if (definition['bookSourceUrl'] != row['source_url']) {
      throw const FormatException('媒体书源地址与定义不符');
    }
    // 仅借用搜索、详情和目录的已验证静态规则；媒体正文走独立求值。
    final rules = ReadingSource.fromDefinition(
      {...definition, 'bookSourceType': 0},
      id: row['id'] as String,
      version: (row['version'] as num?)?.toInt() ?? 1,
    );
    return ReadingMediaSource(
      kind: kind,
      textCompatibleRules: rules,
      minEngineVersion: minimum,
    );
  }
}
