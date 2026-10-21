import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../common/ios26_dialog.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/glass/app_glass_navigation_scaffold.dart';
import '../../../routes/app_pages.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../controllers/shortplay_history_controller.dart';
import 'shortplay_loading_indicator.dart';
import 'shortplay_series_tile.dart';

class ShortplayHistoryView extends StatefulWidget {
  const ShortplayHistoryView({super.key});
  @override
  State<ShortplayHistoryView> createState() => _ShortplayHistoryViewState();
}

class _ShortplayHistoryViewState extends State<ShortplayHistoryView> {
  final c = Get.find<ShortplayHistoryController>();
  bool _opening = false;
  Future<void> _clear() async {
    if (c.locked || c.records.isEmpty) return;
    final identity = c.library.identityVersion;
    final confirmed = await showIOS26ConfirmDialog(
      context: context,
      title: '清空短剧播放记录？',
      content: '仅删除当前账号在本机的新短剧记录。',
      confirmText: '清空',
      isDestructive: true,
    );
    if (mounted && confirmed && identity == c.library.identityVersion) {
      await c.clear();
    }
  }

  String _time(int ms) =>
      '${ms ~/ 60000}:${((ms ~/ 1000) % 60).toString().padLeft(2, '0')}';
  @override
  Widget build(BuildContext context) => AppGlassNavigationScaffold(
    title: '短剧播放记录',
    backgroundColor: AppColors.background,
    trailingAction: AdaptiveAppBarAction(
      icon: Icons.delete_outline_rounded,
      title: '清空记录',
      onPressed: _clear,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: SafeArea(
          child: GetBuilder<ShortplayHistoryController>(
            builder: (_) => c.locked
                ? Center(
                    child: c.error.isEmpty
                        ? const ShortplayLoadingIndicator(label: '正在验证访问')
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                c.error,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              TextButton(
                                onPressed: c.authorize,
                                child: const Text('重试验证'),
                              ),
                            ],
                          ),
                  )
                : Column(
                    children: [
                      if (!c.library.historyEnabled)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            '观看记录已关闭，新的播放不会记录，也不会自动续播',
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      if (c.error.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            children: [
                              Text(
                                c.error,
                                style: TextStyle(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              TextButton(
                                onPressed: c.reload,
                                child: const Text('重试读取'),
                              ),
                            ],
                          ),
                        ),
                      Expanded(
                        child: c.records.isEmpty
                            ? Center(
                                child: Text(
                                  '还没有短剧播放记录',
                                  style: TextStyle(
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              )
                            : ListView.separated(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  24,
                                ),
                                itemCount: c.records.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(height: 10),
                                itemBuilder: (context, index) {
                                  final record = c.records[index];
                                  final identity = c.library.identityVersion;
                                  final date =
                                      DateTime.fromMillisecondsSinceEpoch(
                                        record.updatedAtMs,
                                      );
                                  final progress = record.durationMs > 0
                                      ? (record.positionMs / record.durationMs)
                                            .clamp(0.0, 1.0)
                                      : null;
                                  return ShortplaySeriesTile(
                                    series: record.series,
                                    onTap: () async {
                                      if (_opening ||
                                          identity !=
                                              c.library.identityVersion) {
                                        return;
                                      }
                                      _opening = true;
                                      try {
                                        await Get.toNamed(
                                          Routes.SHORTPLAY_PLAYER,
                                          arguments: ShortplayPlayerRequest(
                                            series: record.series,
                                            resumeRecord: record,
                                          ),
                                        );
                                      } finally {
                                        _opening = false;
                                      }
                                    },
                                    trailing: IconButton(
                                      tooltip: '删除这条记录',
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 18,
                                        color: AppColors.textTertiary,
                                      ),
                                      onPressed: () {
                                        if (identity ==
                                            c.library.identityVersion) {
                                          c.delete(record.series.id);
                                        }
                                      },
                                    ),
                                    footer: Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            '第${record.episodeIndex + 1}集 / 全${record.episodeCount}集 · ${_time(record.positionMs)}${record.durationMs > 0 ? ' / ${_time(record.durationMs)}' : ''}',
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: AppColors.primary,
                                              fontSize: 12,
                                            ),
                                          ),
                                          if (progress != null) ...[
                                            const SizedBox(height: 8),
                                            ClipRRect(
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                              child: LinearProgressIndicator(
                                                value: progress,
                                                minHeight: 2,
                                                backgroundColor: AppColors
                                                    .primary
                                                    .withValues(alpha: .1),
                                                color: AppColors.primary,
                                              ),
                                            ),
                                          ],
                                          const SizedBox(height: 8),
                                          Text(
                                            '${date.month}月${date.day}日 ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                                            style: TextStyle(
                                              color: AppColors.textTertiary,
                                              fontSize: 11,
                                            ),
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
        ),
      ),
    ),
  );
}
