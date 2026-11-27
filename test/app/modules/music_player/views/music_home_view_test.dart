import 'dart:async';

import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';

import 'package:zhenhe/app/modules/music_player/controllers/music_browse_controller.dart';
import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/music_player/models/music_navigation.dart';
import 'package:zhenhe/app/modules/music_player/models/playlist_model.dart';
import 'package:zhenhe/app/modules/music_player/models/track_model.dart';
import 'package:zhenhe/app/modules/music_player/services/music_audio_service.dart';
import 'package:zhenhe/app/modules/music_player/services/music_download_service.dart';
import 'package:zhenhe/app/modules/music_player/services/music_storage_service.dart';
import 'package:zhenhe/app/modules/music_player/views/music_home_view.dart';
import 'package:zhenhe/app/modules/music_player/views/mini_player_widget.dart';
import 'package:zhenhe/app/design/components/zh_segmented.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/music_player/widgets/music_track_tile.dart';
import 'package:zhenhe/app/modules/root/controllers/root_controller.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:zhenhe/app/modules/music_player/widgets/music_visuals.dart';
import 'package:zhenhe/app/modules/music_player/views/music_full_player_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
    Get.put<MusicStorageService>(_TestStorageService());
    Get.put<MusicDownloadService>(_TestDownloadService());
    Get.put<MusicPlayerController>(_TestMusicPlayerController());
    Get.put<MusicBrowseController>(_TestBrowseController());
    Get.put<RootController>(_TestRootController());
  });

  tearDown(Get.reset);

  Future<void> pumpMusicHomeView(
    WidgetTester tester, {
    required Size size,
    Brightness brightness = Brightness.light,
    double textScale = 1,
    bool embedded = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      GetMaterialApp(
        theme: ThemeData(
          brightness: brightness,
          extensions: [
            brightness == Brightness.dark ? ZhColors.dark : ZhColors.light,
          ],
        ),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: Material(child: MusicHomeView(embedded: embedded)),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('播放器和全屏歌词背景覆盖顶部安全区，控件仍避让状态栏', (tester) async {
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    player.showTrack();
    player.openFullPlayer();
    tester.view.padding = const FakeViewPadding(top: 54, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 54, bottom: 34);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await pumpMusicHomeView(tester, size: const Size(390, 844));

    void expectImmersiveBackground(String backTooltip) {
      final background = find.byWidgetPredicate(
        (widget) => widget is MusicAmbientBackground && widget.immersive,
      );
      expect(tester.getRect(background), const Rect.fromLTWH(0, 0, 390, 844));
      expect(
        tester.getTopLeft(find.byTooltip(backTooltip)).dy,
        greaterThanOrEqualTo(54),
      );
    }

    expectImmersiveBackground('收起播放器');
    player.openLyrics();
    await tester.pump();
    expectImmersiveBackground('返回播放页');
    expect(tester.takeException(), isNull);
  });

  testWidgets('嵌入文音页时无退出按钮、无自带迷你播放条，发现与资料库改为顶部标签', (tester) async {
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    player.showTrack();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const GetMaterialApp(
        home: Material(child: MusicHomeView(embedded: true)),
      ),
    );
    await tester.pump();

    expect(find.byTooltip('返回影视模式'), findsNothing);
    expect(find.byType(MiniPlayerWidget), findsNothing);
    expect(
      find.widgetWithText(ZhSegmented<MusicDestination>, '发现'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ZhSegmented<MusicDestination>, '资料库'),
      findsOneWidget,
    );

    await tester.tap(find.text('资料库'));
    await tester.pump();
    expect(find.text('我的资料库'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('窄屏显示发现与资料库底部导航', (tester) async {
    await pumpMusicHomeView(tester, size: const Size(390, 844));

    expect(find.text('发现'), findsOneWidget);
    expect(find.text('资料库'), findsOneWidget);
    expect(find.text('快捷入口'), findsNothing);

    await tester.tap(find.text('资料库'));
    await tester.pump();
    expect(find.text('我的资料库'), findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('音乐发现和资料库在窄屏大字体下保持可读且操作可达 $brightness', (tester) async {
      final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
      browse.showCharts();
      await pumpMusicHomeView(
        tester,
        size: const Size(320, 740),
        brightness: brightness,
        textScale: 1.8,
      );
      expect(tester.takeException(), isNull, reason: '发现页 $brightness');
      await tester.tap(find.text('资料库'));
      await tester.pump();
      expect(find.text('我的资料库'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: '资料库 $brightness');
      await tester.ensureVisible(find.text('最近播放').last);
      await tester.tap(find.text('最近播放').last);
      await tester.pump();
      expect(find.byTooltip('返回'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('文音嵌入音乐在窄屏大字体下仍可切换资料库与打开搜索', (tester) async {
    await pumpMusicHomeView(
      tester,
      size: const Size(320, 740),
      textScale: 1.8,
      embedded: true,
    );
    await tester.tap(find.text('资料库'));
    await tester.pump();
    expect(find.text('我的资料库'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('搜索音乐'));
    await tester.pump();
    expect(find.text('搜索范围'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('桌面侧栏和资料库按剩余内容宽度适应大字体', (tester) async {
    await pumpMusicHomeView(tester, size: const Size(740, 740), textScale: 1.8);
    await tester.tap(find.text('资料库'));
    await tester.pump();
    expect(find.text('我的资料库'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('宽屏使用侧边导航并保持双目的地', (tester) async {
    await pumpMusicHomeView(tester, size: const Size(1100, 760));

    expect(find.text('快捷入口'), findsOneWidget);
    expect(find.text('发现'), findsOneWidget);
    expect(find.text('资料库'), findsOneWidget);
    expect(find.text('返回影视'), findsNothing);
  });

  testWidgets('宽屏榜单与迷你播放器渲染时没有运行时断言', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    browse.showCharts();
    player.showTrack();

    await pumpMusicHomeView(tester, size: const Size(1100, 760));

    expect(find.text('测试榜单歌曲'), findsAtLeastNWidgets(2));
    expect(find.text('正在播放的歌曲'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击搜索后打开搜索页并聚焦输入框', (tester) async {
    await pumpMusicHomeView(tester, size: const Size(390, 844));

    await tester.tap(find.byIcon(CupertinoIcons.search).first);
    await tester.pump();

    expect(find.text('搜索范围'), findsOneWidget);
    final editable = tester.widget<EditableText>(find.byType(EditableText));
    expect(editable.focusNode.hasFocus, isTrue);
  });

  testWidgets('点击搜索结果后当前歌曲立即显示选中态', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    await pumpMusicHomeView(tester, size: const Size(390, 844));

    await tester.tap(find.byIcon(CupertinoIcons.search).first);
    browse.showSearchResults();
    await tester.pump();

    expect(_tileFor(tester, '第二首').isPlaying, isFalse);
    await tester.tap(find.text('第二首'));
    await tester.pump();

    expect(_tileFor(tester, '第二首').isPlaying, isTrue);
    expect(_tileFor(tester, '第一首').isPlaying, isFalse);
  });

  testWidgets('搜索点播立即展开且 Esc 依次返回歌词、播放器、搜索', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    final root = Get.find<RootController>();
    root.currentIndex.value = root.tabIds.indexOf(RootTabId.media);
    player.holdNextPlayback();
    await pumpMusicHomeView(tester, size: const Size(390, 844));
    await tester.tap(find.byIcon(CupertinoIcons.search).first);
    browse.showSearchResults();
    await tester.pump();
    await tester.tap(find.text('第二首'));
    await tester.pump();
    expect(find.byType(MusicFullPlayerView), findsOneWidget);
    expect(browse.searchFocusNode.hasFocus, isFalse);
    player.openLyrics();
    await tester.pump();
    // 模拟应用外层 unFocusGlobal 把焦点移出音乐子树。
    final externalFocus = FocusNode();
    addTearDown(externalFocus.dispose);
    FocusScope.of(Get.context!).requestFocus(externalFocus);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(player.showFullLyrics.value, isFalse);
    expect(player.showFullPlayer.value, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(player.showFullPlayer.value, isFalse);
    expect(browse.isSearchVisible.value, isTrue);
    player.completeHeldPlayback();
    await tester.pump();
    expect(player.showFullPlayer.value, isFalse);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(browse.isSearchVisible.value, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Android 返回依次收起歌词、播放器、搜索，弹窗先关闭', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    final root = Get.find<RootController>();
    root.currentIndex.value = root.tabIds.indexOf(RootTabId.media);
    await pumpMusicHomeView(tester, size: const Size(390, 844));
    browse.showSearchResults();
    browse.isSearchVisible.value = true;
    await player.playSearchResults(browse.searchResults, 0);
    player.openLyrics();
    await tester.pump();
    final context = tester.element(find.byType(MusicFullPlayerView));
    final dialog = showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(content: Text('测试弹窗')),
    );
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await dialog;
    expect(player.showFullLyrics.value, isTrue);
    expect(root.handleBackPressed(), isFalse);
    expect(player.showFullLyrics.value, isFalse);
    expect(root.handleBackPressed(), isFalse);
    expect(player.showFullPlayer.value, isFalse);
    expect(root.handleBackPressed(), isFalse);
    expect(browse.isSearchVisible.value, isFalse);
    expect(player.isPlaying, isTrue);
  });

  testWidgets('播放全部同样展开并保留搜索结果', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    await pumpMusicHomeView(tester, size: const Size(390, 844));
    browse.showSearchResults();
    browse.isSearchVisible.value = true;
    await tester.pump();
    await tester.tap(find.text('播放全部'));
    await tester.pump();
    expect(player.showFullPlayer.value, isTrue);
    expect(player.currentTrack?.title, '第一首');
    player.closeFullPlayer();
    await tester.pump();
    expect(browse.isSearchVisible.value, isTrue);
    expect(browse.searchResults.length, 2);
  });

  testWidgets('搜索结果歌曲从加载态切换为正在播放态', (tester) async {
    final browse = Get.find<MusicBrowseController>() as _TestBrowseController;
    final player =
        Get.find<MusicPlayerController>() as _TestMusicPlayerController;
    player.holdNextPlayback();
    await pumpMusicHomeView(tester, size: const Size(390, 844));

    await tester.tap(find.byIcon(CupertinoIcons.search).first);
    browse.showSearchResults();
    await tester.pump();
    await tester.tap(find.text('第二首'));
    await tester.pump();

    expect(_tileFor(tester, '第二首').isLoading, isTrue);
    expect(find.textContaining('正在加载'), findsWidgets);

    player.completeHeldPlayback();
    await tester.pump();

    expect(_tileFor(tester, '第二首').isLoading, isFalse);
    expect(_tileFor(tester, '第二首').isPlaybackActive, isTrue);
    expect(find.textContaining('正在播放'), findsWidgets);
  });
}

MusicTrackTile _tileFor(WidgetTester tester, String title) {
  return tester
      .widgetList<MusicTrackTile>(find.byType(MusicTrackTile))
      .firstWhere((tile) => tile.track.title == title);
}

class _TestBrowseController extends MusicBrowseController {
  @override
  // ignore: must_call_super
  void onInit() {
    hotChart.value = {'name': '热歌榜', 'songs': <Map<String, dynamic>>[]};
  }

  @override
  Map<String, bool> get enabledSources => const {
    'netease': true,
    'qq': true,
    'kuwo': true,
    'joox': true,
  };

  @override
  List<Track> get favorites => const [];

  @override
  List<Track> get playHistory => const [];

  @override
  List<Playlist> get playlists => const [];

  @override
  List<String> get searchHistory => const [];

  @override
  Future<void> loadCharts() async {}

  void showCharts() {
    final chart = {
      'name': '测试榜单',
      'songs': <Map<String, dynamic>>[
        {'title': '测试榜单歌曲', 'artist': '测试榜单歌手'},
      ],
    };
    hotChart.value = chart;
    newChart.value = chart;
    soaringChart.value = chart;
    originalChart.value = chart;
  }

  void showSearchResults() {
    searchKeyword.value = '测试';
    searchResults.assignAll([
      Track(
        uid: 'search-track-1',
        source: 'netease',
        title: '第一首',
        artist: '歌手一',
      ),
      Track(uid: 'search-track-2', source: 'kuwo', title: '第二首', artist: '歌手二'),
    ]);
  }
}

class _TestMusicPlayerController extends MusicPlayerController {
  final Rx<Track?> _track = Rx<Track?>(null);
  final RxBool _playing = false.obs;
  final RxBool _loading = false.obs;
  final RxDouble _progress = 0.0.obs;
  Completer<void>? _heldPlayback;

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
  double get progressPercent => _progress.value;

  @override
  Duration get duration => const Duration(minutes: 4);
  @override
  String get positionText => '01:24';
  @override
  String get durationText => '04:00';
  @override
  double get volume => _progress.value;
  @override
  PlayMode get playMode {
    _playing.value;
    return PlayMode.listLoop;
  }

  @override
  String get playModeName => '列表循环';
  @override
  bool get isCurrentTrackFavorite {
    _playing.value;
    return false;
  }

  void showTrack() {
    _track.value = Track(
      uid: 'playing-track',
      source: 'netease',
      title: '正在播放的歌曲',
      artist: '测试歌手',
    );
    _playing.value = true;
    _progress.value = 0.35;
  }

  @override
  Future<void> playCollection(
    MusicCollectionKind kind,
    List<Track> tracks,
    int index, {
    String? playlistId,
  }) async {
    loadingTrackUid.value = tracks[index].uid;
    _track.value = tracks[index];
    if (_heldPlayback != null) {
      await _heldPlayback!.future;
    }
    _playing.value = true;
    loadingTrackUid.value = null;
  }

  void holdNextPlayback() {
    _heldPlayback = Completer<void>();
  }

  void completeHeldPlayback() {
    _heldPlayback?.complete();
    _heldPlayback = null;
  }
}

class _TestStorageService extends MusicStorageService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _TestDownloadService extends MusicDownloadService {
  @override
  // ignore: must_call_super
  void onInit() {}
}

class _TestRootController extends RootController {
  _TestRootController() : super(tabs: buildRootTabIds());

  @override
  // ignore: must_call_super
  void onInit() {}
}
