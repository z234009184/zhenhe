import 'package:zhenhe/app/design/components/zh_nav_action.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../common/ios26_dialog.dart';
import '../../../data/reading/reading_library.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/components/zh_ambient_surface.dart';
import '../../../design/components/zh_feature_header.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
import '../../../routes/app_pages.dart';
import '../../../services/reading/reading_tts_service.dart';
import '../controllers/reading_session.dart';
import '../controllers/reading_search_controller.dart';
import '../controllers/reading_detail_controller.dart';
import '../controllers/comic_reading_session.dart';
import 'reading_widgets.dart';
import 'reading_style.dart';
import 'reading_tts_panel.dart';

class ReadingHomeView extends GetView<ReadingSession> {
  const ReadingHomeView({super.key, this.embedded = false});

  /// 作为文音 Tab 的分段时为一级页面，不显示标题栏与返回按钮。
  final bool embedded;

  @override
  Widget build(BuildContext context) => ReadingShell(
    title: '阅读',
    showNavigationBar: !embedded,
    child: Obx(() {
      final s = controller;
      final c = ZhColors.of(context);
      if (s.loading.value) {
        return Center(child: CircularProgressIndicator(color: c.teal));
      }
      final recent = s.recent;
      final shelf = s.shelf;
      final tts = Get.find<ReadingTtsService>();
      final speakingBook = tts.bookName.value;
      final comicRecent = Get.isRegistered<ComicReadingSession>()
          ? Get.find<ComicReadingSession>().recent
          : null;
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: ZhSize.contentMaxWidth),
          child: CustomScrollView(
            key: const PageStorageKey('reading-home'),
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  ZhSpace.lg,
                  ZhSpace.md,
                  ZhSpace.lg,
                  ZhSpace.xl,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ZhFeatureHeader(
                        title: '阅读时光',
                        subtitle: '留一段时间，给下一页。',
                        icon: Icons.auto_stories_rounded,
                        accent: c.teal,
                        compact: true,
                        trailing: Wrap(
                          spacing: ZhSpace.sm,
                          runSpacing: ZhSpace.sm,
                          children: [
                            _ReadingHomeAction(
                              label: '文字',
                              icon: Icons.auto_stories_rounded,
                              accent: c.teal,
                              selected: true,
                            ),
                            _ReadingHomeAction(
                              label: '漫画',
                              icon: Icons.collections_bookmark_rounded,
                              accent: c.blue,
                              onPressed: () =>
                                  Get.toNamed(Routes.READING_COMICS),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: ZhSpace.lg),
                      Wrap(
                        spacing: ZhSpace.sm,
                        runSpacing: ZhSpace.sm,
                        children: [
                          _ReadingHomeAction(
                            selected: true,
                            onPressed: () => Get.toNamed(Routes.READING_SEARCH),
                            icon: Icons.search_rounded,
                            label: '找一本书',
                            accent: c.teal,
                          ),
                          _ReadingHomeAction(
                            onPressed: () =>
                                Get.toNamed(Routes.READING_SOURCES),
                            icon: Icons.language_rounded,
                            label: '书源',
                            accent: c.blue,
                          ),
                          _ReadingHomeAction(
                            onPressed: () =>
                                Get.toNamed(Routes.READING_DOWNLOADS),
                            icon: Icons.download_rounded,
                            label: '离线下载',
                            accent: c.amber,
                          ),
                        ],
                      ),
                      if (s.error.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: ZhSpace.md),
                          child: Text(
                            s.error.value,
                            style: ZhTypography.callout(
                              c,
                            ).copyWith(color: c.error),
                          ),
                        ),
                      if (s.sourceError.value.isNotEmpty || s.sources.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: ZhSpace.sm),
                          child: TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: c.textSecondary,
                            ),
                            onPressed: () =>
                                Get.toNamed(Routes.READING_SOURCES),
                            icon: const Icon(Icons.info_outline),
                            label: const Text('书源暂不可用，查看同步状态'),
                          ),
                        ),
                      if (speakingBook.isNotEmpty) ...[
                        const SizedBox(height: ZhSpace.lg),
                        Material(
                          color: Color.alphaBlend(
                            c.teal.withValues(alpha: 0.07),
                            c.surface,
                          ),
                          borderRadius: BorderRadius.circular(ZhRadius.sheet),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: Icon(
                              Icons.record_voice_over_rounded,
                              color: c.teal,
                            ),
                            title: Text(
                              speakingBook,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              tts.chapterName.value.isEmpty
                                  ? '文字朗读'
                                  : tts.chapterName.value,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            trailing: IconButton(
                              tooltip: tts.playing.value ? '暂停朗读' : '继续朗读',
                              onPressed: () => tts.playing.value
                                  ? tts.pause()
                                  : tts.resume(),
                              icon: Icon(
                                tts.playing.value
                                    ? Icons.pause_rounded
                                    : Icons.play_arrow_rounded,
                              ),
                            ),
                            onTap: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              showDragHandle: true,
                              backgroundColor: ReadingColors.of(
                                context,
                                palette: s.settings.value.palette,
                              ).surface,
                              builder: (_) => ReadingTtsPanel(
                                service: tts,
                                palette: s.settings.value.palette,
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (recent != null) ...[
                        const SizedBox(height: ZhSpace.xl),
                        _ReadingHomeHeading(
                          title: '继续阅读',
                          icon: Icons.bookmark_rounded,
                          accent: c.teal,
                        ),
                        const SizedBox(height: ZhSpace.md),
                        Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(ZhRadius.hero),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(ZhRadius.hero),
                            onTap: () => Get.toNamed(
                              Routes.READING_READER,
                              arguments: recent.book.id,
                            ),
                            child: ZhAmbientSurface(
                              accent: c.teal,
                              padding: const EdgeInsets.all(ZhSpace.lg),
                              child: Row(
                                children: [
                                  ReadingCover(
                                    recent.book,
                                    width: ZhSize.featureArt,
                                    height: ZhSize.featureArt + ZhSpace.xxl,
                                  ),
                                  const SizedBox(width: ZhSpace.lg),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          recent.book.name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: ZhTypography.headline(c),
                                        ),
                                        const SizedBox(height: ZhSpace.sm),
                                        Text(
                                          recent.chapters
                                                  .firstWhereOrNull(
                                                    (chapter) =>
                                                        chapter.url ==
                                                        recent
                                                            .position
                                                            ?.chapterUrl,
                                                  )
                                                  ?.name ??
                                              '已读进度',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: ZhTypography.callout(c),
                                        ),
                                        const SizedBox(height: ZhSpace.md),
                                        ClipRRect(
                                          borderRadius: BorderRadius.circular(
                                            ZhRadius.poster,
                                          ),
                                          child: LinearProgressIndicator(
                                            value: recent.chapters.isEmpty
                                                ? 0
                                                : (recent.chapters.indexWhere(
                                                            (chapter) =>
                                                                chapter.url ==
                                                                recent
                                                                    .position
                                                                    ?.chapterUrl,
                                                          ) +
                                                          1) /
                                                      recent.chapters.length,
                                            color: c.teal,
                                            backgroundColor: c.teal.withValues(
                                              alpha: 0.14,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: ZhSpace.sm),
                                        Text(
                                          '继续阅读',
                                          style: ZhTypography.caption(
                                            c,
                                          ).copyWith(color: c.teal),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: ZhSpace.sm),
                                  Icon(
                                    Icons.arrow_forward_rounded,
                                    size: ZhSpace.xl,
                                    color: c.teal,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                      if (comicRecent != null) ...[
                        const SizedBox(height: ZhSpace.md),
                        Material(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(ZhRadius.sheet),
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            leading: ReadingCover(comicRecent.book),
                            title: Text(
                              comicRecent.book.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            subtitle: Text(
                              '继续漫画 · 第 ${comicRecent.position!.imageIndex + 1} 页',
                            ),
                            trailing: Icon(
                              Icons.arrow_forward_rounded,
                              color: c.blue,
                            ),
                            onTap: () => Get.toNamed(
                              Routes.READING_COMIC_READER,
                              arguments: comicRecent.book.id,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: ZhSpace.xl),
                      _ReadingHomeHeading(
                        title: '我的书架 · ${shelf.length}',
                        icon: Icons.library_books_rounded,
                        accent: c.teal,
                      ),
                    ],
                  ),
                ),
              ),
              if (shelf.isEmpty)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    ZhSpace.lg,
                    0,
                    ZhSpace.lg,
                    ZhSpace.xxl,
                  ),
                  sliver: SliverToBoxAdapter(
                    child: ZhAmbientSurface(
                      accent: c.teal,
                      child: Column(
                        children: [
                          Icon(
                            Icons.auto_stories_outlined,
                            size: ZhSize.featureIcon,
                            color: c.teal,
                          ),
                          const SizedBox(height: ZhSpace.md),
                          Text('书架还空着', style: ZhTypography.headline(c)),
                          const SizedBox(height: ZhSpace.sm),
                          Text(
                            '找到喜欢的书，把它留在这里。',
                            style: ZhTypography.callout(c),
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: ZhSpace.lg),
                          _ReadingHomeAction(
                            label: '去找书',
                            icon: Icons.search_rounded,
                            accent: c.teal,
                            selected: true,
                            onPressed: () => Get.toNamed(Routes.READING_SEARCH),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  ZhSpace.lg,
                  0,
                  ZhSpace.lg,
                  ZhSpace.xxl,
                ),
                sliver: SliverGrid.builder(
                  gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent:
                        ZhSize.featureArt * 2 + ZhSize.featureIcon,
                    mainAxisExtent:
                        275 +
                        28 *
                            (MediaQuery.textScalerOf(context).scale(1) - 1)
                                .clamp(0, 3),
                    mainAxisSpacing: ZhSpace.xl,
                    crossAxisSpacing: ZhSpace.lg,
                  ),
                  itemCount: shelf.length,
                  itemBuilder: (context, index) {
                    final e = shelf[index];
                    return Semantics(
                      button: true,
                      label: '打开 ${e.book.name}',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(ZhRadius.card),
                        onTap: () => Get.toNamed(
                          Routes.READING_DETAIL,
                          arguments: e.book,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: SizedBox(
                                width: double.infinity,
                                child: ReadingCover(
                                  e.book,
                                  width: ZhSize.featureArt * 2,
                                  height:
                                      ZhSize.featureArt * 2 +
                                      ZhSize.featureIcon,
                                ),
                              ),
                            ),
                            const SizedBox(height: ZhSpace.md),
                            Text(
                              e.book.name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.body(
                                c,
                              ).copyWith(fontWeight: FontWeight.w600),
                            ),
                            Text(
                              e.book.author.isEmpty ? '作者未知' : e.book.author,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.caption(c),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );
    }),
  );
}

class _ReadingHomeAction extends StatelessWidget {
  const _ReadingHomeAction({
    required this.label,
    required this.icon,
    required this.accent,
    this.onPressed,
    this.selected = false,
  });

  final String label;
  final IconData icon;
  final Color accent;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Semantics(
      selected: selected,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          minimumSize: const Size(ZhSize.minTap, ZhSize.button),
          padding: const EdgeInsets.symmetric(
            horizontal: ZhSpace.lg,
            vertical: ZhSpace.md,
          ),
          foregroundColor: accent,
          disabledForegroundColor: accent,
          backgroundColor: selected
              ? accent.withValues(alpha: 0.14)
              : c.surface,
          disabledBackgroundColor: accent.withValues(alpha: 0.14),
          side: BorderSide(
            color: accent.withValues(alpha: selected ? 0.2 : 0.12),
          ),
          textStyle: ZhTypography.callout(
            c,
          ).copyWith(fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(ZhRadius.card),
          ),
          iconSize: ZhSpace.xl,
        ),
        onPressed: onPressed,
        icon: Icon(icon),
        label: Text(label),
      ),
    );
  }
}

class _ReadingHomeHeading extends StatelessWidget {
  const _ReadingHomeHeading({
    required this.title,
    required this.icon,
    required this.accent,
  });

  final String title;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Row(
      children: [
        Icon(icon, color: accent, size: ZhSpace.xl),
        const SizedBox(width: ZhSpace.sm),
        Expanded(
          child: Text(title, style: ZhTypography.title(ZhColors.of(context))),
        ),
      ],
    ),
  );
}

class ReadingSearchView extends StatefulWidget {
  const ReadingSearchView({super.key});
  @override
  State<ReadingSearchView> createState() => _ReadingSearchViewState();
}

class _ReadingSearchViewState extends State<ReadingSearchView> {
  final input = TextEditingController();
  final scroll = ScrollController();
  ReadingSearchController get c => Get.find<ReadingSearchController>();

  void _submit() {
    FocusScope.of(context).unfocus();
    if (scroll.hasClients) scroll.jumpTo(0);
    c.search(input.text);
  }

  @override
  void dispose() {
    input.dispose();
    scroll.dispose();
    super.dispose();
  }

  Widget _searchField(BuildContext context, ReadingColors colors) {
    final inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(24),
      borderSide: BorderSide(color: colors.border),
    );
    return Obx(
      () => TextField(
        key: const ValueKey('reading-search-input'),
        controller: input,
        style: TextStyle(color: colors.foreground, fontSize: 16),
        textInputAction: TextInputAction.search,
        onChanged: (value) {
          if (value.trim().isEmpty) c.clear();
          setState(() {});
        },
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: '书名、作者或你想读的故事',
          hintStyle: TextStyle(color: colors.secondary),
          prefixIcon: Icon(Icons.search_rounded, color: colors.secondary),
          suffixIcon: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c.searching.value)
                IconButton(
                  tooltip: '取消搜索',
                  onPressed: c.cancel,
                  icon: const Icon(Icons.close_rounded),
                )
              else if (input.text.isNotEmpty)
                IconButton(
                  tooltip: '清空搜索',
                  onPressed: () {
                    input.clear();
                    c.clear();
                    if (scroll.hasClients) scroll.jumpTo(0);
                    setState(() {});
                  },
                  icon: const Icon(Icons.close_rounded),
                ),
              IconButton(
                tooltip: '搜索书籍',
                onPressed: input.text.trim().isEmpty ? null : _submit,
                icon: Icon(
                  Icons.arrow_forward_rounded,
                  color: input.text.trim().isEmpty
                      ? colors.secondary
                      : AppColors.primary,
                ),
              ),
            ],
          ),
          filled: true,
          fillColor: colors.surface,
          border: inputBorder,
          enabledBorder: inputBorder,
          focusedBorder: inputBorder.copyWith(
            borderSide: BorderSide(
              color: AppColors.primary.withValues(alpha: .65),
              width: 1.5,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 17,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context);
    final compact = MediaQuery.sizeOf(context).width < 600;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final inset = compact ? 20.0 : 32.0;
    final fieldHeight =
        84.0 + (MediaQuery.textScalerOf(context).scale(16) - 16).clamp(0, 48);
    return ReadingShell(
      title: '发现好书',
      bookStyle: true,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: Obx(
            () => CustomScrollView(
              key: const PageStorageKey('reading-search-scroll'),
              controller: scroll,
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                if (!keyboardOpen)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(inset, 22, inset, 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '下一本想读的书，从这里开始。',
                            style: TextStyle(
                              fontSize: compact ? 23 : 28,
                              height: 1.25,
                              fontWeight: FontWeight.w600,
                              color: colors.foreground,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '按书名或作者寻找，来自你已同步的书源。',
                            style: TextStyle(
                              fontSize: 14,
                              color: colors.secondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _PinnedReadingSearchHeader(
                    extent: fieldHeight,
                    background: colors.background,
                    border: colors.border,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(inset, 8, inset, 12),
                      child: _searchField(context, colors),
                    ),
                  ),
                ),
                if (c.session.sources.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: keyboardOpen
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                '暂无可用书源，请先同步书源。',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: colors.secondary),
                              ),
                            ),
                          )
                        : ReadingNotice(
                            '暂无可用书源，请先同步书源。',
                            action: () => Get.toNamed(Routes.READING_SOURCES),
                            label: '查看书源',
                          ),
                  )
                else ...[
                  if (c.searching.value)
                    SliverToBoxAdapter(
                      child: LinearProgressIndicator(
                        minHeight: 2,
                        color: AppColors.primary,
                        backgroundColor: colors.border,
                      ),
                    ),
                  if (c.searched.value)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 8, inset, 10),
                        child: Text(
                          '已返回 ${c.completed.value} / ${c.total.value} 个书源 · ${c.results.length} 本',
                          style: TextStyle(
                            fontSize: 13,
                            color: colors.secondary,
                          ),
                        ),
                      ),
                    ),
                  if (c.failures.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 12),
                        child: Material(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(18),
                          child: ExpansionTile(
                            key: const PageStorageKey(
                              'reading-search-failures',
                            ),
                            title: Text('${c.failures.length} 个书源未返回结果'),
                            children: c.failures.entries
                                .map(
                                  (e) => ListTile(
                                    title: Text(e.key),
                                    subtitle: Text(e.value),
                                    trailing: c.loginRequired[e.key] == null
                                        ? null
                                        : TextButton.icon(
                                            icon: const Icon(
                                              Icons.login_rounded,
                                            ),
                                            label: const Text('登录站点'),
                                            onPressed: () async {
                                              final result = await Get.toNamed(
                                                Routes.READING_SITE_LOGIN,
                                                arguments:
                                                    c.loginRequired[e.key],
                                              );
                                              if (result == true &&
                                                  c.session.active) {
                                                await c.search(input.text);
                                              }
                                            },
                                          ),
                                  ),
                                )
                                .toList(),
                          ),
                        ),
                      ),
                    ),
                  if (c.results.isEmpty)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: keyboardOpen
                          ? Center(
                              child: Text(
                                c.searching.value
                                    ? '正在书海中寻找…'
                                    : '输入书名或作者，开始发现。',
                                style: TextStyle(color: colors.secondary),
                              ),
                            )
                          : ReadingNotice(
                              c.searching.value
                                  ? '正在书海中寻找…'
                                  : c.searched.value
                                  ? '没有找到相关书籍，试试其他关键词。'
                                  : '输入书名或作者，开始发现。',
                            ),
                    )
                  else
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 24),
                      sliver: SliverList.builder(
                        itemCount: c.results.length + 1,
                        itemBuilder: (context, i) {
                          if (i == c.results.length) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: TextButton(
                                  onPressed: c.searching.value
                                      ? null
                                      : () => c.search(input.text, more: true),
                                  child: const Text('加载下一页'),
                                ),
                              ),
                            );
                          }
                          final book = c.results[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Material(
                              color: colors.surface,
                              borderRadius: BorderRadius.circular(18),
                              clipBehavior: Clip.antiAlias,
                              child: ReadingBookTile(
                                book,
                                subtitle:
                                    '${book.author.isEmpty ? "作者未知" : book.author}\n${c.session.source(book.sourceId)?.name ?? "书源已下架"}',
                                onTap: () => Get.toNamed(
                                  Routes.READING_DETAIL,
                                  arguments: book,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PinnedReadingSearchHeader extends SliverPersistentHeaderDelegate {
  const _PinnedReadingSearchHeader({
    required this.extent,
    required this.background,
    required this.border,
    required this.child,
  });
  final double extent;
  final Color background, border;
  final Widget child;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;
  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) => SizedBox.expand(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        border: Border(
          bottom: BorderSide(
            color: overlapsContent ? border : Colors.transparent,
          ),
        ),
      ),
      child: child,
    ),
  );

  @override
  bool shouldRebuild(covariant _PinnedReadingSearchHeader oldDelegate) =>
      extent != oldDelegate.extent ||
      background != oldDelegate.background ||
      border != oldDelegate.border ||
      child != oldDelegate.child;
}

class ReadingDetailView extends GetView<ReadingDetailController> {
  const ReadingDetailView({super.key});
  @override
  Widget build(BuildContext context) => ReadingShell(
    title: '书籍详情',
    bookStyle: true,
    child: Obx(() {
      final c = controller, s = c.session;
      final colors = ReadingColors.of(context);
      if (c.loading.value) {
        return const Center(child: CircularProgressIndicator());
      }
      if (c.error.value.isNotEmpty) {
        return ReadingNotice(
          c.error.value,
          label: c.loginRequired.value ? '登录站点' : '重试',
          action: c.loginRequired.value
              ? () async {
                  final sourceId = c.book?.sourceId;
                  if (sourceId == null) return;
                  final result = await Get.toNamed(
                    Routes.READING_SITE_LOGIN,
                    arguments: sourceId,
                  );
                  if (result == true && c.session.active) await c.load();
                }
              : c.load,
        );
      }
      final e = s.entries[c.book?.id];
      if (e == null) return const ReadingNotice('书籍暂不可用');
      final compact = MediaQuery.sizeOf(context).width < 600;
      final inset = compact ? 20.0 : 32.0;
      final sourceLabel =
          s.source(e.book.sourceId)?.name ?? '书源不可用 · 已缓存内容仍可阅读';
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 880),
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 20, inset, 0),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(compact ? 20 : 28),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(color: colors.border),
                        ),
                        child: Flex(
                          direction: compact ? Axis.vertical : Axis.horizontal,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ReadingCover(
                              e.book,
                              width: compact ? 108 : 132,
                              height: compact ? 152 : 184,
                            ),
                            SizedBox(
                              width: compact ? 0 : 26,
                              height: compact ? 18 : 0,
                            ),
                            if (compact)
                              _ReadingBookHeading(
                                entry: e,
                                colors: colors,
                                sourceLabel: sourceLabel,
                              )
                            else
                              Expanded(
                                child: _ReadingBookHeading(
                                  entry: e,
                                  colors: colors,
                                  sourceLabel: sourceLabel,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ReadingActionButton(
                            key: const ValueKey('reading-detail-read'),
                            primary: true,
                            onPressed: e.chapters.isEmpty
                                ? null
                                : () => Get.toNamed(
                                    Routes.READING_READER,
                                    arguments: e.book.id,
                                  ),
                            icon: Icons.auto_stories_rounded,
                            label: e.position == null ? '开始阅读' : '继续阅读',
                          ),
                          ReadingActionButton(
                            key: const ValueKey('reading-detail-shelf'),
                            onPressed: () => readingAction(
                              s,
                              () => s.setShelf(e.book.id, !e.onShelf),
                            ),
                            icon: e.onShelf
                                ? Icons.bookmark_remove_rounded
                                : Icons.bookmark_add_rounded,
                            label: e.onShelf ? '移出书架' : '加入书架',
                          ),
                          ReadingActionButton(
                            key: const ValueKey('reading-detail-download'),
                            onPressed: e.chapters.isEmpty
                                ? null
                                : () async {
                                    await readingAction(
                                      s,
                                      () => s.startDownload(e.book.id),
                                    );
                                    if (s.active) {
                                      Get.toNamed(Routes.READING_DOWNLOADS);
                                    }
                                  },
                            icon: Icons.download_rounded,
                            label: '下载全书',
                          ),
                        ],
                      ),
                      if (s.error.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            s.error.value,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      const SizedBox(height: 36),
                      Text(
                        '内容简介',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: colors.foreground,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(compact ? 20 : 26),
                        decoration: BoxDecoration(
                          color: colors.surface,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          e.book.intro.isEmpty ? '暂无简介' : e.book.intro,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.75,
                            color: colors.foreground,
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                      Row(
                        children: [
                          Text(
                            '目录',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              color: colors.foreground,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            '${e.chapters.length} 章',
                            style: TextStyle(
                              fontSize: 13,
                              color: colors.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: e.chapters.length,
                itemBuilder: (context, i) {
                  final chapter = e.chapters[i];
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: inset),
                    child: Column(
                      children: [
                        ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 8,
                          ),
                          title: Text(
                            chapter.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(color: colors.foreground),
                          ),
                          leading: SizedBox(
                            width: 32,
                            child: Text(
                              '${i + 1}',
                              style: TextStyle(color: colors.secondary),
                            ),
                          ),
                          trailing: e.cachedVersions.containsKey(chapter.url)
                              ? Icon(
                                  Icons.offline_pin_outlined,
                                  size: 18,
                                  color: colors.secondary,
                                )
                              : null,
                          onTap: () {
                            s.position(
                              e.book.id,
                              ReadingPosition(chapterUrl: chapter.url),
                            );
                            Get.toNamed(
                              Routes.READING_READER,
                              arguments: e.book.id,
                            );
                          },
                        ),
                        Divider(height: 1, color: colors.border),
                      ],
                    ),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 32)),
            ],
          ),
        ),
      );
    }),
  );
}

class _ReadingBookHeading extends StatelessWidget {
  const _ReadingBookHeading({
    required this.entry,
    required this.colors,
    required this.sourceLabel,
  });
  final ReadingEntry entry;
  final ReadingColors colors;
  final String sourceLabel;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        entry.book.name,
        maxLines: 3,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 26,
          height: 1.28,
          fontWeight: FontWeight.w600,
          color: colors.foreground,
        ),
      ),
      const SizedBox(height: 12),
      Text(
        entry.book.author.isEmpty ? '作者未知' : entry.book.author,
        style: TextStyle(fontSize: 15, color: colors.secondary),
      ),
      const SizedBox(height: 16),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: colors.background,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          sourceLabel,
          style: TextStyle(fontSize: 13, color: colors.secondary),
        ),
      ),
    ],
  );
}

