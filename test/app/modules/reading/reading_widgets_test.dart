import 'dart:io';
import 'dart:async';
import 'package:zhenhe/app/data/reading/reading_book.dart';
import 'package:zhenhe/app/data/reading/reading_source.dart';
import 'package:zhenhe/app/data/reading/reading_library.dart';
import 'package:zhenhe/app/data/reading/reading_speech.dart';
import 'package:zhenhe/app/modules/reading/views/reading_pagination.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_session.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_reader_controller.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_detail_controller.dart';
import 'package:zhenhe/app/modules/reading/controllers/reading_search_controller.dart';
import 'package:zhenhe/app/modules/reading/views/reading_pages.dart';
import 'package:zhenhe/app/modules/reading/views/reading_reader_view.dart';
import 'package:zhenhe/app/modules/reading/views/reading_page_transition.dart';
import 'package:zhenhe/app/modules/reading/views/reading_style.dart';
import 'package:zhenhe/app/modules/reading/views/reading_widgets.dart';
import 'package:zhenhe/app/modules/reading/views/reading_text_layout.dart';
import 'package:zhenhe/app/services/reading/reading_store.dart';
import 'package:zhenhe/app/services/reading/reading_engine.dart';
import 'package:zhenhe/app/services/reading/reading_tts_service.dart';
import 'package:zhenhe/app/services/media_playback_coordinator.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/design/components/zh_navigation_bar.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart';
import '../../services/reading/reading_source_test.dart' show sourceFixture;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  ReadingSession? session;
  const book = ReadingBook(
    sourceId: 'source',
    url: 'https://books.example/book',
    name: '山间来信',
    author: '测试作者',
  );
  const chapter = ReadingChapter(
    name: '第一章 山间来信',
    url: 'https://books.example/c1',
  );
  setUp(() {
    Get.testMode = true;
    session = null;
  });
  tearDown(() async {
    await session?.persistLibrary();
    Get.reset();
  });
  Future<void> prepare(WidgetTester tester, {ReadingEngine? engine}) async {
    final store = _WidgetStore();
    await store.write('library', {
      'entries': [
        ReadingEntry(
          book: book,
          chapters: [chapter],
          onShelf: true,
          position: const ReadingPosition(
            chapterUrl: 'https://books.example/c1',
            paragraph: 3,
          ),
          cachedVersions: {chapter.url: 1},
        ).toJson(),
      ],
    });
    await store.cacheChapter(
      'source',
      1,
      chapter.url,
      List.generate(
        80,
        (i) => '第$i段 ${'这是一段自编正文，用于验证阅读排版与位置恢复。' * 5}',
      ).join('\n'),
    );
    session = Get.put<ReadingSession>(
      ReadingSession(
        userId: 'widget',
        openStore: () async => store,
        loader: () async => [],
        currentUserId: () => 'widget',
        identities: const Stream.empty(),
        engine: engine,
      ),
    );
    Get.put<ReadingTtsService>(
      ReadingTtsService(
        currentUserId: () => 'widget',
        identities: const Stream.empty(),
        openStore: (_) async => store,
        coordinator: MediaPlaybackCoordinator(isMobilePlatform: false),
      ),
    );
    await session!.ready;
  }

  Widget app(
    Widget home,
    Brightness brightness, {
    double scale = 1,
    double keyboardInset = 0,
    bool reduceMotion = false,
  }) => GetMaterialApp(
    theme: ThemeData(brightness: brightness),
    home: MediaQuery(
      data: MediaQueryData(
        textScaler: TextScaler.linear(scale),
        viewInsets: EdgeInsets.only(bottom: keyboardInset),
        disableAnimations: reduceMotion,
      ),
      child: home,
    ),
  );
  testWidgets('嵌入文音 Tab 时阅读首页无标题栏与返回按钮', (tester) async {
    await prepare(tester);
    await tester.pumpWidget(
      app(const ReadingHomeView(embedded: true), Brightness.dark),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ZhNavigationBar), findsNothing);
    expect(find.byTooltip('返回'), findsNothing);
    expect(find.text('留一段时间，给下一页。'), findsOneWidget);
  });

  testWidgets('独立路由打开的阅读首页保留标题栏', (tester) async {
    await prepare(tester);
    await tester.pumpWidget(app(const ReadingHomeView(), Brightness.dark));
    await tester.pumpAndSettle();
    expect(find.byType(ZhNavigationBar), findsOneWidget);
  });

  testWidgets('首页覆盖明暗模式、窄宽屏和大字号', (tester) async {
    await prepare(tester);
    for (final brightness in Brightness.values) {
      ThemeManager.currentBrightness.value = brightness;
      for (final width in [320.0, 1200.0]) {
        tester.view.reset();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 1000);
        await tester.pumpWidget(
          app(
            const ReadingHomeView(),
            brightness,
            scale: width == 320 ? 1.6 : 1,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$brightness $width');
        expect(find.text('我的书架 · 1'), findsOneWidget);
        final heights = ['找一本书', '书源', '离线下载']
            .map(
              (label) => tester
                  .getSize(find.widgetWithText(FilledButton, label))
                  .height,
            )
            .toSet();
        expect(heights.length, 1, reason: '入口操作高度保持一致');
      }
    }
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('离线阅读清理入口位于导航栏右侧，保留确认弹窗', (tester) async {
    await prepare(tester);
    tester.view.devicePixelRatio = 1;
    for (final width in [320.0, 1200.0]) {
      for (final brightness in Brightness.values) {
        tester.view.physicalSize = Size(width, 650);
        await tester.pumpWidget(app(const ReadingDownloadsView(), brightness));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final action = find.byTooltip('清理正文缓存');
        expect(action, findsOneWidget);
        final title = find.text('离线阅读');
        expect(
          tester.getTopLeft(action).dy,
          lessThan(tester.getTopLeft(title).dy + 72),
        );
        expect(
          tester.getTopLeft(action).dx,
          greaterThan(tester.getTopLeft(title).dx),
        );
        expect(find.widgetWithText(TextButton, '清理正文缓存'), findsNothing);
        await tester.tap(action);
        await tester.pumpAndSettle();
        expect(find.text('清理正文缓存？'), findsOneWidget);
        expect(
          tester.widget<Text>(find.text('清理正文缓存？')).style?.color,
          brightness == Brightness.dark ? Colors.white : Colors.black,
        );
        await tester.tap(find.text('取消'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
    tester.view.reset();
  });

  testWidgets('书源管理使用柔和配色，刷新位于导航栏右侧', (tester) async {
    await prepare(tester);
    session!.sources.add(
      ReadingSource.fromDefinition(sourceFixture(), id: 'source'),
    );
    tester.view.devicePixelRatio = 1;
    for (final width in [320.0, 1200.0]) {
      for (final brightness in Brightness.values) {
        tester.view.physicalSize = Size(width, 800);
        await tester.pumpWidget(
          app(
            const ReadingSourcesView(),
            brightness,
            scale: width == 320 ? 1.5 : 1,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        final refresh = find.byTooltip('刷新书源');
        expect(refresh, findsOneWidget);
        expect(
          tester.getTopLeft(refresh).dx,
          greaterThan(tester.getTopLeft(find.text('书源管理')).dx),
        );
        expect(find.widgetWithText(FilledButton, '刷新书源'), findsNothing);
        expect(
          tester.widget<ReadingShell>(find.byType(ReadingShell)).bookStyle,
          isTrue,
        );
        final colors = ReadingColors.of(
          tester.element(find.byType(ReadingShell)),
        );
        expect(colors.background, isNot(const Color(0xff000000)));
        expect(find.text('当前云端快照 · 1 个可用书源'), findsOneWidget);
      }
    }
    await tester.tap(find.byTooltip('刷新书源'));
    await tester.pumpAndSettle();
    expect(session!.sources, isEmpty);
    expect(find.text('没有已启用且兼容的书源'), findsOneWidget);
    tester.view.reset();
  });

  testWidgets('需站点登录的书源提供登录与退出操作', (tester) async {
    await prepare(tester);
    final raw = sourceFixture()
      ..['authPolicy'] = 'required'
      ..['loginUrl'] = 'https://books.example/login'
      ..['enabledCookieJar'] = true;
    session!.sources.add(ReadingSource.fromDefinition(raw, id: 'login-source'));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpWidget(app(const ReadingSourcesView(), Brightness.dark));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('站点登录选项'));
    await tester.pumpAndSettle();
    expect(find.text('登录／重新登录'), findsOneWidget);
    expect(find.text('退出站点登录'), findsOneWidget);
    tester.view.reset();
  });

  testWidgets('required 书源搜索失败显示站点登录入口', (tester) async {
    final engine = _LoginRequiredEngine();
    await prepare(tester, engine: engine);
    final source = ReadingSource.fromDefinition(
      sourceFixture()
        ..['authPolicy'] = 'required'
        ..['loginUrl'] = 'https://books.example/login'
        ..['enabledCookieJar'] = true,
      id: 'login-source',
    );
    session!.sources.add(source);
    final search = Get.put(ReadingSearchController(session!));
    await search.search('山间');
    expect(search.loginRequired[source.name], source.id);
    await tester.pumpWidget(app(const ReadingSearchView(), Brightness.light));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1 个书源未返回结果'));
    await tester.pumpAndSettle();
    expect(find.text('登录站点'), findsOneWidget);
  });

  testWidgets('空书架去找书使用首页同款主按钮', (tester) async {
    await prepare(tester);
    await session!.setShelf(book.id, false);
    await tester.pumpWidget(app(const ReadingHomeView(), Brightness.dark));
    await tester.pumpAndSettle();
    final mainAction = find.widgetWithText(FilledButton, '找一本书');
    expect(mainAction, findsOneWidget);
    final mainHeight = tester.getSize(mainAction).height;
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final shelfAction = find.widgetWithText(FilledButton, '去找书');
    expect(shelfAction, findsOneWidget);
    expect(tester.getSize(shelfAction).height, mainHeight);
    expect(
      find.descendant(
        of: shelfAction,
        matching: find.byIcon(Icons.search_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('搜索与详情采用柔和底色，详情三个操作等高', (tester) async {
    await prepare(tester);
    Get.put(ReadingDetailController(session!, book));
    Get.put(ReadingSearchController(session!));
    for (final brightness in Brightness.values) {
      for (final width in [320.0, 390.0, 1200.0]) {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          app(
            const ReadingDetailView(),
            brightness,
            scale: width == 320 ? 1.5 : 1,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('内容简介'), findsOneWidget);
        final buttons = ['继续阅读', '移出书架', '下载全书']
            .map(
              (label) => tester
                  .getSize(find.widgetWithText(FilledButton, label))
                  .height,
            )
            .toSet();
        expect(buttons.length, 1);
        expect(buttons.single, greaterThanOrEqualTo(48));
        expect(
          tester.widget<ReadingShell>(find.byType(ReadingShell)).bookStyle,
          isTrue,
        );
        await tester.pumpWidget(
          app(
            const ReadingSearchView(),
            brightness,
            scale: width == 320 ? 1.5 : 1,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text('书名、作者或你想读的故事'), findsOneWidget);
        expect(
          tester.widget<ReadingShell>(find.byType(ReadingShell)).bookStyle,
          isTrue,
        );
        final colors = ReadingColors.of(
          tester.element(find.byType(ReadingShell)),
        );
        expect(colors.background, isNot(const Color(0xff000000)));
        await tester.enterText(
          find.byKey(const ValueKey('reading-search-input')),
          '山间来信',
        );
        await tester.pump();
        expect(find.byTooltip('清空搜索'), findsOneWidget);
        await tester.tap(find.byTooltip('清空搜索'));
        await tester.pump();
        expect(
          tester
              .widget<TextField>(
                find.byKey(const ValueKey('reading-search-input')),
              )
              .controller!
              .text,
          isEmpty,
        );
      }
    }
    tester.view.physicalSize = const Size(320, 650);
    await tester.pumpWidget(
      app(
        const ReadingSearchView(),
        Brightness.dark,
        scale: 1.5,
        keyboardInset: 300,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('搜索结果滚动时介绍收起，搜索框固定在顶部', (tester) async {
    await prepare(tester);
    session!.sources.add(
      ReadingSource.fromDefinition(sourceFixture(), id: 'source'),
    );
    final search = Get.put(ReadingSearchController(session!));
    search.searched.value = true;
    search.results.assignAll(
      List.generate(
        30,
        (i) => ReadingBook(
          sourceId: 'source',
          url: 'https://books.example/book/$i',
          name: '第$i本山间来信',
          author: '测试作者',
        ),
      ),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 700);
    await tester.pumpWidget(app(const ReadingSearchView(), Brightness.dark));
    await tester.pumpAndSettle();
    search.failures['测试书源'] = '下一页请求失败';
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('1 个书源未返回结果'));
    await tester.pumpAndSettle();
    expect(find.text('下一页请求失败'), findsOneWidget);
    final field = find.byKey(const ValueKey('reading-search-input'));
    final scroll = find.byType(CustomScrollView);
    final initialTop = tester.getTopLeft(field).dy;
    expect(find.text('下一本想读的书，从这里开始。'), findsOneWidget);
    await tester.drag(scroll, const Offset(0, -380));
    await tester.pumpAndSettle();
    final pinnedTop = tester.getTopLeft(field).dy;
    expect(pinnedTop, lessThan(initialTop - 80));
    await tester.drag(scroll, const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(field).dy, closeTo(pinnedTop, 2));
    search.results.add(
      const ReadingBook(
        sourceId: 'source',
        url: 'https://books.example/book/new',
        name: '新返回的书',
        author: '测试作者',
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(field).dy, closeTo(pinnedTop, 2));
    expect(find.byType(ReadingBookTile), findsWidgets);
    expect(find.text('第0本山间来信'), findsNothing);
    expect(tester.takeException(), isNull);
    search.results.clear();
    tester.view.physicalSize = const Size(320, 650);
    await tester.pumpWidget(
      app(
        const ReadingSearchView(),
        Brightness.dark,
        scale: 1.5,
        keyboardInset: 300,
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets('朗读跨页自动跟随，同页不跳动，暂停及手动翻页不被拉回', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 700);
    final tts = Get.find<ReadingTtsService>();
    for (final mode in ['paged', 'cover', 'simulation', 'slide']) {
      await tester.pumpWidget(const SizedBox());
      tts.playing.value = false;
      await session!.setSettings(
        session!.settings.value.copyWith(readingMode: mode),
      );
      await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
      await tester.pumpAndSettle();
      tts.playing.value = true;
      tts.spokenPosition.value = ReadingSpeechPosition(
        bookId: book.id,
        chapterUrl: chapter.url,
        paragraph: 20,
        offset: 50,
      );
      await tester.pumpAndSettle();
      ReadingPage visible() => mode == 'paged'
          ? (tester
                        .widget<CustomPaint>(
                          find.byKey(const ValueKey('reading-page')),
                        )
                        .painter!
                    as ReadingPagePainter)
                .page
          : tester
                .widget<ReadingPageTransition>(
                  find.byType(ReadingPageTransition),
                )
                .current;
      expect(
        visible().fragments.any(
          (f) => f.paragraph == 20 && f.start <= 50 && f.end > 50,
        ),
        isTrue,
      );
      final samePage = visible();
      tts.spokenPosition.value = ReadingSpeechPosition(
        bookId: book.id,
        chapterUrl: chapter.url,
        paragraph: 20,
        offset: 51,
      );
      await tester.pumpAndSettle();
      expect(identical(visible(), samePage), isTrue);
      await session!.setSettings(
        session!.settings.value.copyWith(fontSize: 26),
      );
      await tester.pumpAndSettle();
      expect(
        visible().fragments.any(
          (f) => f.paragraph == 20 && f.start <= 51 && f.end > 51,
        ),
        isTrue,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      final manualPage = visible();
      tts.spokenPosition.value = ReadingSpeechPosition(
        bookId: book.id,
        chapterUrl: chapter.url,
        paragraph: 40,
      );
      await tester.pumpAndSettle();
      expect(identical(visible(), manualPage), isTrue);
      await tester.tap(find.byKey(const ValueKey('reading-page')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('回到朗读'));
      await tester.pumpAndSettle();
      expect(
        visible().fragments.any((f) => f.paragraph == 40 && f.start == 0),
        isTrue,
      );
      tts.playing.value = false;
      final pausedPage = visible();
      tts.spokenPosition.value = ReadingSpeechPosition(
        bookId: book.id,
        chapterUrl: chapter.url,
        paragraph: 60,
      );
      await tester.pumpAndSettle();
      expect(identical(visible(), pausedPage), isTrue);
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
  });

  testWidgets('滚动朗读跟随，后台和其他书籍不更新阅读位置', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'scroll'),
    );
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
    await tester.pumpAndSettle();
    final tts = Get.find<ReadingTtsService>();
    final before = reader.entry!.position!.toJson();
    tts.playing.value = true;
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: 'other',
      chapterUrl: chapter.url,
      paragraph: 30,
    );
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), before);
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: chapter.url,
      paragraph: 30,
    );
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.paragraph, greaterThan(20));
    final foreground = reader.entry!.position!.toJson();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: chapter.url,
      paragraph: 60,
    );
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), foreground);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.paragraph, greaterThan(50));
    await tester.drag(find.byType(ListView), const Offset(0, 280));
    await tester.pumpAndSettle();
    final manual = reader.entry!.position!.toJson();
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: chapter.url,
      paragraph: 70,
    );
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), manual);
    expect(tts.playing.value, isTrue);
    await tester.pumpWidget(const SizedBox());
    final closed = reader.entry!.position!.toJson();
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: chapter.url,
      paragraph: 70,
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(reader.entry!.position!.toJson(), closed);
  });

  testWidgets('朗读自动跨章，暂停后迟到的章节正文不能覆盖页面', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
    await tester.pumpAndSettle();
    const next = ReadingChapter(name: '第二章', url: 'https://books.example/c2');
    final store = await session!.openStore() as _WidgetStore;
    await store.cacheChapter(
      'source',
      1,
      next.url,
      List.generate(30, (i) => '第$i段下一章正文。' * 10).join('\n'),
    );
    session!.entries[book.id] = reader.entry!.copyWith(
      chapters: [chapter, next],
      cachedVersions: {chapter.url: 1, next.url: 1},
    );
    final tts = Get.find<ReadingTtsService>();
    tts.playing.value = true;
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: next.url,
      paragraph: 5,
    );
    await tester.pumpAndSettle();
    expect(reader.chapter.value?.url, next.url);
    tts.playing.value = false;
    await tester.pumpAndSettle();
    await reader.open(chapter);
    await tester.pumpAndSettle();
    final before = reader.entry!.position!.toJson();
    store.gatedUrl = next.url;
    store.readGate = Completer<void>();
    tts.playing.value = true;
    tts.spokenPosition.value = ReadingSpeechPosition(
      bookId: book.id,
      chapterUrl: next.url,
      paragraph: 10,
    );
    for (var i = 0; i < 5; i++) {
      await tester.pump();
    }
    expect(reader.loading.value, isTrue);
    tts.playing.value = false;
    await tester.pump();
    store.readGate!.complete();
    await tester.pumpAndSettle();
    expect(reader.chapter.value?.url, chapter.url);
    expect(reader.entry!.position!.toJson(), before);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 400));
  });

  testWidgets('阅读器恢复位置，调整字号与宽度保持章节段落，书签可添加', (tester) async {
    await prepare(tester);
    late ReadingReaderController reader;
    reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(reader.chapter.value!.url, chapter.url);
    final list = find.byKey(const ValueKey('reading-page'));
    await tester.drag(list, const Offset(-250, 0));
    await tester.pumpAndSettle();
    final before = reader.entry!.position!;
    await session!.setSettings(
      session!.settings.value.copyWith(fontSize: 28, palette: 'paper'),
    );
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(1200, 900);
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.paragraph, before.paragraph);
    expect(reader.entry!.position!.offset, before.offset);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('reading-page')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('书签'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('添加 / 移除当前位置书签'));
    await tester.pumpAndSettle();
    expect(reader.entry!.bookmarks, hasLength(1));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('添加 / 移除当前位置书签'), findsNothing);
    final beforeKey = reader.entry!.position!.toJson();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), isNot(beforeKey));
    // 阅读会话的进度持久化会在 350ms 防抖后执行。
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('阅读排版弹层切换浅色配色后立即更新背景', (tester) async {
    await prepare(tester);
    await session!.setSettings(
      session!.settings.value.copyWith(palette: 'dark'),
    );
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 800);
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.dark));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('reading-page')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    expect(find.text('舒适地读下去'), findsOneWidget);
    await tester.tap(find.text('浅色'));
    await tester.pumpAndSettle();
    final materials = tester.widgetList<Material>(
      find.ancestor(of: find.text('舒适地读下去'), matching: find.byType(Material)),
    );
    expect(
      materials.any(
        (material) =>
            material.color ==
            ReadingColors.of(
              tester.element(find.text('舒适地读下去')),
              palette: 'light',
            ).surface,
      ),
      isTrue,
    );
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('分页两侧点击、键盘、工具栏显隐和滚动模式保持锚点', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.dark));
    await tester.pumpAndSettle();
    final canvas = find.byKey(const ValueKey('reading-page'));
    final before = reader.entry!.position!;
    final rect = tester.getRect(canvas);
    await tester.tapAt(Offset(rect.right - 10, rect.center.dy));
    await tester.pumpAndSettle();
    final next = reader.entry!.position!;
    expect(
      next.paragraph > before.paragraph || next.offset > before.offset,
      isTrue,
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    final keyboard = reader.entry!.position!;
    expect(keyboard.toJson(), isNot(next.toJson()));
    await tester.tap(canvas);
    await tester.pumpAndSettle();
    expect(find.text('排版'), findsOneWidget);
    expect(reader.entry!.position!.toJson(), keyboard.toJson());
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'scroll'),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsOneWidget);
    expect(reader.entry!.position!.toJson(), keyboard.toJson());
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    final scrolled = reader.entry!.position!;
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'paged'),
    );
    await tester.pumpAndSettle();
    expect(canvas, findsOneWidget);
    expect(reader.entry!.position!.toJson(), scrolled.toJson());
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('沉浸阅读隐藏固定章节和页码，点击正文中间仍显示进度', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
    await tester.pumpAndSettle();
    final progress = find.textContaining(RegExp(r'\d+ / \d+ 章'));
    expect(find.text(chapter.name), findsNothing);
    expect(progress, findsNothing);

    final canvas = find.byKey(const ValueKey('reading-page'));
    await tester.tap(canvas);
    await tester.pumpAndSettle();
    expect(progress, findsOneWidget);
    await tester.tap(canvas);
    await tester.pumpAndSettle();
    expect(progress, findsNothing);
    expect(tester.takeException(), isNull);
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('仿真卷页覆盖窄屏与宽屏阅读视口', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    for (final size in [const Size(390, 900), const Size(900, 800)]) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
      await tester.pumpAndSettle();
      final viewport = tester.getSize(find.byType(Scaffold).first);
      final page = tester.getSize(find.byType(ReadingPageTransition));
      final transition = tester.widget<ReadingPageTransition>(
        find.byType(ReadingPageTransition),
      );
      expect(page.width, viewport.width);
      expect(page.height, viewport.height);
      expect(transition.contentRect!.top, 82);
      expect(transition.contentRect!.width, size.width.clamp(0.0, 820.0) - 48);
      expect(transition.contentRect!.bottom, lessThan(page.height));
      expect(tester.takeException(), isNull);
    }
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('覆盖、仿真和滑动跟手翻页，短拖动回弹不保存进度', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.dark));
    await tester.pumpAndSettle();
    ReadingPageTransition? previous;
    for (final mode in ['cover', 'simulation', 'slide']) {
      await session!.setSettings(
        session!.settings.value.copyWith(readingMode: mode, palette: 'paper'),
      );
      await tester.pumpAndSettle();
      final canvas = find.byKey(const ValueKey('reading-page'));
      expect(canvas, findsOneWidget);
      final transition = tester.widget<ReadingPageTransition>(
        find.byType(ReadingPageTransition),
      );
      if (previous != null) {
        expect(identical(transition.current, previous.current), isTrue);
      }
      final before = reader.entry!.position!.toJson();
      await tester.drag(canvas, const Offset(-35, 0));
      await tester.pumpAndSettle();
      expect(reader.entry!.position!.toJson(), before);
      await tester.drag(canvas, const Offset(-160, 0));
      await tester.pumpAndSettle();
      expect(reader.entry!.position!.toJson(), isNot(before));
      expect(tester.takeException(), isNull);
      previous = tester.widget<ReadingPageTransition>(
        find.byType(ReadingPageTransition),
      );
    }
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('仿真卷页从正文任意高度横滑并跟随触点', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'simulation'),
    );
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.light));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const ValueKey('reading-page')));
    final before = reader.entry!.position!.toJson();
    final gesture = await tester.startGesture(
      Offset(rect.center.dx, rect.top + 50),
    );
    await gesture.moveBy(const Offset(-30, 6));
    await gesture.moveBy(const Offset(-120, 24));
    await tester.pump();
    final transition = tester.widget<ReadingPageTransition>(
      find.byType(ReadingPageTransition),
    );
    expect(transition.touchY, lessThan(.3));
    expect(transition.progress, greaterThan(0));
    expect(reader.entry!.position!.toJson(), before);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), isNot(before));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('减少动态效果直接翻页，排版弹层可切换五种模式', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'simulation'),
    );
    await tester.pumpWidget(
      app(const ReadingReaderView(), Brightness.light, reduceMotion: true),
    );
    await tester.pumpAndSettle();
    final canvas = find.byKey(const ValueKey('reading-page'));
    final rect = tester.getRect(canvas);
    final before = reader.entry!.position!.toJson();
    await tester.tapAt(Offset(rect.right - 8, rect.center.dy));
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), isNot(before));
    await tester.tap(canvas);
    await tester.pumpAndSettle();
    await tester.tap(find.text('排版'));
    await tester.pumpAndSettle();
    for (final label in ['经典分页', '覆盖', '仿真', '滑动', '滚动']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('连续翻页只排队一次，阅读会话失效取消动画', (tester) async {
    await prepare(tester);
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'slide'),
    );
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.dark));
    await tester.pumpAndSettle();
    final rect = tester.getRect(find.byKey(const ValueKey('reading-page')));
    final target = Offset(rect.right - 8, rect.center.dy);
    final before = reader.entry!.position!.toJson();
    await tester.tapAt(target);
    await tester.tapAt(target);
    await tester.tapAt(target);
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), isNot(before));
    final stable = reader.entry!.position!.toJson();
    await tester.tapAt(target);
    session!.invalidate();
    await tester.pumpAndSettle();
    expect(reader.entry!.position!.toJson(), stable);
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('跨章加载失败保留当前正文并显示重试', (tester) async {
    await prepare(tester);
    const missing = ReadingChapter(
      name: '第二章 未缓存',
      url: 'https://books.example/c2',
    );
    session!.entries[book.id] = session!.entries[book.id]!.copyWith(
      chapters: [chapter, missing],
    );
    final reader = Get.put(ReadingReaderController(session!, book.id));
    for (var i = 0; i < 10 && reader.loading.value; i++) {
      await tester.pump();
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 900);
    await session!.setSettings(
      session!.settings.value.copyWith(readingMode: 'cover'),
    );
    await tester.pumpWidget(app(const ReadingReaderView(), Brightness.dark));
    await tester.pumpAndSettle();
    final before = reader.entry!.position!.toJson();
    await reader.open(missing);
    await tester.pumpAndSettle();
    expect(reader.error.value, isNotEmpty);
    expect(reader.chapter.value!.url, chapter.url);
    expect(reader.entry!.position!.toJson(), before);
    expect(find.byKey(const ValueKey('reading-page')), findsOneWidget);
    expect(find.text('重试'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 400));
    tester.view.reset();
    await tester.pumpWidget(const SizedBox());
  });

  test('字符位置在不同字号宽度下落在同一正文行，位置不会退到章节首', () {
    final text = List.generate(30, (i) => '$i ${'自编排版验证内容' * 80}');
    const position = ReadingPosition(
      chapterUrl: 'c',
      paragraph: 12,
      offset: 120,
    );
    for (final width in [260.0, 700.0]) {
      for (final size in [16.0, 30.0]) {
        final layout = ReadingTextLayout(
          paragraphs: text,
          style: TextStyle(fontSize: size, height: 1.8),
          width: width,
          scaler: TextScaler.noScaling,
          direction: TextDirection.ltr,
        );
        final restored = layout.positionAt('c', layout.offsetFor(position));
        expect(restored.paragraph, 12);
        expect(restored.offset, lessThanOrEqualTo(120));
        expect(restored.offset, greaterThan(60));
      }
    }
  });
}

