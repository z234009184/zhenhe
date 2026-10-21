import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../common/ios26_dialog.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_navigation_scaffold.dart';
import '../../../routes/app_pages.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';
import '../controllers/shortplay_cache_controller.dart';
import 'shortplay_loading_indicator.dart';

class ShortplayCacheView extends StatefulWidget {
  const ShortplayCacheView({super.key});
  @override
  State<ShortplayCacheView> createState() => _ShortplayCacheViewState();
}

class _ShortplayCacheViewState extends State<ShortplayCacheView> {
  final c = Get.find<ShortplayCacheController>();
  bool _opening = false, _confirming = false;
  String _size(int n) => n < 1024 * 1024
      ? '${(n / 1024).toStringAsFixed(0)} KB'
      : n < 1024 * 1024 * 1024
      ? '${(n / 1024 / 1024).toStringAsFixed(1)} MB'
      : '${(n / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
  Future<void> _open(ShortplayCacheJob job) async {
    if (_opening ||
        c.managing.value ||
        job.state != ShortplayCacheState.complete) {
      return;
    }
    _opening = true;
    try {
      await c.service.localSource(
        job.series.id,
        job.episode.videoId,
        definition: job.definition,
      );
      if (!mounted) return;
      await Get.toNamed(
        Routes.SHORTPLAY_PLAYER,
        arguments: ShortplayPlayerRequest(
          series: job.series,
          episodeId: job.episode.videoId,
          offlineOnly: true,
          cachedDefinition: job.definition,
        ),
      );
    } catch (e) {
      if (mounted) {
        c.error.value = e is ShortplayCacheException ? e.message : '缓存播放失败，请重试';
      }
    } finally {
      _opening = false;
    }
  }

  Future<void> _delete(List<String> ids, String title) async {
    if (_confirming || ids.isEmpty || c.operating.isNotEmpty) return;
    _confirming = true;
    try {
      final yes = await showIOS26ConfirmDialog(
        context: context,
        title: title,
        content: '将删除所选${ids.length}集的本机文件及任务。正在播放的对应缓存会先停止。',
        confirmText: '删除',
        isDestructive: true,
      );
      if (mounted && yes) await c.deleteIds(ids);
    } finally {
      _confirming = false;
    }
  }

