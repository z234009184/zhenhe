abstract final class VideoResumePolicy {
  static bool systemControlsAllowed({
    required bool foreground,
    required bool pip,
    required bool timedPlayback,
    required bool casting,
    required bool? externalPlayback,
  }) =>
      foreground || pip || timedPlayback || casting || externalPlayback == true;

  static bool allows({
    required bool initialized,
    required bool historyEnabled,
    required bool pip,
    required bool timedPlayback,
    required bool casting,
    required bool? externalPlayback,
  }) =>
      initialized &&
      historyEnabled &&
      !pip &&
      !timedPlayback &&
      !casting &&
      externalPlayback == false;

  static String subtitle(String episode, Duration position) {
    final seconds = position.inSeconds.clamp(0, 3599999);
    final minutes = ((seconds ~/ 60) % 60).toString().padLeft(2, '0');
    final remaining = (seconds % 60).toString().padLeft(2, '0');
    final time = seconds >= 3600
        ? '${seconds ~/ 3600}:$minutes:$remaining'
        : '$minutes:$remaining';
    final label = episode.trim();
    final prefix = label.isEmpty
        ? ''
        : '${label.length > 260 ? label.substring(0, 260) : label} · ';
    return '$prefix已看 $time';
  }
}
