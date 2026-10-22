import 'dart:async';

import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/music_player/models/lyric_model.dart';
import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_api_service.dart';
import 'package:zhenhe/app/modules/music_player/services/music_audio_service.dart';
import 'package:zhenhe/app/modules/music_player/services/music_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Api api;
  late _Audio audio;
  late MusicPlayerController controller;
  setUp(() {
    Get.testMode = true;
    api = _Api();
    audio = _Audio();
    Get.put<MusicApiService>(api);
    Get.put<MusicAudioService>(audio);
    Get.put<MusicStorageService>(_Storage());
    controller = Get.put(MusicPlayerController());
  });
  tearDown(Get.reset);

  test('搜索点击立即展开、快照队列且迟到完成不会重新展开', () async {
    final tracks = [_track('1'), _track('2')];
    final pending = controller.playSearchResults(tracks, 1);
    expect(controller.showFullPlayer.value, isTrue);
    expect(controller.currentTrack?.uid, '2');
    expect(controller.isPreparingTrack, isTrue);
    expect(controller.canSeek, isFalse);
    tracks.add(_track('3'));
    expect(controller.playlist, hasLength(2));
    controller.closeFullPlayer();
    await Future<void>.delayed(Duration.zero);
    api.complete('2');
    await pending;
    expect(controller.showFullPlayer.value, isFalse);
    expect(controller.isPreparingTrack, isFalse);
    expect(audio.played, ['2']);
  });

  test('快速切歌忽略旧详情与旧错误，重试当前歌曲不改变队列', () async {
    final tracks = [_track('1'), _track('2')];
    final first = controller.playSearchResults(tracks, 0);
    await Future<void>.delayed(Duration.zero);
    final second = controller.playSearchResults(tracks, 1);
    await Future<void>.delayed(Duration.zero);
    api.complete('2', fail: true);
    await second;
    expect(controller.playbackError.value, isNotNull);
    expect(controller.isLoading, isFalse);
    final retry = controller.retryCurrentTrack();
    await Future<void>.delayed(Duration.zero);
    api.complete('2');
    await retry;
    api.complete('1', fail: true);
    await first;
    expect(controller.currentTrack?.uid, '2');
    expect(controller.playbackError.value, isNull);
    expect(controller.playlist.map((t) => t.uid), ['1', '2']);
    expect(controller.currentIndex.value, 1);
    expect(audio.played, ['2']);
  });

  test('关闭控制器后详情返回不能播放或重新展开', () async {
    final pending = controller.playSearchResults([_track('1')], 0);
    await Future<void>.delayed(Duration.zero);
    controller.closeFullPlayer();
    Get.delete<MusicPlayerController>();
    api.complete('1');
    await pending;
    expect(audio.played, isEmpty);
    expect(controller.showFullPlayer.value, isFalse);
  });

  testWidgets('手动歌词浏览仍更新高亮，三秒后恢复跟随，回到前奏清除高亮', (tester) async {
    controller.lyrics.assignAll([
      LyricLine(time: 5, text: '第一行'),
      LyricLine(time: 10, text: '第二行'),
    ]);
    controller.startManualScroll();
    audio.position.value = const Duration(seconds: 11);
    await tester.pump();
    expect(controller.currentLyricIndex.value, 1);
    expect(controller.isManualScrolling.value, isTrue);
    controller.endManualScroll();
    await tester.pump(const Duration(seconds: 3));
    expect(controller.isManualScrolling.value, isFalse);
    audio.position.value = Duration.zero;
    await tester.pump();
    expect(controller.currentLyricIndex.value, -1);
  });

  test('歌词和播放器逐层返回不会停止音频', () {
    controller.openFullPlayer();
    controller.openLyrics();
    expect(controller.dismissPlayerLayer(), isTrue);
    expect(controller.showFullLyrics.value, isFalse);
    expect(controller.showFullPlayer.value, isTrue);
    expect(controller.dismissPlayerLayer(), isTrue);
    expect(controller.showFullPlayer.value, isFalse);
    expect(controller.dismissPlayerLayer(), isFalse);
    expect(audio.stops, 0);
  });
}

Track _track(String id) =>
    Track(uid: id, source: 'netease', title: '歌曲$id', artist: '歌手');

class _Api extends MusicApiService {
  final pending = <String, Completer<void>>{};
  @override
  Future<void> loadTrackDetails(Track track) async {
    final completer = Completer<void>();
    pending[track.uid] = completer;
    await completer.future;
    track.audioUrl = 'https://example.test/${track.uid}.mp3';
  }

  void complete(String uid, {bool fail = false}) {
    final completer = pending.remove(uid)!;
    if (fail) {
      completer.completeError(StateError('测试失败'));
    } else {
      completer.complete();
    }
  }
}

class _Audio extends MusicAudioService {
  @override
  void setPlayMode(PlayMode mode) {
    playMode.value = mode;
  }

  final played = <String>[];
  int stops = 0;
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  // ignore: must_call_super
  void onClose() {}
  @override
  Future<void> prepareTrack(Track track) async {
    currentTrack.value = track;
    position.value = Duration.zero;
    duration.value = Duration.zero;
  }

  @override
  Future<void> play(String url, {Track? track}) async {
    played.add(track!.uid);
    duration.value = const Duration(minutes: 4);
    isPlaying.value = true;
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

class _Storage extends MusicStorageService {
  @override
  // ignore: must_call_super
  void onInit() {}
  @override
  String getPlayMode() => 'list';
  @override
  void addPlayHistory(Track track) {}
}
