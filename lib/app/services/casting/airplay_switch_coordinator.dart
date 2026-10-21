class AirPlayPlaybackContext<T> {
  const AirPlayPlaybackContext({
    required this.mediaUrl,
    required this.selection,
    required this.position,
  });

  final String mediaUrl;
  final T selection;
  final Duration position;
}

/// 保证先切换全局后端，再按切换前快照恢复播放上下文。
class AirPlaySwitchCoordinator {
  const AirPlaySwitchCoordinator();

  Future<void> switchAndRestore<T>({
    required AirPlayPlaybackContext<T> context,
    required Future<void> Function() pauseCurrentPlayback,
    required Future<void> Function() switchBackend,
    required Future<void> Function(AirPlayPlaybackContext<T>) restore,
  }) async {
    // 先停掉旧后端，避免 AVFoundation 恢复播放时两个播放器同时出声。
    await pauseCurrentPlayback();
    await switchBackend();
    await restore(context);
  }
}
