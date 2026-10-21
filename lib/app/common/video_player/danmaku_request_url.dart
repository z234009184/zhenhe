String? buildDanmakuRequestUrl({
  required String danmakuApiUrl,
  required String videoUrl,
}) {
  final apiUrl = danmakuApiUrl.trim();
  final sourceUrl = videoUrl.trim();
  if (apiUrl.isEmpty || sourceUrl.isEmpty) {
    return null;
  }

  final encodedUrl = Uri.encodeQueryComponent(sourceUrl);
  if (apiUrl.contains('{url}')) {
    return apiUrl.replaceAll('{url}', encodedUrl);
  }
  if (apiUrl.endsWith('=')) {
    return '$apiUrl$encodedUrl';
  }
  if (apiUrl.endsWith('?') || apiUrl.endsWith('&')) {
    return '${apiUrl}url=$encodedUrl';
  }

  final separator = apiUrl.contains('?') ? '&' : '?';
  return '$apiUrl${separator}url=$encodedUrl';
}
