import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/colors/app_colors.dart';
import '../controllers/shortplay_player_route_controller.dart';
import '../models/shortplay_episode_groups.dart';

class ShortplayEpisodePanel extends StatefulWidget {
  const ShortplayEpisodePanel({
    super.key,
    required this.controller,
    required this.landscape,
    required this.onClose,
    required this.onSelect,
    this.persistent = false,
  });
  final ShortplayPlayerRouteController controller;
  final bool landscape;
  final bool persistent;
  final VoidCallback onClose;
  final Future<void> Function(int) onSelect;
  @override
  State<ShortplayEpisodePanel> createState() => _ShortplayEpisodePanelState();
}

class _ShortplayEpisodePanelState extends State<ShortplayEpisodePanel> {
  late int _group = shortplayGroupForEpisode(
    widget.controller.selectedEpisodeIndex,
    widget.controller.episodes.length,
  );
  final _tabs = ScrollController(), _grid = ScrollController();
  bool _introExpanded = false, _titleMode = false;
  bool _positioned = false;
  double _tabExtent = 80;
  int? _lastCurrent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_tabs.hasClients) return;
      _tabs.jumpTo(
        (_group * _tabExtent - 24).clamp(0.0, _tabs.position.maxScrollExtent),
      );
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    _grid.dispose();
    super.dispose();
  }

  void _positionCurrent(int columns, int start, double rowHeight) {
    if (_positioned) return;
    _positioned = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_grid.hasClients) return;
      final relative = widget.controller.selectedEpisodeIndex - start;
      if (relative >= 0 && relative < 30) {
        final offset = (relative ~/ columns) * rowHeight;
        _grid.jumpTo(offset.clamp(0.0, _grid.position.maxScrollExtent));
      }
    });
  }

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.background,
    borderRadius: widget.landscape
        ? const BorderRadius.horizontal(left: Radius.circular(20))
        : const BorderRadius.vertical(top: Radius.circular(22)),
    clipBehavior: Clip.antiAlias,
    child: LayoutBuilder(
      builder: (context, constraints) => Obx(() {
        final c = widget.controller;
        final series = c.selectedSeries.value ?? c.seriesToPlay;
        final groups = shortplayEpisodeGroups(c.episodes.length);
        final current = c.selectedEpisodeIndex;
        if (widget.persistent && current != _lastCurrent) {
          _lastCurrent = current;
          _group = shortplayGroupForEpisode(current, c.episodes.length);
          _positioned = false;
        }
        final group = groups.isEmpty
            ? null
            : groups[_group.clamp(0, groups.length - 1)];
        final playing = c.playback.value?.playing.value ?? false;
        final hasTitles =
            series != null && shortplayHasEpisodeTitles(c.episodes, series);
        final labelMeasure = TextPainter(
          text: TextSpan(
            text: groups.isEmpty ? '' : groups.last.label,
            style: DefaultTextStyle.of(
              context,
            ).style.copyWith(fontSize: 13, fontWeight: FontWeight.w700),
          ),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        final tabWidth = math.max(76.0, labelMeasure.width.ceilToDouble() + 20);
        labelMeasure.dispose();
        _tabExtent = tabWidth + 4;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 短屏或放大字体时资料区可滚动，始终为剧集保留可点击空间。
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(0, constraints.maxHeight - 50 - 72),
              ),
              child: SingleChildScrollView(
                key: const ValueKey('shortplay-episode-info'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!widget.landscape)
                      Padding(
                        padding: const EdgeInsets.only(top: 9, bottom: 3),
                        child: Center(
                          child: Container(
                            width: 32,
                            height: 3,
                            decoration: BoxDecoration(
                              color: AppColors.textTertiary.withValues(
                                alpha: .3,
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
                      child: Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(7),
                            child: SizedBox(
                              width: 44,
                              height: 62,
                              child: c.offlineOnly || series?.cover == null
                                  ? _coverPlaceholder()
                                  : Image.network(
                                      series!.cover.toString(),
                                      fit: BoxFit.cover,
                                      cacheWidth: 132,
                                      errorBuilder: (_, _, _) =>
                                          _coverPlaceholder(),
                                    ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  series?.title ?? '短剧',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${series?.status.isNotEmpty == true ? '${series!.status} · ' : ''}共${c.episodes.length}集${current >= 0 ? ' · 第${current + 1}集' : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!widget.persistent)
                            IconButton(
                              tooltip: '关闭选集',
                              onPressed: widget.onClose,
                              icon: Icon(
                                Icons.close_rounded,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if ((series?.intro ?? '').trim().isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: SizedBox(
                          height: math.min(
                            math.max(
                              _introExpanded ? 104.0 : 84.0,
                              constraints.maxHeight *
                                  (_introExpanded ? .34 : .24),
                            ),
                            _introExpanded ? 150 : 104,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: _introExpanded
                                    ? SingleChildScrollView(
                                        child: Text(
                                          series!.intro,
                                          style: _introStyle,
                                        ),
                                      )
                                    : Text(
                                        series!.intro,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: _introStyle,
                                      ),
                              ),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton(
                                  onPressed: () => setState(
                                    () => _introExpanded = !_introExpanded,
                                  ),
                                  style: TextButton.styleFrom(
                                    padding: EdgeInsets.zero,
                                    foregroundColor: AppColors.textSecondary,
                                    minimumSize: const Size(68, 44),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        _introExpanded ? '收起简介' : '展开简介',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                      const SizedBox(width: 2),
                                      Icon(
                                        _introExpanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 16,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 44,
              child: Row(
                children: [
                  Expanded(
                    child: ListView.separated(
                      controller: _tabs,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: groups.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 4),
                      itemBuilder: (context, index) => SizedBox(
                        width: tabWidth,
                        child: TextButton(
                          onPressed: () => setState(() {
                            _group = index;
                            _positioned = false;
                            if (_grid.hasClients) _grid.jumpTo(0);
                          }),
                          style: TextButton.styleFrom(
                            foregroundColor: index == _group
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            minimumSize: const Size(76, 44),
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                          ),
                          child: Text(
                            groups[index].label,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: index == _group
                                  ? FontWeight.w700
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (hasTitles)
                    IconButton(
                      tooltip: _titleMode ? '序号选集' : '标题选集',
                      onPressed: () => setState(() {
                        _titleMode = !_titleMode;
                        _positioned = false;
                      }),
                      icon: Icon(
                        _titleMode
                            ? Icons.grid_view_rounded
                            : Icons.format_list_numbered_rounded,
                        size: 19,
                        color: AppColors.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: group == null
                  ? Center(
                      child: Text(
                        '暂无可用剧集',
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    )
                  : LayoutBuilder(
                      builder: (context, gridConstraints) {
                        final columns = ((gridConstraints.maxWidth - 24) / 56)
                            .floor()
                            .clamp(4, 6);
                        final titleMode = _titleMode && hasTitles;
                        final rowHeight = math.max(
                          48.0,
                          MediaQuery.textScalerOf(context).scale(14) * 1.4 + 16,
                        );
                        final titleRowHeight = math.max(
                          56.0,
                          MediaQuery.textScalerOf(context).scale(13) * 2.86 +
                              16,
                        );
                        _positionCurrent(
                          titleMode ? 1 : columns,
                          group.start,
                          (titleMode ? titleRowHeight : rowHeight) + 8,
                        );
                        return titleMode
                            ? ListView.separated(
                                controller: _grid,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                itemCount: group.end - group.start,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 8),
                                itemBuilder: (context, i) => SizedBox(
                                  height: titleRowHeight,
                                  child: _episode(
                                    c,
                                    group.start + i,
                                    current,
                                    playing,
                                    titleMode: true,
                                  ),
                                ),
                              )
                            : GridView.builder(
                                controller: _grid,
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  0,
                                  16,
                                  16,
                                ),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: columns,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                      mainAxisExtent: rowHeight,
                                    ),
                                itemCount: group.end - group.start,
                                itemBuilder: (context, i) => _episode(
                                  c,
                                  group.start + i,
                                  current,
                                  playing,
                                ),
                              );
                      },
                    ),
            ),
          ],
        );
      }),
    ),
  );

  TextStyle get _introStyle =>
      TextStyle(color: AppColors.textSecondary, fontSize: 12, height: 1.55);
  Widget _coverPlaceholder() => ColoredBox(
    color: AppColors.cardBackground,
    child: Icon(Icons.movie_outlined, size: 20, color: AppColors.textTertiary),
  );
  Widget _episode(
    ShortplayPlayerRouteController c,
    int index,
    int current,
    bool playing, {
    bool titleMode = false,
  }) {
    final selected = index == current;
    final available = c.canPlayEpisode(index);
    final cached =
        c.cache?.isCached(
          c.episodes[index].seriesId,
          c.episodes[index].videoId,
        ) ??
        false;
    return Semantics(
      selected: selected,
      button: true,
      label:
          '第${index + 1}集${selected
              ? playing
                    ? '，正在播放'
                    : '，当前集'
              : ''}',
      child: Material(
        color: selected
            ? AppColors.primary.withValues(alpha: .12)
            : AppColors.textPrimary.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('shortplay-episode-$index'),
          onTap: available ? () => widget.onSelect(index) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 8),
            child: Row(
              mainAxisAlignment: titleMode
                  ? MainAxisAlignment.start
                  : MainAxisAlignment.center,
              children: [
                if (selected)
                  Padding(
                    padding: const EdgeInsets.only(right: 3),
                    child: Icon(
                      playing
                          ? Icons.equalizer_rounded
                          : Icons.play_arrow_rounded,
                      size: 12,
                      color: AppColors.primary,
                    ),
                  ),
                if (cached && !selected)
                  Icon(
                    Icons.download_done_rounded,
                    size: 11,
                    color: AppColors.primary,
                  ),
                if (titleMode)
                  Expanded(
                    child: Text(
                      '${index + 1}  ${c.episodes[index].title}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? AppColors.primary
                            : available
                            ? AppColors.textPrimary
                            : AppColors.textTertiary,
                        fontSize: 13,
                      ),
                    ),
                  )
                else
                  Flexible(
                    child: Text(
                      '${index + 1}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: selected
                            ? AppColors.primary
                            : available
                            ? AppColors.textPrimary
                            : AppColors.textTertiary,
                        fontSize: 14,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
