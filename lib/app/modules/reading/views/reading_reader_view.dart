import 'dart:async';
import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:get/get.dart';
import '../../../data/reading/reading_library.dart';
import '../../../data/reading/reading_speech.dart';
import '../../../services/reading/reading_tts_service.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_ui.dart';
import '../../../routes/app_pages.dart';
import '../controllers/reading_reader_controller.dart';
import 'reading_text_layout.dart';
import 'reading_pagination.dart';
import 'reading_page_transition.dart';
import 'reading_style.dart';
import 'reading_widgets.dart';
import 'reading_tts_panel.dart';

class ReadingReaderView extends StatefulWidget {
  const ReadingReaderView({super.key});
  @override
  State<ReadingReaderView> createState() => _ReadingReaderViewState();
}

class _ReadingReaderViewState extends State<ReadingReaderView>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  final scroll = ScrollController();
  final readingFocus = FocusNode(debugLabel: '阅读正文');
  late final ReadingReaderController c;
  ReadingTextLayout? layout;
  ReadingPagination? pagination;
  Object? pageKey;
  String? layoutChapter;
  ReadingPosition? appliedRestore;
  bool restoring = false, chrome = false, directory = false, arranging = false;
  int layoutGeneration = 0, page = 0, turnDirection = 1;
  late final AnimationController turnAnimation = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  int activeTurn = 0, turnGeneration = 0;
  int? queuedTurn;
  String? activeMode;
  final curlPerformance = ReadingCurlPerformance();
  ReadingCurlQuality activeCurlQuality = ReadingCurlQuality.high;
  double curlTouchY = .82;
  bool measuringCurl = false;
  double dragDistance = 0, trackpadDistance = 0;
  bool trackpadTurned = false;
  DateTime? lastWheel;
  ReadingTtsService? speech;
  Worker? speechWorker;
  bool followSpeech = true, speechFrameScheduled = false;
  bool foreground = true;
  ModalRoute<dynamic>? readerRoute;
  int speechFollowGeneration = 0;
  String? speechOpeningChapter;

  ReadingSpeechPosition? get speechTarget {
    final service = speech;
    final target = service?.spokenPosition.value;
    if (!mounted ||
        !foreground ||
        readerRoute?.isCurrent == false ||
        !followSpeech ||
        !c.session.active ||
        c.isClosed ||
        service == null ||
        !service.playing.value ||
        service.loading.value ||
        service.currentUserId() != c.session.userId ||
        target?.bookId != c.bookId) {
      return null;
    }
    return target;
  }

  void _scheduleSpeechFollow() {
    if (!mounted || speechFrameScheduled) return;
    speechFrameScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      speechFrameScheduled = false;
      if (mounted) unawaited(_followSpokenPosition());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _suspendSpeechFollow() {
    if (!followSpeech || speech?.spokenPosition.value?.bookId != c.bookId) {
      return;
    }
    speechFollowGeneration++;
    speechOpeningChapter = null;
    c.cancelSpeechFollow();
    setState(() => followSpeech = false);
  }

  Future<void> _followSpokenPosition() async {
    final target = speechTarget;
    if (target == null) {
      speechFollowGeneration++;
      speechOpeningChapter = null;
      c.cancelSpeechFollow();
      return;
    }
    final anchor = ReadingPosition(
      chapterUrl: target.chapterUrl,
      paragraph: target.paragraph,
      offset: target.offset,
    );
    if (c.chapter.value?.url != target.chapterUrl) {
      if (speechOpeningChapter == target.chapterUrl) return;
      final chapter = c.entry?.chapters.firstWhereOrNull(
        (v) => v.url == target.chapterUrl,
      );
      if (chapter == null) return;
      final generation = ++speechFollowGeneration;
      speechOpeningChapter = target.chapterUrl;
      await c.open(
        chapter,
        position: anchor,
        shouldApply: () =>
            mounted &&
            generation == speechFollowGeneration &&
            speechTarget?.chapterUrl == target.chapterUrl,
      );
      if (!mounted || generation != speechFollowGeneration) return;
      speechOpeningChapter = null;
      if (c.chapter.value?.url != target.chapterUrl) {
        setState(() => followSpeech = false);
        return;
      }
      _scheduleSpeechFollow();
      return;
    }
    if (c.loading.value || arranging || layoutChapter != target.chapterUrl) {
      return;
    }
    if (c.session.settings.value.isPaged) {
      final pages = pagination;
      if (pages == null) return;
      final next = pages.pageFor(anchor);
      if (page == next) return;
      _cancelTurn();
      setState(() {
        turnDirection = next > page ? 1 : -1;
        page = next;
      });
      final visible = pages.pages[next].position(target.chapterUrl);
      c.save(visible.paragraph, visible.offset);
    } else if (layout != null && scroll.hasClients && !restoring) {
      final y = layout!.offsetFor(anchor);
      final viewport = scroll.position.viewportDimension;
      final margin =
          c.session.settings.value.fontSize *
          c.session.settings.value.lineHeight *
          2;
      if (y >= scroll.offset && y < scroll.offset + viewport - margin) return;
      final next = (y - viewport * .25).clamp(
        0.0,
        scroll.position.maxScrollExtent,
      );
      if ((next - scroll.offset).abs() < 1) return;
      restoring = true;
      scroll.jumpTo(next);
      restoring = false;
      _save();
    }
  }

  @override
  void initState() {
    super.initState();
    c = Get.find<ReadingReaderController>();
    scroll.addListener(_save);
    WidgetsBinding.instance.addObserver(this);
    foreground =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    if (Get.isRegistered<ReadingTtsService>()) {
      speech = Get.find<ReadingTtsService>();
      speechWorker = everAll([
        speech!.spokenPosition,
        speech!.playing,
        speech!.loading,
        c.loading,
        c.chapter,
        c.session.invalidated,
      ], (_) => _scheduleSpeechFollow());
    }
  }

  void _save() {
    if (c.session.settings.value.readingMode != 'scroll') return;
    if (!restoring &&
        scroll.hasClients &&
        layout != null &&
        c.chapter.value?.url == layoutChapter) {
      final p = layout!.positionAt(layoutChapter!, scroll.offset);
      c.save(p.paragraph, p.offset);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    if (!foreground) {
      speechFollowGeneration++;
      speechOpeningChapter = null;
      c.cancelSpeechFollow();
    } else {
      _scheduleSpeechFollow();
    }
    if (state != AppLifecycleState.resumed) {
      _save();
      unawaited(c.session.persistLibrary().catchError(c.session.report));
    }
  }

  @override
  void dispose() {
    speechWorker?.dispose();
    speechFollowGeneration++;
    c.cancelSpeechFollow();
    layoutGeneration++;
    _cancelTurn(resetAnimation: false);
    turnAnimation.dispose();
    pagination?.dispose();
    WidgetsBinding.instance.removeObserver(this);
    scroll.dispose();
    readingFocus.dispose();
    super.dispose();
  }

  void _escape() {
    if (directory) {
      setState(() => directory = false);
    } else if (!chrome) {
      setState(() => chrome = true);
    } else {
      _save();
      Get.back();
    }
  }

  void _turn(int delta) {
    _suspendSpeechFollow();
    if (!c.session.active || c.loading.value || arranging) return;
    if (c.session.settings.value.readingMode == 'scroll') {
      if (!scroll.hasClients) return;
      final target =
          (scroll.offset + delta * scroll.position.viewportDimension * .85)
              .clamp(0.0, scroll.position.maxScrollExtent);
      if (target == scroll.offset) {
        c.step(delta, end: delta < 0);
        return;
      }
      scroll.animateTo(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
      return;
    }
    final pages = pagination?.pages;
    if (pages == null) return;
    if (activeTurn != 0) {
      queuedTurn = delta;
      return;
    }
    final next = page + delta;
    if (next >= 0 && next < pages.length) {
      if (_animatedMode(c.session.settings.value.readingMode) &&
          !MediaQuery.disableAnimationsOf(context) &&
          !MediaQuery.accessibleNavigationOf(context)) {
        _animateTurn(delta);
        return;
      }
      setState(() {
        page = next;
        turnDirection = delta;
      });
      final p = pages[page].position(c.chapter.value!.url);
      c.save(p.paragraph, p.offset);
    } else {
      c.step(delta, end: delta < 0);
    }
  }

  bool _animatedMode(String mode) =>
      mode == 'cover' || mode == 'simulation' || mode == 'slide';

  void _cancelTurn({bool resetAnimation = true}) {
    turnGeneration++;
    _stopCurlTiming();
    turnAnimation.stop();
    if (resetAnimation) turnAnimation.value = 0;
    activeTurn = 0;
    queuedTurn = null;
    activeMode = null;
  }

  void _beginDragTurn(int direction) {
    final pages = pagination?.pages;
    if (pages == null ||
        page + direction < 0 ||
        page + direction >= pages.length) {
      return;
    }
    if (activeTurn != direction) {
      _cancelTurn();
      setState(() {
        activeTurn = direction;
        activeMode = c.session.settings.value.readingMode;
        activeCurlQuality = curlPerformance.quality;
      });
      if (activeMode == 'simulation' &&
          activeCurlQuality != ReadingCurlQuality.fallback) {
        curlPerformance.beginTurn();
        SchedulerBinding.instance.addTimingsCallback(_onCurlTimings);
        measuringCurl = true;
      }
    }
  }

  void _onCurlTimings(List<FrameTiming> timings) {
    if (!mounted || !measuringCurl) return;
    final refreshRate = View.of(context).display.refreshRate;
    for (final timing in timings) {
      curlPerformance.recordFrame(timing.totalSpan, refreshRate: refreshRate);
    }
  }

  void _stopCurlTiming({bool completed = false}) {
    if (!measuringCurl) return;
    SchedulerBinding.instance.removeTimingsCallback(_onCurlTimings);
    measuringCurl = false;
    if (completed) curlPerformance.endTurn();
  }

  Future<void> _settleTurn(bool commit) async {
    if (activeTurn == 0) return;
    final generation = ++turnGeneration;
    final direction = activeTurn;
    final chapterUrl = c.chapter.value?.url;
    final pages = pagination;
    try {
      if (commit) {
        await turnAnimation.animateTo(1, curve: Curves.easeOutCubic);
      } else {
        await turnAnimation.animateBack(0, curve: Curves.easeOutCubic);
      }
    } on TickerCanceled {
      return;
    }
    if (!mounted ||
        generation != turnGeneration ||
        !c.session.active ||
        activeMode != c.session.settings.value.readingMode ||
        chapterUrl != c.chapter.value?.url ||
        pages != pagination) {
      if (mounted && generation == turnGeneration) _cancelTurn();
      return;
    }
    _stopCurlTiming(completed: true);
    final queued = queuedTurn;
    setState(() {
      if (commit) {
        page += direction;
        turnDirection = direction;
      }
      activeTurn = 0;
      queuedTurn = null;
      activeMode = null;
      turnAnimation.value = 0;
    });
    if (commit) {
      final anchor = pages!.pages[page].position(chapterUrl!);
      c.save(anchor.paragraph, anchor.offset);
    }
    if (queued != null) _turn(queued);
  }

  void _animateTurn(int direction) {
    curlTouchY = .82;
    _beginDragTurn(direction);
    if (activeTurn != 0) unawaited(_settleTurn(true));
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final settings = c.session.settings.value;
    final colors = ReadingColors.of(context, palette: settings.palette);
    final hasContent = c.chapter.value != null && c.entry != null;
    final chapterError = c.error.value;
    final chapterLoading = c.loading.value;
    readerRoute = ModalRoute.of(context);
    _scheduleSpeechFollow();
    return Scaffold(
      backgroundColor: colors.background,
      body: SafeArea(
        child: c.session.invalidated.value
            ? ReadingNotice(
                '登录状态已变化，请返回后重新进入阅读',
                action: () => Get.back(),
                label: '返回',
              )
            : !hasContent
            ? Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: AppGlassBackButton(color: colors.foreground),
                    ),
                  ),
                  Expanded(
                    child: chapterLoading
                        ? const Center(child: CircularProgressIndicator())
                        : ReadingNotice(
                            chapterError.isEmpty ? '没有可读内容' : chapterError,
                            label: c.loginRequired.value ? '登录站点' : '重试',
                            action: c.loginRequired.value
                                ? () async {
                                    final sourceId = c.entry?.book.sourceId;
                                    if (sourceId == null) return;
                                    final result = await Get.toNamed(
                                      Routes.READING_SITE_LOGIN,
                                      arguments: sourceId,
                                    );
                                    if (result == true && c.session.active) {
                                      await c.retry();
                                    }
                                  }
                                : c.retry,
                          ),
                  ),
                ],
              )
            : CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): _escape,
                  const SingleActivator(LogicalKeyboardKey.pageDown): () =>
                      _turn(1),
                  const SingleActivator(LogicalKeyboardKey.pageUp): () =>
                      _turn(-1),
                  const SingleActivator(LogicalKeyboardKey.space): () =>
                      _turn(1),
                  const SingleActivator(
                    LogicalKeyboardKey.space,
                    shift: true,
                  ): () =>
                      _turn(-1),
                  const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                      _turn(1),
                  const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
                      _turn(-1),
                },
                child: Focus(
                  autofocus: true,
                  focusNode: readingFocus,
                  child: DefaultTextStyle(
                    style: TextStyle(
                      color: colors.foreground,
                      fontFamily: Theme.of(
                        context,
                      ).textTheme.bodyLarge?.fontFamily,
                    ),
                    child: LayoutBuilder(
                      builder: (context, bounds) => Stack(
                        children: [
                          Positioned.fill(
                            child: Row(
                              children: [
                                if (directory && bounds.maxWidth >= 1000)
                                  SizedBox(
                                    width: 260,
                                    child: Padding(
                                      padding: const EdgeInsets.only(
                                        top: 82,
                                        bottom: 82,
                                      ),
                                      child: _chapterList(
                                        colors.foreground,
                                        false,
                                      ),
                                    ),
                                  ),
                                Expanded(child: _body(settings, colors)),
                              ],
                            ),
                          ),
                          if (chrome)
                            Positioned(
                              top: 10,
                              left: 12,
                              right: 12,
                              child: ReadingControlSurface(
                                colors: colors,
                                child: Row(
                                  children: [
                                    AppGlassBackButton(
                                      color: colors.foreground,
                                      onTap: () {
                                        _save();
                                        Get.back();
                                      },
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        c.entry!.book.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: '收起工具栏',
                                      color: colors.foreground,
                                      onPressed: () =>
                                          setState(() => chrome = false),
                                      icon: const Icon(
                                        Icons.fullscreen_rounded,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (chrome)
                            Positioned(
                              bottom: 10,
                              left: 12,
                              right: 12,
                              child: Center(
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 600,
                                  ),
                                  child: ReadingControlSurface(
                                    colors: colors,
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (speech
                                                    ?.spokenPosition
                                                    .value
                                                    ?.bookId ==
                                                c.bookId &&
                                            speech?.playing.value == true)
                                          TextButton.icon(
                                            onPressed: () {
                                              if (followSpeech) {
                                                _suspendSpeechFollow();
                                              } else {
                                                setState(
                                                  () => followSpeech = true,
                                                );
                                                _scheduleSpeechFollow();
                                              }
                                            },
                                            icon: Icon(
                                              followSpeech
                                                  ? Icons.sync
                                                  : Icons.my_location,
                                              size: 18,
                                            ),
                                            label: Text(
                                              followSpeech ? '跟随朗读' : '回到朗读',
                                            ),
                                          ),
                                        Row(
                                          children: [
                                            IconButton(
                                              tooltip: '上一页',
                                              color: colors.foreground,
                                              onPressed: () => _turn(-1),
                                              icon: const Icon(
                                                Icons.chevron_left_rounded,
                                              ),
                                            ),
                                            Expanded(
                                              child: Text(
                                                _progress(),
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                            IconButton(
                                              tooltip: '下一页',
                                              color: colors.foreground,
                                              onPressed: () => _turn(1),
                                              icon: const Icon(
                                                Icons.chevron_right_rounded,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.spaceEvenly,
                                          children: [
                                            _tool(
                                              '目录',
                                              Icons
                                                  .format_list_bulleted_rounded,
                                              _toc,
                                              colors,
                                            ),
                                            _tool(
                                              '书签',
                                              Icons.bookmark_border_rounded,
                                              _bookmarks,
                                              colors,
                                            ),
                                            _tool(
                                              '听书',
                                              Icons.record_voice_over_rounded,
                                              _tts,
                                              colors,
                                            ),
                                            _tool(
                                              '排版',
                                              Icons.text_fields_rounded,
                                              _settings,
                                              colors,
                                            ),
                                            _tool(
                                              '离线',
                                              Icons.download_outlined,
                                              () => Get.toNamed(
                                                Routes.READING_DOWNLOADS,
                                              ),
                                              colors,
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (chapterLoading || arranging)
                            const Positioned(
                              top: 0,
                              left: 0,
                              right: 0,
                              child: LinearProgressIndicator(minHeight: 2),
                            ),
                          if (chapterError.isNotEmpty ||
                              c.session.error.value.isNotEmpty)
                            Positioned(
                              top: 70,
                              left: 20,
                              right: 20,
                              child: Material(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(16),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        chapterError.isNotEmpty
                                            ? chapterError
                                            : c.session.error.value,
                                      ),
                                      if (chapterError.isNotEmpty)
                                        TextButton(
                                          onPressed: c.retry,
                                          child: const Text('重试'),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  });

  String _progress() {
    final chapters = c.entry!.chapters;
    final current = chapters.indexWhere((e) => e.url == c.chapter.value!.url);
    final suffix = c.session.settings.value.isPaged && pagination != null
        ? '  ·  ${page + 1} / ${pagination!.pages.length} 页'
        : '';
    return '${current + 1} / ${chapters.length} 章$suffix';
  }

  Widget _tool(
    String label,
    IconData icon,
    VoidCallback action,
    ReadingColors colors,
  ) {
    if (AppGlassPlatform.useNative) {
      final symbol = switch (label) {
        '目录' => 'list.bullet',
        '书签' => 'bookmark',
        '听书' => 'waveform',
        '排版' => 'textformat',
        _ => 'arrow.down.to.line',
      };
      return Semantics(
        label: label,
        button: true,
        child: Tooltip(
          message: label,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AdaptiveButton.sfSymbol(
                onPressed: action,
                sfSymbol: SFSymbol(symbol, size: 20, color: colors.foreground),
                style: AdaptiveButtonStyle.glass,
                minSize: const Size(44, 44),
              ),
              Text(label, style: const TextStyle(fontSize: 11)),
            ],
          ),
        ),
      );
    }
    return Tooltip(
      message: label,
      child: TextButton(
        onPressed: action,
        style: TextButton.styleFrom(
          foregroundColor: colors.foreground,
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 20),
            const SizedBox(height: 3),
            Text(label, style: const TextStyle(fontSize: 11)),
          ],
        ),
      ),
    );
  }

  void _tts() {
    final service = Get.find<ReadingTtsService>();
    Future<void> start(bool resume) async {
      final entry = c.entry;
      final chapter = c.chapter.value;
      if (entry == null || chapter == null) return;
      setState(() => followSpeech = true);
      await service.start(
        entry: entry,
        source: c.session.source(entry.book.sourceId),
        visualPosition:
            entry.position ?? ReadingPosition(chapterUrl: chapter.url),
        initialParagraphs: c.paragraphs.toList(),
        continueListening: resume,
      );
    }

    _showReaderSheet(
      builder: (_) => ReadingTtsPanel(
        service: service,
        bookId: c.entry?.book.id,
        palette: c.session.settings.value.palette,
        onStartHere: () => start(false),
        onContinue: () => start(true),
      ),
    );
  }

  Future<void> _showReaderSheet({required WidgetBuilder builder}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Obx(() {
        final colors = ReadingColors.of(
          context,
          palette: c.session.settings.value.palette,
        );
        return Theme(
          data: Theme.of(context).copyWith(
            canvasColor: colors.surface,
            chipTheme: Theme.of(context).chipTheme.copyWith(
              backgroundColor: colors.surface,
              selectedColor: AppColors.primary.withValues(alpha: .18),
              labelStyle: TextStyle(color: colors.foreground, fontSize: 14),
              secondaryLabelStyle: TextStyle(
                color: colors.foreground,
                fontSize: 14,
              ),
              checkmarkColor: colors.foreground,
              side: BorderSide(color: colors.border),
              shape: const StadiumBorder(),
            ),
            brightness: colors.dark ? Brightness.dark : Brightness.light,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppColors.primary,
              brightness: colors.dark ? Brightness.dark : Brightness.light,
              surface: colors.surface,
              onSurface: colors.foreground,
            ),
            textTheme: Theme.of(context).textTheme.apply(
              bodyColor: colors.foreground,
              displayColor: colors.foreground,
            ),
          ),
          child: Material(
            color: colors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            clipBehavior: Clip.antiAlias,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.secondary.withValues(alpha: .55),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Flexible(
                  child: DefaultTextStyle(
                    style: TextStyle(fontSize: 14, color: colors.foreground),
                    child: builder(context),
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    ).whenComplete(() {
      if (mounted) {
        readingFocus.requestFocus();
        _scheduleSpeechFollow();
      }
    });
  }

  Widget _body(ReadingSettings settings, ReadingColors colors) => LayoutBuilder(
    builder: (context, box) {
      if (activeTurn != 0 && activeMode != settings.readingMode) {
        _cancelTurn(resetAnimation: false);
      }
      final width = (box.maxWidth.clamp(0.0, 820.0) - settings.margin * 2)
          .clamp(1.0, double.infinity);
      final style = TextStyle(
        fontSize: settings.fontSize,
        height: settings.lineHeight,
        color: colors.foreground,
        fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
      );
      final scaler = MediaQuery.textScalerOf(context);
      // 极矮窗口或大字号至少容纳完整一行，必要时允许页内纵向查看。
      final availableHeight = (box.maxHeight - 170).clamp(0.0, double.infinity);
      final pageHeight = availableHeight.clamp(
        scaler.scale(settings.fontSize) * settings.lineHeight + 4,
        double.infinity,
      );
      final canvasSize = Size(
        box.maxWidth,
        82 + pageHeight + 88 > box.maxHeight
            ? 82 + pageHeight + 88
            : box.maxHeight,
      );
      final contentRect = Rect.fromLTWH(
        (box.maxWidth - width) / 2,
        82,
        width,
        pageHeight,
      );
      final direction = Directionality.of(context);
      final values = c.paragraphs.toList();
      final chapterUrl = c.chapter.value!.url;
      final key = (
        chapterUrl,
        c.restore,
        width,
        availableHeight,
        style,
        scaler,
        direction,
        settings.isPaged,
      );
      if (key != pageKey) {
        _cancelTurn(resetAnimation: false);
        final position =
            appliedRestore == c.restore && layoutChapter == chapterUrl
            ? c.entry!.position
            : c.restore;
        pageKey = key;
        appliedRestore = c.restore;
        layoutChapter = chapterUrl;
        final generation = ++layoutGeneration;
        if (settings.isPaged) {
          arranging = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && generation == layoutGeneration && arranging) {
              setState(() {});
            }
          });
          unawaited(
            ReadingPagination.build(
                  paragraphs: values,
                  style: style,
                  width: width,
                  height: pageHeight,
                  scaler: scaler,
                  direction: direction,
                  cancelled: () =>
                      !mounted ||
                      generation != layoutGeneration ||
                      !c.session.active,
                )
                .then((result) {
                  if (result == null) return;
                  if (!mounted ||
                      generation != layoutGeneration ||
                      !c.session.active) {
                    result.dispose();
                    return;
                  }
                  final old = pagination;
                  setState(() {
                    pagination = result;
                    page = c.restoreAtEnd
                        ? result.pages.length - 1
                        : result.pageFor(position);
                    arranging = false;
                  });
                  if (c.restoreAtEnd) {
                    c.restoreAtEnd = false;
                    final anchor = result.pages[page].position(chapterUrl);
                    c.save(anchor.paragraph, anchor.offset);
                  }
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => old?.dispose(),
                  );
                  _scheduleSpeechFollow();
                })
                .catchError((Object e) {
                  if (mounted && generation == layoutGeneration) {
                    setState(() => arranging = false);
                    c.session.report(e);
                  }
                }),
          );
        } else {
          arranging = false;
          restoring = true;
          layout = ReadingTextLayout(
            paragraphs: values,
            style: style,
            width: width,
            scaler: scaler,
            direction: direction,
          );
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted ||
                generation != layoutGeneration ||
                !scroll.hasClients) {
              return;
            }
            scroll.jumpTo(
              (c.restoreAtEnd
                      ? scroll.position.maxScrollExtent
                      : layout!.offsetFor(
                          position ?? ReadingPosition(chapterUrl: chapterUrl),
                        ))
                  .clamp(0.0, scroll.position.maxScrollExtent),
            );
            final wasEnd = c.restoreAtEnd;
            c.restoreAtEnd = false;
            restoring = false;
            if (wasEnd) _save();
            _scheduleSpeechFollow();
          });
        }
      }
      Widget content;
      if (settings.readingMode == 'scroll') {
        content = NotificationListener<UserScrollNotification>(
          onNotification: (event) {
            if (event.direction != ScrollDirection.idle) _suspendSpeechFollow();
            return false;
          },
          child: ListView.builder(
            controller: scroll,
            padding: EdgeInsets.zero,
            itemCount: values.length,
            itemExtentBuilder: (i, _) => layout!.heights[i],
            itemBuilder: (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: ReadingTextLayout.gap),
              child: Text(values[i], style: style),
            ),
          ),
        );
      } else if (pagination == null || arranging) {
        content = const Center(
          child: Text('正在排版…', style: TextStyle(fontSize: 14)),
        );
      } else {
        final visible = pagination!.pages[page];
        final text = visible.fragments
            .map((f) => values[f.paragraph].substring(f.start, f.end))
            .join('\n');
        content = Semantics(
          label: text,
          onIncrease: () => _turn(1),
          onDecrease: () => _turn(-1),
          child: _animatedMode(settings.readingMode)
              ? AnimatedBuilder(
                  animation: turnAnimation,
                  builder: (context, _) {
                    final adjacent =
                        activeTurn == 0 ||
                            page + activeTurn < 0 ||
                            page + activeTurn >= pagination!.pages.length
                        ? null
                        : pagination!.pages[page + activeTurn];
                    return ReadingPageTransition(
                      current: visible,
                      adjacent: adjacent,
                      previous: page > 0 ? pagination!.pages[page - 1] : null,
                      next: page + 1 < pagination!.pages.length
                          ? pagination!.pages[page + 1]
                          : null,
                      mode: settings.readingMode,
                      direction: activeTurn,
                      progress: turnAnimation.value,
                      touchY: curlTouchY,
                      quality: activeTurn == 0
                          ? curlPerformance.quality
                          : activeCurlQuality,
                      background: colors.background,
                      size: canvasSize,
                      contentRect: contentRect,
                    );
                  },
                )
              : TweenAnimationBuilder<double>(
                  key: ValueKey((chapterUrl, page)),
                  tween: Tween(begin: 1, end: 0),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Transform.translate(
                    offset: Offset(turnDirection * value * 24, 0),
                    child: Opacity(opacity: 1 - value * .25, child: child),
                  ),
                  child: CustomPaint(
                    key: const ValueKey('reading-page'),
                    painter: ReadingPagePainter(visible),
                    size: Size(width, pageHeight),
                  ),
                ),
        );
      }
      if (!settings.isPaged ||
          !_animatedMode(settings.readingMode) ||
          pagination == null ||
          arranging) {
        content = SizedBox(
          width: canvasSize.width,
          height: canvasSize.height,
          child: Stack(
            children: [Positioned.fromRect(rect: contentRect, child: content)],
          ),
        );
      }
      if (settings.isPaged && canvasSize.height > box.maxHeight) {
        content = SingleChildScrollView(
          child: SizedBox(
            height: canvasSize.height,
            width: canvasSize.width,
            child: content,
          ),
        );
      }
      return Listener(
        onPointerPanZoomStart: (_) {
          trackpadDistance = 0;
          trackpadTurned = false;
        },
        onPointerPanZoomUpdate: (event) {
          trackpadDistance += event.panDelta.dx;
          if (!trackpadTurned && trackpadDistance.abs() > 60) {
            trackpadTurned = true;
            _turn(trackpadDistance < 0 ? 1 : -1);
          }
        },
        onPointerSignal: (event) {
          if (event is PointerScrollEvent) _suspendSpeechFollow();
          if (event is! PointerScrollEvent ||
              event.scrollDelta.dx.abs() <= event.scrollDelta.dy.abs()) {
            return;
          }
          final now = DateTime.now();
          final elapsed = lastWheel == null
              ? const Duration(seconds: 1)
              : now.difference(lastWheel!);
          lastWheel = now;
          if (elapsed.inMilliseconds > 220) {
            _turn(event.scrollDelta.dx > 0 ? 1 : -1);
          }
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (event) {
            readingFocus.requestFocus();
            if (event.localPosition.dx < box.maxWidth * .25) {
              _turn(-1);
            } else if (event.localPosition.dx > box.maxWidth * .75) {
              _turn(1);
            } else {
              setState(() => chrome = !chrome);
            }
          },
          onHorizontalDragStart: (event) {
            _suspendSpeechFollow();
            dragDistance = 0;
            curlTouchY = (event.localPosition.dy / canvasSize.height).clamp(
              0.0,
              1.0,
            );
          },
          onHorizontalDragUpdate: (event) {
            dragDistance += event.primaryDelta ?? 0;
            curlTouchY = (event.localPosition.dy / canvasSize.height).clamp(
              0.0,
              1.0,
            );
            if (!_animatedMode(settings.readingMode) ||
                MediaQuery.disableAnimationsOf(context) ||
                MediaQuery.accessibleNavigationOf(context) ||
                dragDistance.abs() < 4 ||
                box.maxWidth <= 0) {
              return;
            }
            final direction = dragDistance < 0 ? 1 : -1;
            _beginDragTurn(direction);
            if (activeTurn == direction) {
              turnAnimation.value = (dragDistance.abs() / box.maxWidth).clamp(
                0.0,
                1.0,
              );
            }
          },
          onHorizontalDragEnd: (event) {
            if (activeTurn != 0) {
              unawaited(
                _settleTurn(
                  dragDistance.abs() > box.maxWidth * .25 ||
                      (event.primaryVelocity ?? 0).abs() > 500,
                ),
              );
              return;
            }
            if (dragDistance.abs() > 48 ||
                (event.primaryVelocity ?? 0).abs() > 350) {
              _turn(
                (dragDistance == 0 ? event.primaryVelocity! : dragDistance) < 0
                    ? 1
                    : -1,
              );
            }
          },
          onHorizontalDragCancel: () {
            if (activeTurn != 0) unawaited(_settleTurn(false));
          },
          child: content,
        ),
      );
    },
  );

  Widget _chapterList(Color color, bool close) => ListView.builder(
    itemCount: c.entry!.chapters.length,
    itemBuilder: (context, i) {
      final chapter = c.entry!.chapters[i];
      return ListTile(
        title: Text(chapter.name, style: TextStyle(color: color)),
        selected: chapter.url == c.chapter.value?.url,
        onTap: () {
          if (close) Navigator.of(context).pop();
          _suspendSpeechFollow();
          c.open(chapter);
        },
      );
    },
  );
  void _toc() {
    if (MediaQuery.sizeOf(context).width >= 1000) {
      setState(() => directory = !directory);
      return;
    }
    _showReaderSheet(
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .7,
          child: _chapterList(
            ReadingColors.of(
              context,
              palette: c.session.settings.value.palette,
            ).foreground,
            true,
          ),
        ),
      ),
    );
  }

  void _bookmarks() {
    _save();
    _showReaderSheet(
      builder: (context) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .65,
          child: Obx(() {
            final entry = c.entry;
            if (!c.session.active || entry == null) {
              return const SizedBox.shrink();
            }
            return Column(
              children: [
                TextButton.icon(
                  onPressed: entry.position == null
                      ? null
                      : () => readingAction(
                          c.session,
                          () => c.session.toggleBookmark(
                            entry.book.id,
                            ReadingBookmark(
                              entry.position!,
                              c.chapter.value!.name,
                            ),
                          ),
                        ),
                  icon: const Icon(Icons.bookmark_add_outlined),
                  label: const Text('添加 / 移除当前位置书签'),
                ),
                Expanded(
                  child: entry.bookmarks.isEmpty
                      ? const ReadingNotice('在喜欢的文字旁，留下一枚书签。')
                      : ListView(
                          children: entry.bookmarks
                              .map(
                                (b) => ListTile(
                                  title: Text(b.label),
                                  subtitle: Text(
                                    '第 ${b.position.paragraph + 1} 段',
                                  ),
                                  trailing: IconButton(
                                    tooltip: '删除书签',
                                    onPressed: () => readingAction(
                                      c.session,
                                      () => c.session.toggleBookmark(
                                        entry.book.id,
                                        b,
                                      ),
                                    ),
                                    icon: const Icon(Icons.delete_outline),
                                  ),
                                  onTap: () {
                                    final chapter = entry.chapters
                                        .firstWhereOrNull(
                                          (e) => e.url == b.position.chapterUrl,
                                        );
                                    if (chapter != null) {
                                      Navigator.pop(context);
                                      _suspendSpeechFollow();
                                      c.open(chapter, position: b.position);
                                    }
                                  },
                                ),
                              )
                              .toList(),
                        ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  void _settings() {
    _save();
    _showReaderSheet(
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Obx(() {
            final s = c.session.settings.value;
            void update(ReadingSettings value) {
              _save();
              if (value.readingMode != s.readingMode) _cancelTurn();
              readingAction(c.session, () => c.session.setSettings(value));
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '舒适地读下去',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final mode in {
                      'paged': ('经典分页', '轻微过渡'),
                      'cover': ('覆盖', '新页盖上'),
                      'simulation': ('仿真', '纸张卷页'),
                      'slide': ('滑动', '双页平移'),
                      'scroll': ('滚动', '纵向连续'),
                    }.entries)
                      ChoiceChip(
                        tooltip: mode.value.$2,
                        label: Text(mode.value.$1),
                        selected: s.readingMode == mode.key,
                        onSelected: (_) =>
                            update(s.copyWith(readingMode: mode.key)),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      {
                            'system': '跟随系统',
                            'light': '浅色',
                            'paper': '纸张',
                            'dark': '深色',
                          }.entries
                          .map(
                            (e) => ChoiceChip(
                              label: Text(e.value),
                              selected: s.palette == e.key,
                              onSelected: (_) =>
                                  update(s.copyWith(palette: e.key)),
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 16),
                Text('字号 ${s.fontSize.round()}'),
                Slider(
                  value: s.fontSize,
                  min: 14,
                  max: 32,
                  divisions: 18,
                  label: '${s.fontSize.round()}',
                  onChanged: (v) => update(s.copyWith(fontSize: v)),
                ),
                Text('行距 ${s.lineHeight.toStringAsFixed(1)}'),
                Slider(
                  value: s.lineHeight,
                  min: 1.3,
                  max: 2.5,
                  divisions: 12,
                  onChanged: (v) => update(s.copyWith(lineHeight: v)),
                ),
                Text('页边距 ${s.margin.round()}'),
                Slider(
                  value: s.margin,
                  min: 12,
                  max: 48,
                  divisions: 18,
                  onChanged: (v) => update(s.copyWith(margin: v)),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }
}

bool listEqualsText(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
