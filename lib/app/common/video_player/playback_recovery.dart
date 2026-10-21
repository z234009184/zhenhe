import 'dart:async';

import 'package:video_player/video_player.dart';

/// 保存可信的正片进度。广告等媒体断点不能成为新的续播位置。
class PlaybackProgress {
  Duration position = Duration.zero;
  Duration duration = Duration.zero;
  bool hasDiscontinuity = false;

  void reset({Duration position = Duration.zero}) {
    this.position = position;
    duration = Duration.zero;
    hasDiscontinuity = false;
  }

  void acceptSeek(Duration target) {
    position = target;
    hasDiscontinuity = false;
  }

  void observe(VideoPlayerValue value) {
    if (!value.isInitialized || value.hasError) return;
    if (value.duration <= Duration.zero ||
        value.position < Duration.zero ||
        value.position > value.duration) {
      hasDiscontinuity = position > Duration.zero;
      return;
    }

    // 允许内核毫秒级抖动，但不接受未由应用发起的大幅回退。
    if (value.position + const Duration(seconds: 1) < position ||
        value.duration < position) {
      hasDiscontinuity = true;
      return;
    }
    if (hasDiscontinuity && value.position < position) return;
    hasDiscontinuity = false;
    if (value.position > position) position = value.position;
    duration = value.duration;
  }
}

class PlaybackRecoveryCancelled implements Exception {}

/// 会话取消会唤醒等待中的任务；原生操作无法撤回，但迟到结果不得续播。
class PlaybackRecoverySession {
  final _cancelled = Completer<void>();
  bool recovering = false;
  bool restoring = false;

  bool get isCancelled => _cancelled.isCompleted;

  bool beginRecovery() {
    if (isCancelled || recovering || restoring) return false;
    recovering = true;
    return true;
  }

  void cancel() {
    if (!isCancelled) _cancelled.complete();
  }

  void checkActive() {
    if (isCancelled) throw PlaybackRecoveryCancelled();
  }

  Future<T> wait<T>(Future<T> work) async {
    checkActive();
    final result = await Future.any<T>([
      work,
      _cancelled.future.then<T>((_) => throw PlaybackRecoveryCancelled()),
    ]);
    checkActive();
    return result;
  }
}

/// video_player 的 seekTo 会乐观更新 value.position，必须另查原生位置。
/// 插件没有统一的 seekable 属性，因此以有效时长、定位命令和原生回读确认。
Future<void> resumePlaybackAt(
  VideoPlayerController controller,
  Duration target,
  PlaybackRecoverySession session, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  session.checkActive();
  final clock = Stopwatch()..start();
  Duration remaining() {
    session.checkActive();
    final result = timeout - clock.elapsed;
    if (result <= Duration.zero) throw TimeoutException('恢复播放位置超时');
    return result;
  }

  Future<T> bounded<T>(Future<T> work) =>
      session.wait(work.timeout(remaining()));

  bool ready() {
    final value = controller.value;
    return value.isInitialized &&
        !value.hasError &&
        value.duration > Duration.zero &&
        target < value.duration;
  }

  await bounded(controller.pause());
  if (!ready()) {
    final changed = Completer<void>();
    void listener() {
      if (changed.isCompleted) return;
      if (controller.value.hasError) {
        changed.completeError(StateError('播放器无法恢复位置'));
      } else if (ready()) {
        changed.complete();
      }
    }

    controller.addListener(listener);
    try {
      listener();
      await bounded(changed.future);
    } finally {
      controller.removeListener(listener);
    }
  }

  session.checkActive();
  await bounded(controller.seekTo(target));
  while (true) {
    session.checkActive();
    if (!ready()) throw StateError('恢复期间播放时长或状态发生变化');
    final actual = await bounded(controller.position);
    if (actual != null &&
        actual >= Duration.zero &&
        actual < controller.value.duration &&
        (actual - target).abs() <= const Duration(seconds: 1) &&
        (target <= const Duration(seconds: 1) || actual > Duration.zero)) {
      break;
    }
    // 有界轮询原生定位结果，避免仅凭 Future 完成或固定延迟认定定位成功。
    await bounded(Future<void>.delayed(const Duration(milliseconds: 100)));
  }
  session.checkActive();
  if (!ready() || controller.value.position >= controller.value.duration) {
    throw StateError('恢复位置不可用');
  }
  await bounded(controller.play());
  if (controller.value.hasError) throw StateError('恢复播放失败');
}
