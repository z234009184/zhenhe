/// 电视直播源的播放类型识别。
class LiveSourceType {
  static const _directVodExtensions = {
    'mp4',
    'm4v',
    'mov',
    'mkv',
    'avi',
    'webm',
    'wmv',
    'flv',
    'f4v',
    'mpg',
    'mpeg',
    '3gp',
  };

  static const _hlsExtensions = {'m3u8', 'm3u'};

  static bool isDirectVodUrl(String url) {
    final extension = _pathExtension(url);
    return extension != null && _directVodExtensions.contains(extension);
  }

  static bool isHlsUrl(String url) {
    final extension = _pathExtension(url);
    if (extension != null && _hlsExtensions.contains(extension)) return true;
    return url.toLowerCase().contains('m3u8');
  }

  static bool isLiveProtocolUrl(String url) {
    final uri = Uri.tryParse(url.trim());
    final scheme = uri?.scheme.toLowerCase();
    return scheme == 'rtmp' || scheme == 'rtsp' || scheme == 'rtp';
  }

  static bool hlsPlaylistIsVod(String playlist) {
    return playlist
        .split('\n')
        .map((line) => line.trim())
        .any((line) => line == '#EXT-X-ENDLIST');
  }

  static Uri? firstVariantPlaylistUri(String playlist, Uri baseUri) {
    final lines = playlist.split('\n').map((line) => line.trim()).toList();
    for (var index = 0; index < lines.length; index++) {
      if (!lines[index].startsWith('#EXT-X-STREAM-INF')) continue;

      for (var nextIndex = index + 1; nextIndex < lines.length; nextIndex++) {
        final candidate = lines[nextIndex];
        if (candidate.isEmpty) continue;
        if (candidate.startsWith('#')) continue;
        return baseUri.resolve(candidate);
      }
    }
    return null;
  }

  static String? _pathExtension(String url) {
    final uri = Uri.tryParse(url.trim());
    final path = (uri?.path.isNotEmpty == true ? uri!.path : url).toLowerCase();
    final lastSegment = path.split('/').last;
    final dotIndex = lastSegment.lastIndexOf('.');
    if (dotIndex < 0 || dotIndex == lastSegment.length - 1) return null;
    return lastSegment.substring(dotIndex + 1);
  }
}
