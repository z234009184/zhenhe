import 'dart:async';
import 'dart:io';

import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:dio/dio.dart';
import 'package:extended_image/extended_image.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../data/reading/reading_book.dart';
import '../../../data/reading/reading_comic.dart';
import '../../../routes/app_pages.dart';
import '../controllers/comic_reading_session.dart';
import '../controllers/reading_session.dart';
import 'reading_style.dart';
import 'reading_widgets.dart';

class ComicHomeView extends GetView<ComicReadingSession> {
  const ComicHomeView({super.key});

  @override
  Widget build(BuildContext context) => ReadingShell(
    title: '漫画',
    bookStyle: true,
    child: Obx(() {
      final colors = ReadingColors.of(context);
      if (controller.loading.value) {
        return const Center(child: CircularProgressIndicator());
      }
      final shelf = controller.shelf;
      final recent = controller.recent;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 980),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '把故事，慢慢看。',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '纵向漫游，也可以逐页翻阅。',
                        style: TextStyle(color: colors.secondary),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          ReadingActionButton(
                            label: '发现漫画',
                            icon: Icons.search_rounded,
                            primary: true,
                            onPressed: () =>
                                Get.toNamed(Routes.READING_COMIC_SEARCH),
                          ),
                          ReadingActionButton(
                            label: '刷新来源',
                            icon: Icons.refresh_rounded,
                            onPressed: controller.syncing.value
                                ? null
                                : () => unawaited(controller.refreshSources()),
                          ),
                        ],
                      ),
                      if (controller.sourceError.value.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          controller.sourceError.value,
                          style: TextStyle(color: colors.secondary),
                        ),
                      ],
                      if (recent != null) ...[
                        const SizedBox(height: 28),
                        Text(
                          '继续阅读',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                            color: colors.foreground,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Material(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(24),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: ReadingCover(recent.book),
                            title: Text(
                              recent.book.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              recent.chapters
                                      .firstWhereOrNull(
                                        (e) =>
                                            e.url ==
                                            recent.position?.chapterUrl,
                                      )
                                      ?.name ??
                                  '从上次的位置继续',
                            ),
                            trailing: const Icon(Icons.arrow_forward_rounded),
                            onTap: () => Get.toNamed(
                              Routes.READING_COMIC_READER,
                              arguments: recent.book.id,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 28),
                      Text(
                        '我的漫画 · ${shelf.length}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (shelf.isEmpty)
                SliverToBoxAdapter(
                  child: ReadingNotice(
                    '还没有收藏的漫画，去发现喜欢的故事。',
                    label: '发现漫画',
                    primaryAction: true,
                    actionIcon: Icons.search_rounded,
                    action: () => Get.toNamed(Routes.READING_COMIC_SEARCH),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                sliver: SliverGrid.builder(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 210,
                    mainAxisExtent: 270,
                    mainAxisSpacing: 18,
                    crossAxisSpacing: 18,
                  ),
                  itemCount: shelf.length,
                  itemBuilder: (context, index) {
                    final book = shelf[index].book;
                    return InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => Get.toNamed(
                        Routes.READING_COMIC_DETAIL,
                        arguments: book,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: SizedBox(
                              width: double.infinity,
                              child: ReadingCover(
                                book,
                                width: 160,
                                height: 210,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            book.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            book.author.isEmpty ? '作者未知' : book.author,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: colors.secondary,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 36),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '漫画来源 · ${controller.sources.length}',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (controller.sources.isEmpty)
                        Text(
                          '目前没有已发布的漫画源。来源验证通过后会在这里显示。',
                          style: TextStyle(color: colors.secondary),
                        ),
                      for (final source in controller.sources)
                        ListTile(
                          leading: const Icon(Icons.language_rounded),
                          title: Text(source.name),
                          subtitle: Text(Uri.parse(source.sourceUrl).host),
                          trailing: Text('版本 ${source.version}'),
                        ),
                      const SizedBox(height: 20),
                      Text(
                        '离线阅读 · ${(controller.cacheSize.value / 1048576).toStringAsFixed(1)} MB',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final job in controller.downloads.values)
                        ListTile(
                          title: Text(
                            controller
                                    .entries[job.bookId.split('|').first]
                                    ?.book
                                    .name ??
                                '漫画下载',
                          ),
                          subtitle: Text(
                            '${job.status} · ${job.completed} / ${job.total} 页',
                          ),
                          trailing: TextButton(
                            onPressed: job.status == 'running'
                                ? () => unawaited(controller.pauseDownload())
                                : () => unawaited(
                                    controller.resumeDownload(job.bookId),
                                  ),
                            child: Text(job.status == 'running' ? '暂停' : '继续'),
                          ),
                        ),
                      if (controller.cacheSize.value > 0)
                        TextButton.icon(
                          onPressed: () async {
                            await controller.clearCache();
                          },
                          icon: const Icon(Icons.cleaning_services_outlined),
                          label: const Text('清理漫画图片缓存'),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }),
  );
}

class ComicSearchView extends StatefulWidget {
  const ComicSearchView({super.key});
  @override
  State<ComicSearchView> createState() => _ComicSearchViewState();
}

class _ComicSearchViewState extends State<ComicSearchView> {
  final input = TextEditingController();
  final focus = FocusNode();
  final results = <ReadingBook>[];
  final failures = <String>[];
  CancelToken? token;
  int generation = 0;
  bool busy = false, searched = false;
  int page = 0;
  String keyword = '';
  ComicReadingSession get session => Get.find<ComicReadingSession>();

  Future<void> search({bool more = false}) async {
    final text = input.text.trim();
    if (text.isEmpty) return;
    final next = ++generation;
    token?.cancel();
    final request = session.token();
    token = request;
    final targetPage = more && text == keyword ? page + 1 : 1;
    setState(() {
      busy = true;
      searched = true;
      if (targetPage == 1) results.clear();
      failures.clear();
    });
    await session.ready;
    final sources = [...session.sources];
    var index = 0;
    Future<void> worker() async {
      while (index < sources.length && !request.isCancelled) {
        final source = sources[index++];
        try {
          final books = await session.engine.search(
            source.textCompatibleRules,
            text,
            token: request,
            page: targetPage,
          );
          if (!mounted ||
              !session.active ||
              next != generation ||
              request.isCancelled) {
            return;
          }
          setState(() {
            final ids = results.map((e) => e.id).toSet();
            results.addAll(books.where((e) => ids.add(e.id)));
          });
        } catch (error) {
          if (!mounted || next != generation || request.isCancelled) return;
          setState(
            () =>
                failures.add('${source.name}：${ReadingSession.message(error)}'),
          );
        }
      }
    }

    try {
      await Future.wait(
        List.generate(sources.length.clamp(0, 4), (_) => worker()),
      );
      if (mounted && next == generation && session.active) {
        setState(() {
          page = targetPage;
          keyword = text;
        });
      }
    } finally {
      session.release(request);
      if (mounted && next == generation) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    generation++;
    token?.cancel();
    input.dispose();
    focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    return ReadingShell(
      title: '发现漫画',
      bookStyle: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Material(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(28),
                  child: TextField(
                    controller: input,
                    focusNode: focus,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => search(),
                    decoration: InputDecoration(
                      hintText: '漫画名或作者',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: IconButton(
                        tooltip: busy ? '取消搜索' : '搜索',
                        onPressed: busy
                            ? () {
                                generation++;
                                token?.cancel();
                                setState(() => busy = false);
                              }
                            : () => search(),
                        icon: Icon(
                          busy
                              ? Icons.close_rounded
                              : Icons.arrow_forward_rounded,
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: BorderSide(color: colors.border),
                      ),
                    ),
                  ),
                ),
              ),
              if (busy) const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: !searched
                    ? const ReadingNotice('输入漫画名或作者，开始发现。')
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                        itemCount: results.length + failures.length + 1,
                        itemBuilder: (context, index) {
                          if (index < results.length) {
                            final book = results[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Material(
                                color: colors.surface,
                                borderRadius: BorderRadius.circular(20),
                                clipBehavior: Clip.antiAlias,
                                child: ListTile(
                                  leading: ReadingCover(book),
                                  title: Text(book.name),
                                  subtitle: Text(
                                    '${book.author} · ${session.source(book.sourceId)?.name ?? '来源未知'}',
                                  ),
                                  onTap: () => Get.toNamed(
                                    Routes.READING_COMIC_DETAIL,
                                    arguments: book,
                                  ),
                                ),
                              ),
                            );
                          }
                          if (index < results.length + failures.length) {
                            return Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                failures[index - results.length],
                                style: TextStyle(color: colors.secondary),
                              ),
                            );
                          }
                          if (results.isEmpty && failures.isEmpty && !busy) {
                            return const ReadingNotice('暂时没有结果，试试其他关键词。');
                          }
                          return Center(
                            child: ReadingActionButton(
                              label: '加载下一页',
                              icon: Icons.expand_more_rounded,
                              onPressed: busy || results.isEmpty
                                  ? null
                                  : () => search(more: true),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ComicDetailView extends StatefulWidget {
  const ComicDetailView({super.key});
  @override
  State<ComicDetailView> createState() => _ComicDetailViewState();
}

class _ComicDetailViewState extends State<ComicDetailView> {
  CancelToken? token;
  ComicEntry? entry;
  String error = '';
  bool loading = true;
  ComicReadingSession get session => Get.find<ComicReadingSession>();
  ReadingBook? get book =>
      Get.arguments is ReadingBook ? Get.arguments as ReadingBook : null;

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    final value = book;
    if (value == null) {
      setState(() {
        error = '漫画参数无效';
        loading = false;
      });
      return;
    }
    token?.cancel();
    final request = session.token();
    token = request;
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final loaded = await session.openBook(value, request);
      if (mounted && !request.isCancelled) setState(() => entry = loaded);
    } catch (cause) {
      if (mounted && !request.isCancelled) {
        setState(() => error = ReadingSession.message(cause));
      }
    } finally {
      session.release(request);
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  void dispose() {
    token?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    final value = entry;
    return ReadingShell(
      title: '漫画详情',
      bookStyle: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : value == null
              ? ReadingNotice(error, action: () => unawaited(load()))
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    LayoutBuilder(
                      builder: (context, box) {
                        final narrow = box.maxWidth < 530;
                        final cover = ReadingCover(
                          value.book,
                          width: 150,
                          height: 220,
                        );
                        final info = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              value.book.name,
                              style: TextStyle(
                                fontSize: narrow ? 24 : 30,
                                height: 1.25,
                                fontWeight: FontWeight.w700,
                                color: colors.foreground,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              value.book.author.isEmpty
                                  ? '作者未知'
                                  : value.book.author,
                              style: TextStyle(color: colors.secondary),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              session.source(value.book.sourceId)?.name ??
                                  '来源已下架',
                              style: TextStyle(color: colors.secondary),
                            ),
                          ],
                        );
                        return narrow
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  cover,
                                  const SizedBox(height: 18),
                                  info,
                                ],
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  cover,
                                  const SizedBox(width: 24),
                                  Expanded(child: info),
                                ],
                              );
                      },
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        ReadingActionButton(
                          label: '开始阅读',
                          icon: Icons.menu_book_rounded,
                          primary: true,
                          onPressed: () => Get.toNamed(
                            Routes.READING_COMIC_READER,
                            arguments: value.book.id,
                          ),
                        ),
                        ReadingActionButton(
                          label: value.onShelf ? '移出书架' : '加入书架',
                          icon: value.onShelf
                              ? Icons.bookmark_remove_outlined
                              : Icons.bookmark_add_outlined,
                          onPressed: () async {
                            await session.setShelf(
                              value.book.id,
                              !value.onShelf,
                            );
                            if (mounted) {
                              setState(
                                () => entry = session.entries[value.book.id],
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    if (value.book.intro.isNotEmpty) ...[
                      const SizedBox(height: 28),
                      Text(
                        '简介',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        value.book.intro,
                        style: TextStyle(height: 1.65, color: colors.secondary),
                      ),
                    ],
                    const SizedBox(height: 28),
                    Text(
                      '目录 · ${value.chapters.length}',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color: colors.foreground,
                      ),
                    ),
                    const SizedBox(height: 10),
                    ...value.chapters.map(
                      (chapter) => Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Material(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(14),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            title: Text(chapter.name),
                            trailing: IconButton(
                              tooltip: '下载${chapter.name}',
                              icon: const Icon(Icons.download_rounded),
                              onPressed: () async {
                                await session.downloadChapter(
                                  value.book.id,
                                  chapter,
                                );
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('已加入下载任务')),
                                  );
                                }
                              },
                            ),
                            onTap: () => Get.toNamed(
                              Routes.READING_COMIC_READER,
                              arguments: (value.book.id, chapter.url),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class ComicReaderView extends StatefulWidget {
  const ComicReaderView({super.key});
  @override
  State<ComicReaderView> createState() => _ComicReaderViewState();
}

class _ComicReaderViewState extends State<ComicReaderView> {
  final scroll = ScrollController();
  PageController? pageController;
  CancelToken? token;
  ComicEntry? entry;
  ReadingChapter? chapter;
  List<String> urls = [];
  List<GlobalKey> imageKeys = [];
  bool loading = true, horizontal = false;
  String error = '';
  int generation = 0, currentImage = 0;
  ComicReadingSession get session => Get.find<ComicReadingSession>();

  (String, String?)? get routeArgument {
    final raw = Get.arguments;
    if (raw is String) return (raw, null);
    if (raw is (String, String)) return raw;
    return null;
  }

  @override
  void initState() {
    super.initState();
    scroll.addListener(trackPosition);
    unawaited(start());
  }

  Future<void> start() async {
    await session.ready;
    if (!mounted || !session.active) return;
    final args = routeArgument;
    if (args == null) {
      setState(() {
        error = '漫画参数无效';
        loading = false;
      });
      return;
    }
    final saved = session.entries[args.$1];
    if (saved == null || saved.chapters.isEmpty) {
      setState(() {
        error = '请从漫画详情进入阅读';
        loading = false;
      });
      return;
    }
    entry = saved;
    final selected =
        saved.chapters.firstWhereOrNull((c) => c.url == args.$2) ??
        saved.chapters.firstWhereOrNull(
          (c) => c.url == saved.position?.chapterUrl,
        ) ??
        saved.chapters.first;
    await open(selected);
  }

  Future<void> open(ReadingChapter value, {bool lastImage = false}) async {
    final next = ++generation;
    token?.cancel();
    final request = session.token();
    token = request;
    setState(() {
      loading = true;
      error = '';
    });
    try {
      final images = await session.pages(entry!.book.id, value, request);
      if (!mounted ||
          !session.active ||
          next != generation ||
          request.isCancelled) {
        return;
      }
      if (images.isEmpty) throw StateError('此话没有可显示的图片');
      final restore = entry?.position;
      final index = lastImage
          ? images.length - 1
          : restore?.chapterUrl == value.url
          ? restore!.imageIndex
          : 0;
      final safe = index.clamp(0, images.length - 1);
      final oldPageController = pageController;
      pageController = PageController(initialPage: safe);
      setState(() {
        chapter = value;
        urls = images;
        imageKeys = List.generate(images.length, (_) => GlobalKey());
        currentImage = safe;
        loading = false;
      });
      if (oldPageController != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          oldPageController.dispose();
        });
      }
      session.position(
        entry!.book.id,
        ComicPosition(chapterUrl: value.url, imageIndex: safe),
      );
      if (!horizontal && safe > 0) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          final target = imageKeys[safe].currentContext;
          if (target != null) {
            Scrollable.ensureVisible(
              target,
              duration: const Duration(milliseconds: 250),
            );
          }
        });
      } else if (!horizontal && scroll.hasClients) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && scroll.hasClients) scroll.jumpTo(0);
        });
      }
    } catch (cause) {
      if (mounted && next == generation && !request.isCancelled) {
        setState(() {
          error = ReadingSession.message(cause);
          loading = false;
        });
      }
    } finally {
      session.release(request);
    }
  }

  void trackPosition() {
    if (horizontal || loading || chapter == null || entry == null) return;
    final height = MediaQuery.sizeOf(context).height;
    for (var index = 0; index < imageKeys.length; index++) {
      final box =
          imageKeys[index].currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) continue;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top + box.size.height > height * .3) {
        if (currentImage != index) setState(() => currentImage = index);
        session.position(
          entry!.book.id,
          ComicPosition(
            chapterUrl: chapter!.url,
            imageIndex: index,
            fraction: ((height * .3 - top) / box.size.height).clamp(0, 1),
          ),
        );
        break;
      }
    }
  }

  Future<void> step(int delta) async {
    final chapters = entry?.chapters ?? [];
    final current = chapters.indexWhere((c) => c.url == chapter?.url);
    final target = current + delta;
    if (target >= 0 && target < chapters.length) {
      await open(chapters[target], lastImage: delta < 0);
    }
  }

  void toggleLayout() {
    if (urls.isEmpty) return;
    final oldPageController = pageController;
    setState(() => horizontal = !horizontal);
    pageController = PageController(initialPage: currentImage);
    if (oldPageController != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        oldPageController.dispose();
      });
    }
  }

  @override
  void dispose() {
    generation++;
    token?.cancel();
    scroll.dispose();
    pageController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    return ReadingShell(
      title: chapter?.name ?? '漫画阅读',
      bookStyle: true,
      trailingAction: AdaptiveAppBarAction(
        iosSymbol: horizontal ? 'rectangle.portrait' : 'rectangle.landscape',
        icon: horizontal ? Icons.view_day_rounded : Icons.view_carousel_rounded,
        label: horizontal ? '切换纵向滚动' : '切换横向翻页',
        onPressed: toggleLayout,
      ),
      child: Column(
        children: [
          Expanded(
            child: urls.isEmpty
                ? ReadingNotice(
                    error.isEmpty ? '正在获取漫画内容' : error,
                    action: chapter == null
                        ? () => unawaited(start())
                        : () => unawaited(open(chapter!)),
                  )
                : horizontal
                ? PageView.builder(
                    controller: pageController,
                    itemCount: urls.length,
                    onPageChanged: (index) {
                      setState(() => currentImage = index);
                      session.position(
                        entry!.book.id,
                        ComicPosition(
                          chapterUrl: chapter!.url,
                          imageIndex: index,
                        ),
                      );
                    },
                    itemBuilder: (context, index) => _ComicImage(
                      session: session,
                      bookId: entry!.book.id,
                      url: urls[index],
                      fit: BoxFit.contain,
                    ),
                  )
                : ListView.builder(
                    controller: scroll,
                    itemCount: urls.length,
                    itemBuilder: (context, index) => Center(
                      key: imageKeys[index],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 900),
                        child: _ComicImage(
                          session: session,
                          bookId: entry!.book.id,
                          url: urls[index],
                          fit: BoxFit.fitWidth,
                        ),
                      ),
                    ),
                  ),
          ),
          if (urls.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: '上一话',
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed:
                        loading ||
                            entry == null ||
                            entry!.chapters.first.url == chapter?.url
                        ? null
                        : () => unawaited(step(-1)),
                  ),
                  Expanded(
                    child: Text(
                      '${currentImage + 1} / ${urls.length}',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: colors.secondary),
                    ),
                  ),
                  IconButton(
                    tooltip: '下一话',
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed:
                        loading ||
                            entry == null ||
                            entry!.chapters.last.url == chapter?.url
                        ? null
                        : () => unawaited(step(1)),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ComicImage extends StatefulWidget {
  const _ComicImage({
    required this.session,
    required this.bookId,
    required this.url,
    required this.fit,
  });
  final ComicReadingSession session;
  final String bookId, url;
  final BoxFit fit;
  @override
  State<_ComicImage> createState() => _ComicImageState();
}

class _ComicImageState extends State<_ComicImage> {
  CancelToken? token;
  Future<File>? future;
  @override
  void initState() {
    super.initState();
    load();
  }

  void load() {
    token?.cancel();
    final request = widget.session.token();
    token = request;
    future = widget.session
        .image(widget.bookId, widget.url, request)
        .whenComplete(() => widget.session.release(request));
  }

  @override
  void didUpdateWidget(covariant _ComicImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) load();
  }

  @override
  void dispose() {
    token?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<File>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return ReadingNotice(
          '图片加载失败',
          label: '重试',
          action: () => setState(load),
        );
      }
      if (!snapshot.hasData) {
        return const SizedBox(
          height: 260,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      return ComicPageImage(file: snapshot.data!, fit: widget.fit);
    },
  );
}

/// 普通阅读时让外层列表或 PageView 处理拖动，放大时才接管图片手势。
class ComicPageImage extends StatelessWidget {
  const ComicPageImage({super.key, required this.file, required this.fit});

  final File file;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () => showDialog<void>(
      context: context,
      builder: (dialogContext) {
        final colors = ReadingColors.of(dialogContext);
        return Dialog.fullscreen(
          backgroundColor: colors.background,
          child: SafeArea(
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExtendedImage.file(
                    file,
                    fit: BoxFit.contain,
                    mode: ExtendedImageMode.gesture,
                    initGestureConfigHandler: (_) => GestureConfig(
                      minScale: 1,
                      maxScale: 4,
                      animationMaxScale: 4.5,
                    ),
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: IconButton(
                    tooltip: '关闭图片放大',
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    icon: Icon(Icons.close_rounded, color: colors.foreground),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    ),
    child: Semantics(
      label: '漫画图片，点击放大',
      child: ExtendedImage.file(file, fit: fit),
    ),
  );
}
