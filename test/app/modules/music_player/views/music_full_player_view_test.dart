import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/music_player/models/lyric_model.dart';
import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_audio_service.dart';
import 'package:zhenhe/app/modules/music_player/views/music_full_player_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
    Get.put<MusicPlayerController>(_TestPlayerController());
  });

  tearDown(Get.reset);

  Future<void> pumpPlayer(
    WidgetTester tester, {
    required Size size,
    bool disableAnimations = false,
    double textScaleFactor = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GetMaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: size,
            disableAnimations: disableAnimations,
            textScaler: TextScaler.linear(textScaleFactor),
          ),
          child: const MusicFullPlayerView(),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('点击歌词预览展开全屏并逐层返回', (tester) async {
    final controller = Get.find<MusicPlayerController>();
    controller.openFullPlayer();
    await pumpPlayer(tester, size: const Size(390, 844));
    expect(find.byType(PageView), findsNothing);
    expect(find.byTooltip('展开歌词'), findsOneWidget);
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();
    expect(controller.showFullLyrics.value, isTrue);
    expect(find.byTooltip('返回播放页'), findsOneWidget);
    await tester.tap(find.byTooltip('返回播放页'));
    await tester.pumpAndSettle();
    expect(controller.showFullLyrics.value, isFalse);
    expect(controller.showFullPlayer.value, isTrue);
    await tester.tap(find.byTooltip('收起播放器'));
    expect(controller.showFullPlayer.value, isFalse);
  });

  testWidgets('歌词页进入时定位当前歌词并随索引更新自动滚动', (tester) async {
    final controller =
        Get.find<MusicPlayerController>() as _TestPlayerController;
    controller.showLyrics(currentIndex: 18);

    await pumpPlayer(tester, size: const Size(390, 844));
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();

    final lyricsList = tester
        .widgetList<ListView>(find.byType(ListView))
        .firstWhere((list) => list.key == const ValueKey('lyrics-list'));
    final initialOffset = lyricsList.controller!.offset;
    expect(initialOffset, greaterThan(0));
    expect(find.text('歌词 18'), findsOneWidget);

    controller.currentLyricIndex.value = 28;
    await tester.pumpAndSettle();

    expect(lyricsList.controller!.offset, greaterThan(initialOffset));
    expect(find.text('歌词 28'), findsOneWidget);
  });

  testWidgets('全屏歌词从顶部开始，进入中途与末行也靠上定位', (tester) async {
    final controller =
        Get.find<MusicPlayerController>() as _TestPlayerController;
    controller.showLyrics(currentIndex: -1);
    await pumpPlayer(tester, size: const Size(390, 844));
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();

    void expectLineNearTop(int index) {
      final list = find.byKey(const ValueKey('lyrics-list'));
      final top =
          tester.getTopLeft(find.text('歌词 $index')).dy -
          tester.getTopLeft(list).dy;
      expect(top, inInclusiveRange(16, 32));
    }

    expectLineNearTop(0);
    controller.closeLyrics();
    controller.currentLyricIndex.value = 18;
    await tester.pump();
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();
    expectLineNearTop(18);
    controller.currentLyricIndex.value = 39;
    await tester.pumpAndSettle();
    expectLineNearTop(39);
    expect(tester.takeException(), isNull);
  });

  testWidgets('进度拖动仅预览，松手提交一次，加载新曲禁用旧进度', (tester) async {
    final controller =
        Get.find<MusicPlayerController>() as _TestPlayerController;
    await pumpPlayer(tester, size: const Size(390, 844));
    final finder = find.byKey(const ValueKey('player-progress'));
    final slider = tester.widget<Slider>(finder);
    slider.onChangeStart!(0.4);
    slider.onChanged!(0.6);
    await tester.pump();
    expect(controller.seeks, isEmpty);
    expect(find.text('02:24'), findsOneWidget);
    slider.onChangeEnd!(0.6);
    await tester.pump();
    expect(controller.seeks, [0.6]);
    controller.loadingTrackUid.value = 'track-1';
    await tester.pump();
    expect(tester.widget<Slider>(finder).onChanged, isNull);
    expect(find.text('00:00'), findsNWidgets(2));
  });

  testWidgets('矮屏大字体和多行歌词不溢出，换歌后重新定位', (tester) async {
    final controller =
        Get.find<MusicPlayerController>() as _TestPlayerController;
    controller.showLyrics(currentIndex: 0);
    controller.lyrics[0] = LyricLine(
      time: 0,
      text: '这是一行需要在窄屏和大字体下完整换行显示的歌词，不能被固定行高裁切',
    );
    await pumpPlayer(tester, size: const Size(320, 568), textScaleFactor: 1.8);
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byTooltip('展开歌词'));
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final text = find.textContaining('这是一行');
    expect(tester.getSize(text).height, greaterThan(100));
    controller.showLyrics(currentIndex: 20);
    await tester.pumpAndSettle();
    expect(find.text('歌词 20'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('手动浏览暂停自动滚动，结束后重新居中', (tester) async {
    final controller =
        Get.find<MusicPlayerController>() as _TestPlayerController;
    controller.showLyrics(currentIndex: 10);
    await pumpPlayer(tester, size: const Size(390, 844));
    await tester.tap(find.byTooltip('展开歌词'));
    await tester.pumpAndSettle();
    final list = tester.widget<ListView>(
      find.byKey(const ValueKey('lyrics-list')),
    );
    controller.startManualScroll();
    final offset = list.controller!.offset;
    controller.currentLyricIndex.value = 20;
    await tester.pumpAndSettle();
    expect(list.controller!.offset, offset);
    controller.endManualScroll();
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(list.controller!.offset, greaterThan(offset));
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏同时展示播放控制和歌词并适配减少动态效果', (tester) async {
    await pumpPlayer(
      tester,
      size: const Size(1100, 760),
      disableAnimations: true,
      textScaleFactor: 1.2,
    );

    expect(find.text('同步歌词'), findsOneWidget);
    expect(find.text('测试歌曲'), findsWidgets);
    expect(find.text('暂无歌词'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _TestPlayerController extends MusicPlayerController {
  final Rx<Track?> _track = Rx<Track?>(
    Track(
      uid: 'track-1',
      source: 'netease',
      title: '测试歌曲',
      artist: '测试歌手',
      album: '测试专辑',
    ),
  );
  final RxBool _playing = true.obs;
  final RxBool _loading = false.obs;
  final RxDouble _volume = 0.8.obs;
  final Rx<PlayMode> _mode = PlayMode.listLoop.obs;

  @override
  // ignore: must_call_super
  void onInit() {}

  @override
  Track? get currentTrack => _track.value;

  @override
  bool get isPlaying => _playing.value;

  @override
  bool get isLoading => _loading.value;

  @override
  Duration get duration => const Duration(minutes: 4);

  @override
  Duration get position => Duration(seconds: currentLyricIndex.value * 3);

  @override
  double get progressPercent => 0.35;

  @override
  double get volume => _volume.value;

  @override
  PlayMode get playMode => _mode.value;

  @override
  bool get isCurrentTrackFavorite {
    _playing.value;
    return false;
  }

  @override
  String get positionText => '01:24';

  @override
  String get durationText => '04:00';

  @override
  String get playModeName => '列表循环';

  @override
  Future<void> togglePlayPause() async {
    _playing.toggle();
  }

  @override
  Future<void> playPrevious() async {}

  @override
  Future<void> playNext() async {}

  final seeks = <double>[];
  @override
  Future<void> seekToPercent(double percent) async {
    seeks.add(percent);
  }

  @override
  Future<void> setVolume(double vol) async {
    _volume.value = vol;
  }

  @override
  void togglePlayMode() {}

  @override
  void toggleCurrentFavorite() {}

  void showLyrics({required int currentIndex}) {
    lyrics.assignAll(
      List.generate(
        40,
        (index) => LyricLine(time: index * 3, text: '歌词 $index'),
      ),
    );
    currentLyricIndex.value = currentIndex;
  }
}
