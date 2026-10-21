import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../design/colors/app_colors.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';
import '../models/shortplay_episode_groups.dart';

class ShortplayDownloadPanel extends StatefulWidget {
  const ShortplayDownloadPanel({
    super.key,
    required this.series,
    required this.episodes,
    required this.currentIndex,
    required this.definitions,
    required this.definition,
    required this.cache,
    required this.onClose,
    this.onQueued,
    this.landscape = false,
  });
  final ShortplaySeries series;
  final List<ShortplayEpisode> episodes;
  final int currentIndex;
  final List<String> definitions;
  final String definition;
  final ShortplayCacheService cache;
  final VoidCallback onClose;
  final ValueChanged<int>? onQueued;
  final bool landscape;
  @override
  State<ShortplayDownloadPanel> createState() => _ShortplayDownloadPanelState();
}

class _ShortplayDownloadPanelState extends State<ShortplayDownloadPanel> {
  late String _definition = widget.definition;
  late int _group = shortplayGroupForEpisode(
    widget.currentIndex,
    widget.episodes.length,
  );
  final _selected = <int>{};
  bool _submitting = false;
  String _message = '';
  @override
  void initState() {
    super.initState();
    if (_selectable(widget.currentIndex)) _selected.add(widget.currentIndex);
  }

  bool _selectable(int i) {
    if (i < 0 || i >= widget.episodes.length) return false;
    final e = widget.episodes[i];
    return !widget.cache.jobs.any(
      (j) =>
          j.series.id == e.seriesId &&
          j.episode.videoId == e.videoId &&
          j.definition == _definition &&
          [
            ShortplayCacheState.complete,
            ShortplayCacheState.queued,
            ShortplayCacheState.downloading,
            ShortplayCacheState.pausing,
            ShortplayCacheState.verifying,
            ShortplayCacheState.invalid,
          ].contains(j.state),
    );
  }

  Future<void> _submit() async {
    if (_submitting || _selected.isEmpty) return;
    setState(() => _submitting = true);
    try {
      final count = await widget.cache.enqueue(widget.series, widget.episodes, [
        for (final i in _selected) widget.episodes[i],
      ], _definition);
      if (!mounted) return;
      setState(() {
        _selected.clear();
        _message = widget.cache.notice.value;
      });
      if (count > 0) widget.onQueued?.call(count);
    } catch (e) {
      if (mounted) {
        setState(
          () => _message = e is ShortplayCacheException
              ? e.message
              : '加入缓存失败，请重试',
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Material(
    color: Color.alphaBlend(
      AppColors.textPrimary.withValues(alpha: .05),
      AppColors.background,
    ),
    borderRadius: widget.landscape
        ? const BorderRadius.horizontal(left: Radius.circular(26))
        : const BorderRadius.vertical(top: Radius.circular(28)),
    clipBehavior: Clip.antiAlias,
    child: SafeArea(
      top: widget.landscape,
      child: Obx(() {
        final completed = widget.cache.jobs
            .where(
              (j) =>
                  j.series.id == widget.series.id &&
                  j.definition == _definition &&
                  j.state == ShortplayCacheState.complete,
            )
            .length;
        final groups = shortplayEpisodeGroups(widget.episodes.length);
        final group = groups.isEmpty
            ? null
            : groups[_group.clamp(0, groups.length - 1)];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 8, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '缓存选集',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭缓存选集',
                    onPressed: widget.onClose,
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                      size: 21,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                '${widget.series.title} · 已缓存$completed集',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final value in widget.definitions)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(value.toUpperCase()),
                          selected: value == _definition,
                          showCheckmark: false,
                          side: BorderSide.none,
                          selectedColor: AppColors.primary.withValues(
                            alpha: .14,
                          ),
                          backgroundColor: AppColors.textPrimary.withValues(
                            alpha: .045,
                          ),
                          labelStyle: TextStyle(
                            color: value == _definition
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          onSelected: _submitting
                              ? null
                              : (_) => setState(() {
                                  _definition = value;
                                  _selected.removeWhere((i) => !_selectable(i));
                                }),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() {
                            _selected.clear();
                            if (_selectable(widget.currentIndex)) {
                              _selected.add(widget.currentIndex);
                            }
                          }),
                    child: const Text('本集'),
                  ),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(() {
                            _selected.clear();
                            _selected.addAll([
                              for (var i = 0; i < widget.episodes.length; i++)
                                if (_selectable(i)) i,
                            ]);
                          }),
                    child: const Text('整剧'),
                  ),
                  TextButton(
                    onPressed: _submitting
                        ? null
                        : () => setState(_selected.clear),
                    child: const Text('清空'),
                  ),
                  const Spacer(),
                  Text(
                    '已选 ${_selected.length} 集',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
              ),
            ),
            if (groups.length > 1)
              SizedBox(
                height: 36,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: groups.length,
                  itemBuilder: (context, i) => TextButton(
                    onPressed: () => setState(() => _group = i),
                    style: TextButton.styleFrom(
                      foregroundColor: i == _group
                          ? AppColors.primary
                          : AppColors.textSecondary,
                    ),
                    child: Text(groups[i].label),
                  ),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, bounds) {
                  final columns = math.max(3, (bounds.maxWidth / 64).floor());
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: 44,
                      crossAxisSpacing: 7,
                      mainAxisSpacing: 7,
                    ),
                    itemCount: group == null ? 0 : group.end - group.start,
                    itemBuilder: (context, offset) {
                      final index = group!.start + offset,
                          selected = _selected.contains(index),
                          available = _selectable(index);
                      final e = widget.episodes[index];
                      final cached = widget.cache.isCached(
                        e.seriesId,
                        e.videoId,
                        definition: _definition,
                      );
                      return Semantics(
                        selected: selected,
                        label: '第${index + 1}集${cached ? '，已缓存' : ''}',
                        button: true,
                        child: InkWell(
                          key: ValueKey('shortplay-cache-select-$index'),
                          onTap: !available || _submitting
                              ? null
                              : () => setState(() {
                                  if (!_selected.add(index)) {
                                    _selected.remove(index);
                                  }
                                }),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primary.withValues(alpha: .16)
                                  : AppColors.textPrimary.withValues(
                                      alpha: .04,
                                    ),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                if (selected)
                                  Icon(
                                    Icons.check_rounded,
                                    size: 12,
                                    color: AppColors.primary,
                                  ),
                                if (cached)
                                  Icon(
                                    Icons.download_done_rounded,
                                    size: 12,
                                    color: AppColors.textTertiary,
                                  ),
                                Text(
                                  '${index + 1}',
                                  style: TextStyle(
                                    color: !available
                                        ? AppColors.textTertiary
                                        : selected
                                        ? AppColors.primary
                                        : AppColors.textPrimary,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.normal,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            if (_message.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 4,
                ),
                child: Text(
                  _message,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 10),
              child: FilledButton(
                onPressed: _selected.isEmpty || _submitting ? null : _submit,
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  minimumSize: const Size(0, 42),
                ),
                child: Text(
                  _submitting ? '正在加入队列…' : '缓存 ${_selected.length} 集',
                ),
              ),
            ),
          ],
        );
      }),
    ),
  );
}
