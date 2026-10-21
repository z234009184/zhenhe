enum CastProtocol { airPlay, dlna }

enum CastProviderKind { airPlayRoutePicker, androidJupnp, dartDlna }

enum CastSessionState {
  idle,
  discovering,
  connecting,
  loading,
  playing,
  paused,
  failed,
  stopped,
}

enum CastFailureStage {
  permission,
  discovery,
  source,
  setUri,
  play,
  receiver,
  relay,
  background,
}

class CastDevice {
  const CastDevice({
    required this.id,
    required this.name,
    required this.endpoint,
    required this.provider,
    this.udn,
  });

  final String id;
  final String name;
  final String endpoint;
  final String? udn;
  final CastProviderKind provider;

  String get deduplicationKey {
    final stableUdn = udn?.trim().toLowerCase();
    if (stableUdn != null && stableUdn.isNotEmpty) return 'udn:$stableUdn';
    final uri = Uri.tryParse(endpoint);
    final host = uri?.host.toLowerCase() ?? endpoint.toLowerCase();
    return 'endpoint:$host:${name.trim().toLowerCase()}';
  }
}

class CastMediaRequest {
  const CastMediaRequest({
    required this.url,
    required this.title,
    required this.mimeType,
    required this.isLive,
    this.headers = const <String, String>{},
    this.startPosition = Duration.zero,
  });

  final String url;
  final String title;
  final String mimeType;
  final bool isLive;
  final Map<String, String> headers;
  final Duration startPosition;

  bool get needsRelay => headers.isNotEmpty;

  CastMediaRequest copyWith({String? url, Map<String, String>? headers}) {
    return CastMediaRequest(
      url: url ?? this.url,
      title: title,
      mimeType: mimeType,
      isLive: isLive,
      headers: headers ?? this.headers,
      startPosition: startPosition,
    );
  }

  static String inferMimeType(String url) {
    final path = Uri.tryParse(url)?.path.toLowerCase() ?? url.toLowerCase();
    if (path.endsWith('.m3u8')) return 'application/vnd.apple.mpegurl';
    if (path.endsWith('.mkv')) return 'video/x-matroska';
    if (path.endsWith('.webm')) return 'video/webm';
    if (path.endsWith('.ts')) return 'video/mp2t';
    if (path.endsWith('.mov')) return 'video/quicktime';
    return 'video/mp4';
  }
}

class CastPlaybackSnapshot {
  const CastPlaybackSnapshot({
    required this.state,
    this.position = Duration.zero,
  });

  final CastSessionState state;
  final Duration position;

  bool get isPlaying => state == CastSessionState.playing;
}

class CastException implements Exception {
  const CastException(this.stage, this.message, {this.code});

  final CastFailureStage stage;
  final String message;
  final String? code;

  @override
  String toString() => 'CastException($stage, $message, $code)';
}