class ReadingSourcesView extends GetView<ReadingSession> {
  const ReadingSourcesView({super.key});
  @override
  Widget build(BuildContext context) => Obx(() {
    final colors = ReadingColors.of(context);
    final syncing = controller.syncing.value;
    final fromCache = controller.fromCache.value;
    final sources = controller.sources.toList();
    final sourceError = controller.sourceError.value;
    return ReadingShell(
      title: '书源管理',
      bookStyle: true,
      trailingAction: ZhNavAction(
        icon: Icons.refresh_rounded,
        label: syncing ? '正在同步书源' : '刷新书源',
        onPressed: () {
          if (!controller.syncing.value) {
            readingAction(controller, controller.refreshSources);
          }
        },
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 900),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
            children: [
              Text(
                '云端书源',
                style: TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.w600,
                  color: colors.foreground,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '由后台维护与发布。内容直接请求对应站点，部分书源可能因站点变化暂时不可用。',
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: colors.secondary,
                ),
              ),
              const SizedBox(height: 24),
              Material(
                color: colors.surface,
                borderRadius: BorderRadius.circular(20),
                clipBehavior: Clip.antiAlias,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(
                    children: [
                      Icon(
                        sourceError.isNotEmpty
                            ? Icons.cloud_off_rounded
                            : fromCache
                            ? Icons.cloud_off_rounded
                            : Icons.cloud_done_rounded,
                        size: 22,
                        color: colors.secondary,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              sourceError.isNotEmpty
                                  ? '书源同步未完成'
                                  : fromCache
                                  ? '正在使用本机快照'
                                  : '云端书源已同步',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: colors.foreground,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              sourceError.isNotEmpty
                                  ? '请检查错误信息后重试'
                                  : fromCache
                                  ? '网络不可用，仍可使用已保存的书源'
                                  : '当前云端快照 · ${sources.length} 个可用书源',
                              style: TextStyle(
                                fontSize: 13,
                                color: colors.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (syncing) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(minHeight: 2),
              ],
              if (sourceError.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  sourceError,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (controller.rejectedSources.value > 0) ...[
                const SizedBox(height: 14),
                Text(
                  '${controller.rejectedSources.value} 个书源不兼容，已跳过；请联系后台检查规则。',
                  style: TextStyle(color: colors.secondary),
                ),
              ],
              const SizedBox(height: 30),
              Text(
                '可用书源',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: colors.foreground,
                ),
              ),
              const SizedBox(height: 12),
              if (sources.isEmpty) const ReadingNotice('没有已启用且兼容的书源'),
              if (controller.compatibilityIssues.isNotEmpty)
                Material(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: const PageStorageKey('reading-source-issues'),
                    title: const Text('查看不兼容规则'),
                    children: controller.compatibilityIssues
                        .map((message) => ListTile(title: Text(message)))
                        .toList(),
                  ),
                ),
              ...sources.map((source) {
                final host = Uri.tryParse(source.sourceUrl)?.host ?? '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: colors.surface,
                    borderRadius: BorderRadius.circular(18),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundColor: colors.background,
                            child: Icon(
                              Icons.menu_book_rounded,
                              size: 20,
                              color: colors.secondary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  source.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600,
                                    color: colors.foreground,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  host,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: colors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            source.authPolicy == 'none'
                                ? '静态规则 · v${source.version}'
                                : controller.cookieBridge.supported
                                ? '可登录站点 · v${source.version}'
                                : '当前平台暂不支持 · v${source.version}',
                            style: TextStyle(
                              fontSize: 12,
                              color: colors.secondary,
                            ),
                          ),
                          if (source.authPolicy != 'none' &&
                              controller.cookieBridge.supported)
                            PopupMenuButton<String>(
                              tooltip: '站点登录选项',
                              icon: Icon(
                                Icons.more_horiz_rounded,
                                color: colors.foreground,
                              ),
                              onSelected: (action) async {
                                if (action == 'login') {
                                  await Get.toNamed(
                                    Routes.READING_SITE_LOGIN,
                                    arguments: source.id,
                                  );
                                } else if (action == 'logout') {
                                  try {
                                    await controller.logoutSite(source);
                                    Get.snackbar('站点登录', '已退出 ${source.name}');
                                  } catch (e) {
                                    Get.snackbar(
                                      '站点登录',
                                      ReadingSession.message(e),
                                    );
                                  }
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'login',
                                  child: Text('登录／重新登录'),
                                ),
                                PopupMenuItem(
                                  value: 'logout',
                                  child: Text('退出站点登录'),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  });
}

class ReadingDownloadsView extends GetView<ReadingSession> {
  const ReadingDownloadsView({super.key});
  @override
  Widget build(BuildContext context) => ReadingShell(
    title: '离线阅读',
    trailingAction: ZhNavAction(
      icon: Icons.delete_outline_rounded,
      label: '清理正文缓存',
      onPressed: () => showIOS26Dialog(
        context: context,
        title: '清理正文缓存？',
        content: '将停止阅读请求与下载，保留书架、目录、书签和阅读进度。',
        actions: [
          iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
          iOS26DialogAction(
            label: '清理',
            isDestructive: true,
            onPressed: () {
              Get.back();
              readingAction(controller, controller.clearCache);
            },
          ),
        ],
      ),
    ),
    child: Obx(
      () => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            '正文缓存 ${(controller.cacheSize.value / 1024 / 1024).toStringAsFixed(2)} MB',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          const Text('已读章节自动保存，并预取下一章。下载按章节依次进行；退出账号或重启后需手动继续。'),
          if (controller.error.value.isNotEmpty) Text(controller.error.value),
          if (controller.downloads.isEmpty)
            const ReadingNotice('还没有下载任务\n在书籍详情中选择「下载全书」。'),
          ...controller.downloads.values.map((d) {
            final book = controller.entries[d.bookId]?.book;
            return Card(
              color: AppColors.cardBackground,
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book?.name ?? '书籍',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: d.total == 0
                          ? 0
                          : (d.completed / d.total).clamp(0, 1),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${{"running": "下载中", "paused": "已暂停", "failed": "下载失败", "completed": "下载完成"}[d.status] ?? d.status} · ${d.completed} / ${d.total} 章',
                    ),
                    if (d.message.isNotEmpty) Text(d.message),
                    Wrap(
                      spacing: 10,
                      children: [
                        if (d.status != 'completed')
                          TextButton(
                            onPressed: () => readingAction(
                              controller,
                              d.status == 'running'
                                  ? controller.pauseDownload
                                  : () => controller.startDownload(d.bookId),
                            ),
                            child: Text(
                              d.status == 'running'
                                  ? '暂停'
                                  : d.status == 'failed'
                                  ? '重试'
                                  : '继续下载',
                            ),
                          ),
                        TextButton(
                          onPressed: () => Get.toNamed(
                            Routes.READING_READER,
                            arguments: d.bookId,
                          ),
                          child: const Text('阅读'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    ),
  );
}