class _LoginRequiredEngine extends ReadingEngine {
  @override
  Future<List<ReadingBook>> search(
    ReadingSource source,
    String keyword, {
    required CancelToken token,
    int page = 1,
  }) async => throw ReadingSiteLoginRequired(source.id);
}

// Widget 测试只替换磁盘 IO；真实账号分区和重启存储由 session/store 测试验证。
class _WidgetStore implements ReadingStore {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('测试未模拟存储方法：${invocation.memberName}');

  final values = <String, Map<String, dynamic>>{};
  final texts = <String, String>{};
  String? gatedUrl;
  Completer<void>? readGate;
  @override
  String get userId => 'widget';
  @override
  Directory get directory => Directory.systemTemp;
  @override
  Future<Map<String, dynamic>> read(String key) async => values[key] ?? {};
  @override
  Future<void> write(String key, Map<String, dynamic> data) async {
    values[key] = data;
  }

  @override
  Future<void> cacheChapter(
    String source,
    int version,
    String url,
    String text,
  ) async {
    texts['$source:$version:$url'] = text;
  }

  @override
  Future<String?> chapter(String source, int version, String url) async {
    if (url == gatedUrl) await readGate?.future;
    return texts['$source:$version:$url'];
  }

  @override
  Future<int> cacheBytes() async =>
      texts.values.fold<int>(0, (sum, text) => sum + text.length);
  @override
  Future<void> clearChapterCache() async {
    texts.clear();
  }
}
