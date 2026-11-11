/// 最近播放的条目：只保存本机文件路径或用户输入的链接。
class LocalPlayItem {
  const LocalPlayItem({
    required this.isFile,
    required this.target,
    required this.title,
    this.positionMs = 0,
    this.updatedAtMs = 0,
  });

  final bool isFile;
  final String target;
  final String title;
  final int positionMs;
  final int updatedAtMs;

  String get storageKey => '${isFile ? 'file' : 'url'}|$target';

  LocalPlayItem copyWith({
    bool? isFile,
    String? target,
    String? title,
    int? positionMs,
    int? updatedAtMs,
  }) => LocalPlayItem(
    isFile: isFile ?? this.isFile,
    target: target ?? this.target,
    title: title ?? this.title,
    positionMs: positionMs ?? this.positionMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );

  Map<String, dynamic> toJson() => {
    'isFile': isFile,
    'target': target,
    'title': title,
    'positionMs': positionMs,
    'updatedAtMs': updatedAtMs,
  };

  static LocalPlayItem? fromJson(Object? value) {
    if (value is! Map) return null;
    final target = value['target'];
    final title = value['title'];
    if (target is! String || target.isEmpty || title is! String) return null;
    return LocalPlayItem(
      isFile: value['isFile'] == true,
      target: target,
      title: title,
      positionMs: value['positionMs'] is int ? value['positionMs'] as int : 0,
      updatedAtMs: value['updatedAtMs'] is int
          ? value['updatedAtMs'] as int
          : 0,
    );
  }
}

/// 打开播放器所需的参数。
class LocalPlayRequest {
  const LocalPlayRequest({
    required this.isFile,
    required this.target,
    required this.title,
    this.positionMs = 0,
  });

  final bool isFile;
  final String target;
  final String title;
  final int positionMs;

  LocalPlayItem toItem() => LocalPlayItem(
    isFile: isFile,
    target: target,
    title: title,
    positionMs: positionMs,
    updatedAtMs: DateTime.now().millisecondsSinceEpoch,
  );

  static LocalPlayRequest? fromArguments(Object? arguments) {
    if (arguments is LocalPlayRequest) return arguments;
    if (arguments is LocalPlayItem) {
      return LocalPlayRequest(
        isFile: arguments.isFile,
        target: arguments.target,
        title: arguments.title,
        positionMs: arguments.positionMs,
      );
    }
    return null;
  }
}