  Future<void> _repair(ShortplayCacheJob job) async {
    if (_confirming || c.operating.isNotEmpty) return;
    _confirming = true;
    try {
      final yes = await showIOS26ConfirmDialog(
        context: context,
        title: '重新缓存${job.episode.displayTitle}？',
        content: '将清除本集损坏的文件，按原清晰度重新下载。',
        confirmText: '重新缓存',
      );
      if (mounted && yes) {
        await c.perform(job.id, () => c.service.restartInvalid(job.id));
      }
    } finally {
      _confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) => Obx(
    () => AppGlassNavigationScaffold(
      title: '短剧缓存',
      backgroundColor: AppColors.background,
      trailingAction: AdaptiveAppBarAction(
        icon: c.managing.value ? Icons.done_rounded : Icons.checklist_rounded,
        title: c.managing.value ? '完成' : '管理',
        onPressed: c.toggleManagement,
      ),
      body: SafeArea(
        child: Obx(() {
          final visible = c.visibleJobs;
          final groups = <String, List<ShortplayCacheJob>>{};
          for (final job in visible) {
            (groups[job.series.id] ??= []).add(job);
          }
          final entries = <Object>[];
          for (final group in groups.values) {
            group.sort((a, b) => a.episode.index.compareTo(b.episode.index));
            entries.add(group);
            entries.addAll(group);
          }
          final total = c.service.jobs.length,
              finished = c.service.jobs
                  .where((j) => j.state == ShortplayCacheState.complete)
                  .length;
          final pending = c.service.jobs.any(
            (j) =>
                j.state != ShortplayCacheState.complete &&
                j.state != ShortplayCacheState.invalid,
          );
          final busy = c.operating.isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '已占用 ${_size(c.service.usedBytes.value)} · 可用 ${c.service.availableBytes.value == null ? '暂不可用' : _size(c.service.availableBytes.value!)}',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '已完成 $finished / $total 集 · ${c.service.waitingForPlayback
                          ? '优先播放，缓存等待'
                          : c.service.queueRunning.value
                          ? '前台顺序缓存，后台暂停'
                          : '队列已暂停或已完成'}',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    for (final filter in ShortplayCacheFilter.values)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(filter.label),
                          selected: filter == c.filter.value,
                          showCheckmark: false,
                          side: BorderSide.none,
                          selectedColor: AppColors.primary.withValues(
                            alpha: .13,
                          ),
                          backgroundColor: AppColors.textPrimary.withValues(
                            alpha: .045,
                          ),
                          labelStyle: TextStyle(
                            color: filter == c.filter.value
                                ? AppColors.primary
                                : AppColors.textSecondary,
                          ),
                          onSelected: (_) => c.selectFilter(filter),
                        ),
                      ),
                  ],
                ),
              ),
              if (c.managing.value)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: busy ? null : c.selectVisible,
                          child: const Text('全选'),
                        ),
                        TextButton(
                          onPressed: busy || c.selected.isEmpty
                              ? null
                              : c.pauseSelected,
                          child: const Text('暂停所选'),
                        ),
                        TextButton(
                          onPressed: busy || c.selected.isEmpty
                              ? null
                              : c.continueSelected,
                          child: const Text('继续/重试'),
                        ),
                        TextButton(
                          onPressed: busy || c.selected.isEmpty
                              ? null
                              : () => _delete(c.selected.toList(), '删除所选缓存？'),
                          child: Text('删除(${c.selected.length})'),
                        ),
                      ],
                    ),
                  ),
                )
              else if (pending)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: busy
                            ? null
                            : () => c.perform(
                                '_queue',
                                () => c.service.queueRunning.value
                                    ? c.service.pauseAll()
                                    : c.service.resumeMany(
                                        c.service.jobs
                                            .map((j) => j.id)
                                            .toList(),
                                      ),
                              ),
                        child: Text(
                          c.service.queueRunning.value ? '全部暂停' : '继续全部',
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: '校验文件与刷新容量',
                        onPressed: busy
                            ? null
                            : () => c.perform(
                                '_refresh',
                                c.service.validateFiles,
                              ),
                        icon: Icon(
                          Icons.refresh_rounded,
                          size: 20,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              if (c.error.value.isNotEmpty ||
                  c.service.notice.value.isNotEmpty ||
                  c.service.storageError.value.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
                  child: Text(
                    c.error.value.isNotEmpty
                        ? c.error.value
                        : c.service.storageError.value.isNotEmpty
                        ? c.service.storageError.value
                        : c.service.notice.value,
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (busy)
                const Padding(
                  padding: EdgeInsets.all(4),
                  child: ShortplayLoadingIndicator(label: '正在处理'),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: () =>
                      c.perform('_refresh', c.service.validateFiles),
                  child: entries.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 100),
                            Center(
                              child: Text(
                                total == 0 ? '还没有缓存，在播放设置中选择集数' : '此分类下暂无缓存',
                                style: TextStyle(color: AppColors.textTertiary),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          itemCount: entries.length,
                          itemBuilder: (context, i) =>
                              entries[i] is ShortplayCacheJob
                              ? _job(entries[i] as ShortplayCacheJob)
                              : _group(entries[i] as List<ShortplayCacheJob>),
                        ),
                ),
              ),
            ],
          );
        }),
      ),
    ),
  );
  Widget _group(List<ShortplayCacheJob> group) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 4),
    child: Row(
      children: [
        if (c.managing.value)
          Checkbox(
            value: group.every((j) => c.selected.contains(j.id)),
            onChanged: (_) {
              final ids = group.map((j) => j.id).toSet();
              if (c.selected.containsAll(ids)) {
                c.selected.removeAll(ids);
              } else {
                c.selected.addAll(ids);
              }
            },
          ),
        Expanded(
          child: Text(
            group.first.series.title,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: '管理整剧',
          onSelected: (value) {
            final ids = c.service.jobs
                .where((j) => j.series.id == group.first.series.id)
                .map((j) => j.id)
                .toList();
            switch (value) {
              case 'delete':
                _delete(ids, '删除整剧缓存？');
              case 'pause':
                c.perform('_group', () => c.service.pauseMany(ids));
              case 'resume':
                c.perform('_group', () => c.service.resumeMany(ids));
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'pause', child: Text('暂停整剧')),
            PopupMenuItem(value: 'resume', child: Text('继续/重试整剧')),
            PopupMenuItem(value: 'delete', child: Text('删除整剧缓存')),
          ],
          icon: Icon(
            Icons.more_horiz_rounded,
            size: 21,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
  Widget _job(ShortplayCacheJob job) {
    final active = [
      ShortplayCacheState.downloading,
      ShortplayCacheState.verifying,
      ShortplayCacheState.pausing,
      ShortplayCacheState.queued,
    ].contains(job.state);
    final disabled =
        c.operating.isNotEmpty ||
        job.state == ShortplayCacheState.pausing ||
        job.state == ShortplayCacheState.verifying;
    final complete = job.state == ShortplayCacheState.complete;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Material(
        color: AppColors.textPrimary.withValues(alpha: .035),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: c.managing.value
              ? () => c.toggleSelection(job.id)
              : complete
              ? () => _open(job)
              : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
            child: Row(
              children: [
                if (c.managing.value)
                  Checkbox(
                    value: c.selected.contains(job.id),
                    onChanged: disabled
                        ? null
                        : (_) => c.toggleSelection(job.id),
                  ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${job.episode.displayTitle} · ${job.definition.toUpperCase()}',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        '${job.state.label} · ${_size(job.bytes)}${job.total > 0 ? ' / ${_size(job.total)}' : ''}',
                        style: TextStyle(
                          color: complete
                              ? AppColors.primary
                              : AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      if (job.message.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            job.message,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      if (active || job.state == ShortplayCacheState.paused)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: LinearProgressIndicator(
                            value: job.total > 0
                                ? job.progress
                                : job.state == ShortplayCacheState.downloading
                                ? null
                                : 0,
                            minHeight: 3,
                            borderRadius: BorderRadius.circular(4),
                            color: AppColors.primary,
                            backgroundColor: AppColors.textPrimary.withValues(
                              alpha: .08,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!c.managing.value)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (complete)
                        IconButton(
                          tooltip: '离线播放',
                          onPressed: disabled ? null : () => _open(job),
                          icon: Icon(
                            Icons.play_arrow_rounded,
                            color: AppColors.primary,
                            size: 23,
                          ),
                        )
                      else
                        TextButton(
                          onPressed: disabled
                              ? null
                              : () => job.state == ShortplayCacheState.invalid
                                    ? _repair(job)
                                    : c.perform(
                                        job.id,
                                        () => active
                                            ? c.service.pause(job.id)
                                            : c.service.resume(job.id),
                                      ),
                          child: Text(
                            job.state == ShortplayCacheState.invalid
                                ? '重新缓存'
                                : active
                                ? '暂停'
                                : job.state == ShortplayCacheState.failed
                                ? '重试'
                                : '继续',
                          ),
                        ),
                      IconButton(
                        tooltip: complete ? '删除本集缓存' : '取消本集缓存',
                        onPressed: disabled
                            ? null
                            : () => _delete([job.id], '删除本集缓存？'),
                        icon: Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.textTertiary,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
