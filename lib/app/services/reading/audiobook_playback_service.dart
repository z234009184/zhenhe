import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_media_kit/just_audio_media_kit.dart';

import '../media_playback_coordinator.dart';
import 'reading_store.dart';
import 'audiobook_audio_handler.dart';

/// 播放状态独立于页面，离开阅读页面后仍可在已登录账号下继续播放。
class AudiobookPlaybackService extends GetxService {
  AudiobookPlaybackService({
    required this.currentUserId,
    required this.identities,
    required this.coordinator,
    AudioPlayer? player,
  }) : _injectedPlayer = player;

  final String? Function() currentUserId;
  final Stream<String?> identities;
  final MediaPlaybackCoordinator coordinator;
  final AudioPlayer? _injectedPlayer;
  late final AudioPlayer _player;
  late final AudiobookAudioHandler handler;
  StreamSubscription<String?>? _auth;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<PlayerState>? _stateSubscription;
  Timer? _sleepTimer;
  ReadingStore? _store;
  String? _userId;
  String? _bookId;
  String? _chapterUrl;
  int _generation = 0;
  DateTime? _lastPositionSave;
  Future<void> _stopInFlight = Future<void>.value();
  bool _closing = false;
  final playing = false.obs;
  final loading = false.obs;
  final position = Duration.zero.obs;
  final duration = Duration.zero.obs;
  final speed = 1.0.obs;
  final error = ''.obs;
  final bookName = ''.obs, chapterName = ''.obs;
  Future<void> Function(int direction)? onSkip;

  @override
  void onInit() {
    super.onInit();
    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      JustAudioMediaKit.ensureInitialized();
    }
    _player = _injectedPlayer ?? AudioPlayer();
    handler = AudiobookAudioHandler(_player);
    handler.onSkip = (direction) async => onSkip?.call(direction);
    _auth = identities.listen((id) {
      if (_userId != null && id != _userId) unawaited(stop());
    });
    _positionSubscription = _player.positionStream.listen((value) {
      if (_closing) return;
      position.value = value;
      final now = DateTime.now();
      if (_lastPositionSave == null ||
          now.difference(_lastPositionSave!) >= const Duration(seconds: 5)) {
        _lastPositionSave = now;
        unawaited(_savePosition());
      }
    });
    _stateSubscription = _player.playerStateStream.listen((value) {
      if (_closing) return;
      playing.value = value.playing;
      loading.value =
          value.processingState == ProcessingState.loading ||
          value.processingState == ProcessingState.buffering;
      duration.value = _player.duration ?? Duration.zero;
      if (value.processingState == ProcessingState.completed) {
        unawaited(onSkip?.call(1) ?? pause());
      }
    });
  }

  Future<void> attach(String userId, ReadingStore store) async {
    if (currentUserId() != userId) throw StateError('有声阅读需要登录');
    if (_userId != null && _userId != userId) {
      await stop();
      if (currentUserId() != userId) throw StateError('账号已切换');
    }
    _userId = userId;
    _store = store;
  }

  Future<void> playChapter({
    required String bookId,
    required String chapterUrl,
    required String mediaUrl,
    required String title,
    required String chapter,
    required String author,
    required String cover,
    required Duration restore,
    Map<String, String> headers = const {},
    File? offlineFile,
  }) async {
    final generation = ++_generation;
    if (_userId == null || currentUserId() != _userId) {
      throw StateError('有声阅读需要登录');
    }
    final uri = Uri.tryParse(mediaUrl);
    if (offlineFile == null &&
        (uri == null ||
            !{'http', 'https'}.contains(uri.scheme) ||
            uri.host.isEmpty)) {
      throw const FormatException('音频地址不支持');
    }
    error.value = '';
    loading.value = true;
    await _player.pause();
    if (generation != _generation) return;
    final activated = await coordinator.activateAudiobook(handler);
    if (!activated || generation != _generation) {
      loading.value = false;
      throw StateError('系统媒体会话暂不可用');
    }
    try {
      if (offlineFile != null) {
        await _player.setFilePath(offlineFile.path);
      } else {
        await _player.setUrl(mediaUrl, headers: headers);
      }
      if (generation != _generation) return;
      _bookId = bookId;
      _chapterUrl = chapterUrl;
      bookName.value = title;
      chapterName.value = chapter;
      handler.setChapter(
        id: '$bookId/$chapterUrl',
        book: title,
        chapter: chapter,
        author: author,
        cover: cover,
      );
      await _player.seek(restore);
      await _savePosition();
      loading.value = false;
      unawaited(
        _player.play().catchError((Object cause) {
          if (generation == _generation && !_closing) {
            error.value = '音频播放中断，请重试';
            playing.value = false;
          }
        }),
      );
    } catch (_) {
      if (generation == _generation) {
        loading.value = false;
        error.value = '音频加载失败，请重试';
      }
      rethrow;
    }
  }

  Future<void> pause() async {
    await _player.pause();
    await _savePosition();
  }

  Future<void> resume() async {
    if (_userId == null || currentUserId() != _userId) {
      throw StateError('有声阅读需要登录');
    }
    if (!await coordinator.activateAudiobook(handler)) {
      throw StateError('系统媒体会话暂不可用');
    }
    unawaited(
      _player.play().catchError((Object _) {
        error.value = '音频播放中断，请重试';
      }),
    );
  }

  Future<void> seek(Duration value) async {
    await _player.seek(value);
    await _savePosition();
  }

  Future<void> setSpeed(double value) async {
    final target = value.clamp(0.75, 2.0);
    await _player.setSpeed(target);
    speed.value = target;
  }

  void sleepAfter(Duration? duration) {
    _sleepTimer?.cancel();
    if (duration != null) {
      _sleepTimer = Timer(duration, () => unawaited(pause()));
    }
  }

  Future<void> stop() {
    final result = _stopInFlight.then((_) => _stopNow());
    _stopInFlight = result.catchError((Object _) {});
    return result;
  }

  Future<void> _stopNow() async {
    _generation++;
    _sleepTimer?.cancel();
    await _savePosition();
    await _player.stop();
    await coordinator.deactivateAudiobook(handler);
    handler.mediaItem.add(null);
    _userId = null;
    _store = null;
    _bookId = null;
    _chapterUrl = null;
    _lastPositionSave = null;
    onSkip = null;
  }

  Future<void> _savePosition() async {
    final store = _store;
    if (store == null || _bookId == null || _chapterUrl == null) return;
    await store.write('audioPlayback', {
      'bookId': _bookId,
      'chapterUrl': _chapterUrl,
      'milliseconds': _player.position.inMilliseconds,
    });
  }

  @override
  void onClose() {
    _closing = true;
    unawaited(_close());
    super.onClose();
  }

  Future<void> _close() async {
    await stop();
    await _auth?.cancel();
    await _positionSubscription?.cancel();
    await _stateSubscription?.cancel();
    await handler.dispose();
    await _player.dispose();
  }
}
