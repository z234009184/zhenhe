import 'dart:async';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import 'shortplay_playback_controller.dart';

/// 单个预备槽；清理失败仍持有会话，绝不绕过它再创建第三个播放器。
class ShortplayPreparedSlot {
  ShortplayPreparedSlot({required this.create});
  final ShortplayPlaybackController Function() create;
  final preview = Rxn<ShortplayPlaybackController>();
  ShortplayPlaybackController? _player;
  DateTime? _expires;
  int _generation = 0;
  Future<void>? _clearing;
  bool get occupied => _player != null || _clearing != null;

  Future<void> prepare(String episodeId, ShortplayMediaSource source) async {
    if (occupied) return;
    final generation = ++_generation;
    final player = _player = create();
    _expires = DateTime.now().add(const Duration(minutes: 3));
    await player.start(
      (_) async => source,
      autoplay: false,
      prepared: true,
      episodeId: episodeId,
    );
    if (generation != _generation || !identical(_player, player)) return;
    if (player.isPrepared) {
      preview.value = player;
    } else {
      await clear();
    }
  }

  Future<ShortplayPlaybackController?> take(
    String episodeId, {
    String? definition,
  }) async {
    final player = _player;
    if (_clearing == null &&
        player != null &&
        player.isPrepared &&
        player.renderEpisodeId.value == episodeId &&
        (definition == null || player.source.value?.definition == definition) &&
        _expires?.isAfter(DateTime.now()) == true) {
      _generation++;
      _player = null;
      preview.value = null;
      return player;
    }
    await clear();
    return null;
  }

  Future<void> clear() {
    if (_clearing != null) return _clearing!;
    _generation++;
    preview.value = null;
    final player = _player;
    if (player == null) return Future.value();
    final pending = player.stop().then((_) {
      if (identical(_player, player)) {
        _player = null;
        _expires = null;
      }
    });
    _clearing = pending;
    pending.then(
      (_) {
        if (identical(_clearing, pending)) _clearing = null;
      },
      onError: (Object e, StackTrace s) {
        if (identical(_clearing, pending)) _clearing = null;
      },
    );
    return pending;
  }
}
