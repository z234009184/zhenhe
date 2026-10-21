import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../common/cached_network_image_widget.dart';
import '../../../common/liquid_glass_widget.dart';
import '../../../data/movie_detail_entity.dart';
import '../../../data/watch_analytics_entity.dart';
import '../../../design/colors/app_colors.dart';
import '../../../design/typography/app_text_styles.dart';
import '../controllers/analytics_controller.dart';

class AnalyticsView extends StatelessWidget {
  const AnalyticsView({super.key, this.controllerOverride});

  final AnalyticsController? controllerOverride;

  AnalyticsController get controller =>
      controllerOverride ?? Get.find<AnalyticsController>();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('观影分析'),
        centerTitle: true,
        backgroundColor: AppColors.background,
        elevation: 0,
        leadingWidth: 56,
        leading: const Center(child: LiquidGlassBackButton()),
        actions: [
          IconButton(
            tooltip: '查看统计口径',
            onPressed: () => _showScopeInfo(context),
            icon: const Icon(CupertinoIcons.info_circle),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Obx(() {
          if (controller.accessDenied.value) {
            return const SizedBox.shrink();
          }
          final analytics = controller.analytics.value;
          if (controller.isInitialLoading.value && analytics == null) {
            return Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }
          if (analytics == null) return const SizedBox.shrink();
          return _buildDashboard(context, analytics);
        }),
      ),
    );
  }

  Widget _buildDashboard(BuildContext context, WatchAnalytics analytics) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Column(
      children: [
        Obx(
          () => AnimatedContainer(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 180),
            height: controller.isRefreshing.value ? 2 : 0,
            child: controller.isRefreshing.value
                ? LinearProgressIndicator(
                    color: AppColors.primary,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  )
                : const SizedBox.shrink(),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding = constraints.maxWidth >= 900
                  ? 28.0
                  : 16.0;
              return SingleChildScrollView(
                key: const Key('analytics-dashboard-scroll'),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  14,
                  horizontalPadding,
                  28,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1100),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildPeriodSelector(),
                        const SizedBox(height: 14),
                        _buildSummaryCard(context, analytics),
                        const SizedBox(height: 16),
                        if (!controller.hasAnyHistory)
                          _buildCompletelyEmpty(context)
                        else if (analytics.isEmpty)
                          _buildPeriodEmpty()
                        else
                          _buildPopulatedDashboard(context, analytics),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSelector() {
    return Obx(
      () => Semantics(
        label: '统计周期',
        child: Wrap(
          key: const Key('analytics-period-selector'),
          spacing: 8,
          runSpacing: 8,
          children: AnalyticsPeriod.values.map((period) {
            return ChoiceChip(
              key: Key('analytics-period-${period.name}'),
              label: Text(period.label),
              selected: controller.selectedPeriod.value == period,
              onSelected: (_) {
                HapticFeedback.selectionClick();
                controller.changePeriod(period);
              },
              selectedColor: AppColors.primary.withValues(alpha: 0.16),
              backgroundColor: AppColors.cardBackground,
              side: BorderSide(
                color: controller.selectedPeriod.value == period
                    ? AppColors.primary.withValues(alpha: 0.45)
                    : AppColors.divider.withValues(alpha: 0.45),
              ),
              labelStyle: AppTextStyles.labelLarge.copyWith(
                color: controller.selectedPeriod.value == period
                    ? AppColors.primary
                    : AppColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSummaryCard(BuildContext context, WatchAnalytics analytics) {
    return Container(
      key: const Key('analytics-summary-card'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.16),
            AppColors.primary.withValues(alpha: 0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              CupertinoIcons.chart_bar_alt_fill,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('你的最近观看概览', style: AppTextStyles.headlineSmall),
                const SizedBox(height: 5),
                Text(
                  analytics.summary,
                  style: AppTextStyles.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                    height: 1.45,
                  ),
                ),
                if (analytics.unknownTimeCount > 0) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${analytics.unknownTimeCount} 部旧记录缺少时间，未计入活动趋势',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.warning,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: '统计口径',
            onPressed: () => _showScopeInfo(context),
            icon: Icon(
              CupertinoIcons.question_circle,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletelyEmpty(BuildContext context) {
    return _emptyCard(
      key: const Key('analytics-empty-all'),
      icon: CupertinoIcons.film,
      title: '还没有观看记录',
      message: '开始观看内容后，这里会基于最近一次观看记录生成可信分析。',
      actionLabel: '返回发现内容',
      onPressed: controller.closePage,
    );
  }

  Widget _buildPeriodEmpty() {
    return _emptyCard(
      key: const Key('analytics-empty-period'),
      icon: CupertinoIcons.calendar_badge_minus,
      title: '该周期暂无记录',
      message: '当前周期没有作品的最近观看记录，可以查看全部时间。',
      actionLabel: '查看全部',
      onPressed: controller.showAllPeriod,
    );
  }

  Widget _emptyCard({
    required Key key,
    required IconData icon,
    required String title,
    required String message,
    required String actionLabel,
    required VoidCallback onPressed,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 44),
      decoration: _cardDecoration(),
      child: Column(
        children: [
          Icon(icon, size: 58, color: AppColors.primary),
          const SizedBox(height: 16),
          Text(title, style: AppTextStyles.headlineSmall),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 20),
          FilledButton(onPressed: onPressed, child: Text(actionLabel)),
        ],
      ),
    );
  }

  Widget _buildPopulatedDashboard(
    BuildContext context,
    WatchAnalytics analytics,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildMetricsGrid(analytics),
        const SizedBox(height: 16),
        _buildActivityCard(context, analytics),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final content = _buildContentTypeCard(context, analytics);
            final actors = _buildActorCard(context, analytics);
            if (constraints.maxWidth >= 900) {
              return Row(
                key: const Key('analytics-preference-wide'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: content),
                  const SizedBox(width: 16),
                  Expanded(child: actors),
                ],
              );
            }
            return Column(
              key: const Key('analytics-preference-narrow'),
              children: [content, const SizedBox(height: 16), actors],
            );
          },
        ),
      ],
    );
  }

  Widget _buildMetricsGrid(WatchAnalytics analytics) {
    final metrics = [
      ('近期记录', analytics.totalRecords, '部', CupertinoIcons.film_fill),
      ('可继续', analytics.continuableCount, '部', CupertinoIcons.play_circle_fill),
      (
        '播至片尾',
        analytics.completedCount,
        '部',
        CupertinoIcons.checkmark_circle_fill,
      ),
      (
        '内容类型',
        analytics.recognizedContentTypeCount,
        '类',
        CupertinoIcons.square_grid_2x2_fill,
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 760 ? 4 : 2;
        final width = (constraints.maxWidth - (columns - 1) * 12) / columns;
        return Wrap(
          key: Key('analytics-metric-grid-$columns'),
          spacing: 12,
          runSpacing: 12,
          children: metrics.map((metric) {
            return SizedBox(
              width: width,
              child: _MetricCard(
                label: metric.$1,
                value: metric.$2,
                unit: metric.$3,
                icon: metric.$4,
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildActivityCard(BuildContext context, WatchAnalytics analytics) {
    final buckets = analytics.activityBuckets;
    return _SectionCard(
      key: const Key('analytics-activity-card'),
      title: '最近活动趋势',
      subtitle: '按每部作品最近一次观看时间统计，点击柱形查看作品',
      icon: CupertinoIcons.chart_bar_fill,
      child: buckets.isEmpty
          ? _inlineEmpty('暂无有效时间记录')
          : Semantics(
              label: '最近活动趋势图，共 ${buckets.length} 个时间段，单位为部',
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final chartWidth = math.max(
                    constraints.maxWidth,
                    buckets.length * 34.0,
                  );
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: chartWidth,
                      height: 230,
                      child: _buildBarChart(context, analytics),
                    ),
                  );
                },
              ),
            ),
    );
  }

  Widget _buildBarChart(BuildContext context, WatchAnalytics analytics) {
    final buckets = analytics.activityBuckets;
    final maxCount = buckets.fold<int>(
      1,
      (current, bucket) => math.max(current, bucket.count),
    );
    final labelInterval = math.max(1, (buckets.length / 6).ceil());
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: (maxCount + 1).toDouble(),
        alignment: BarChartAlignment.spaceAround,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppColors.divider.withValues(alpha: 0.4),
            strokeWidth: 1,
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: 1,
              getTitlesWidget: (value, meta) => Text(
                value.toInt().toString(),
                style: AppTextStyles.labelSmall,
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 30,
              interval: 1,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 ||
                    index >= buckets.length ||
                    index % labelInterval != 0) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 7),
                  child: Text(
                    buckets[index].label,
                    style: AppTextStyles.labelSmall,
                  ),
                );
              },
            ),
          ),
        ),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) => AppColors.textPrimary,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final bucket = buckets[group.x];
              return BarTooltipItem(
                '${bucket.label}\n${bucket.count} 部',
                AppTextStyles.bodySmall.copyWith(color: AppColors.background),
              );
            },
          ),
          touchCallback: (event, response) {
            if (event is! FlTapUpEvent || response?.spot == null) return;
            final bucket = buckets[response!.spot!.touchedBarGroupIndex];
            if (bucket.records.isEmpty) return;
            HapticFeedback.selectionClick();
            _showRecords(context, bucket.label, bucket.records);
          },
        ),
        barGroups: buckets.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value.count.toDouble(),
                width: buckets.length > 18 ? 10 : 16,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(5),
                ),
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    AppColors.primary.withValues(alpha: 0.55),
                    AppColors.primary,
                  ],
                ),
              ),
            ],
          );
        }).toList(),
      ),
    );
  }

  Widget _buildContentTypeCard(BuildContext context, WatchAnalytics analytics) {
    return _SectionCard(
      key: const Key('analytics-content-type-card'),
      title: '内容类型',
      subtitle: '按最近记录作品分布，点击查看对应作品',
      icon: CupertinoIcons.square_grid_2x2_fill,
      child: analytics.contentTypeStats.isEmpty
          ? _inlineEmpty('暂无可识别类型')
          : Column(
              children: analytics.contentTypeStats.map((stat) {
                return Semantics(
                  button: true,
                  label:
                      '${stat.type.label}，${stat.count} 部，占 ${(stat.percentage * 100).round()}%',
                  child: InkWell(
                    key: Key('analytics-type-${stat.type.name}'),
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      _showRecords(context, stat.type.label, stat.records);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  stat.type.label,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              Text(
                                '${stat.count} 部',
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 7),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: stat.percentage,
                              minHeight: 7,
                              backgroundColor: AppColors.primary.withValues(
                                alpha: 0.1,
                              ),
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _buildActorCard(BuildContext context, WatchAnalytics analytics) {
    final actors = analytics.actorStats.take(5).toList();
    return _SectionCard(
      key: const Key('analytics-actor-card'),
      title: '常看演员',
      subtitle: '按出现作品数排序，单部作品不重复计数',
      icon: CupertinoIcons.person_2_fill,
      child: actors.isEmpty
          ? _inlineEmpty('历史快照中暂无演员信息')
          : Column(
              children: actors.asMap().entries.map((entry) {
                final stat = entry.value;
                return Semantics(
                  button: true,
                  label: '第 ${entry.key + 1} 名，${stat.actor}，${stat.count} 部',
                  child: Material(
                    color: Colors.transparent,
                    child: ListTile(
                      key: Key('analytics-actor-${entry.key}'),
                      contentPadding: EdgeInsets.zero,
                      minLeadingWidth: 36,
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primary.withValues(
                          alpha: 0.12,
                        ),
                        foregroundColor: AppColors.primary,
                        child: Text('${entry.key + 1}'),
                      ),
                      title: Text(
                        stat.actor,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      trailing: Text(
                        '${stat.count} 部',
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _showRecords(context, stat.actor, stat.records);
                      },
                    ),
                  ),
                );
              }).toList(),
            ),
    );
  }

  Widget _inlineEmpty(String message) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Center(
        child: Text(
          message,
          style: AppTextStyles.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Future<void> _showScopeInfo(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('统计口径', style: AppTextStyles.headlineSmall),
            const SizedBox(height: 12),
            Text(
              '当前分析基于每部作品保存的最近一次观看时间和最新续播进度。'
              '它不是完整播放会话记录，因此不会推算累计观看时长、真实观看次数或健康评分。'
              '“播至片尾”表示最近播放的当前视频已达到完成阈值，不代表整部剧集全部看完。',
              style: AppTextStyles.bodyMedium.copyWith(
                color: AppColors.textSecondary,
                height: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showRecords(
    BuildContext context,
    String title,
    List<MovieDetailEntity> records,
  ) async {
    if (records.isEmpty) return;
    final panel = _RecordsPanel(
      title: title,
      records: records,
      controller: controller,
    );
    if (MediaQuery.sizeOf(context).width >= 700) {
      await showDialog<void>(
        context: context,
        builder: (context) => Dialog(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 580,
              maxHeight: MediaQuery.sizeOf(context).height * 0.82,
            ),
            child: panel,
          ),
        ),
      );
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) =>
          FractionallySizedBox(heightFactor: 0.78, child: panel),
    );
  }

  BoxDecoration _cardDecoration() => BoxDecoration(
    color: AppColors.cardBackground,
    borderRadius: BorderRadius.circular(18),
    border: Border.all(color: AppColors.divider.withValues(alpha: 0.35)),
  );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
  });

  final String label;
  final int value;
  final String unit;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label，$value $unit',
      child: Container(
        height: 112,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.divider.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 21, color: AppColors.primary),
            const Spacer(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  '$value',
                  style: AppTextStyles.headlineLarge.copyWith(
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(unit, style: AppTextStyles.bodySmall),
                ),
                const Spacer(),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 22),
              const SizedBox(width: 9),
              Expanded(child: Text(title, style: AppTextStyles.headlineSmall)),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            subtitle,
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _RecordsPanel extends StatelessWidget {
  const _RecordsPanel({
    required this.title,
    required this.records,
    required this.controller,
  });

  final String title;
  final List<MovieDetailEntity> records;
  final AnalyticsController controller;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '$title · ${records.length} 部',
                    style: AppTextStyles.headlineSmall,
                  ),
                ),
                IconButton(
                  tooltip: '关闭作品清单',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(CupertinoIcons.xmark_circle_fill),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: AppColors.divider),
          Expanded(
            child: ListView.separated(
              key: const Key('analytics-record-list'),
              padding: const EdgeInsets.all(14),
              itemCount: records.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final entity = records[index];
                final imageUrl = entity.vodPic ?? '';
                return Semantics(
                  button: true,
                  label:
                      '${entity.vodName ?? '未知作品'}，${controller.progressLabel(entity)}',
                  child: InkWell(
                    key: Key('analytics-record-$index'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () async {
                      Navigator.of(context).pop();
                      await controller.openRecord(entity);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Row(
                        children: [
                          if (imageUrl.isEmpty)
                            Container(
                              width: 54,
                              height: 76,
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(
                                CupertinoIcons.film,
                                color: AppColors.textTertiary,
                              ),
                            )
                          else
                            CachedNetworkImageWidget(
                              imageUrl,
                              width: 54,
                              height: 76,
                              borderRadius: 8,
                              customErrorWidget: Container(
                                width: 54,
                                height: 76,
                                color: AppColors.background,
                                child: Icon(
                                  CupertinoIcons.film,
                                  color: AppColors.textTertiary,
                                ),
                              ),
                            ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entity.vodName ?? '未知作品',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyLarge.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${controller.episodeLabel(entity)} · ${controller.lastWatchLabel(entity)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(height: 7),
                                LinearProgressIndicator(
                                  value:
                                      controller.progressPercent(entity) / 100,
                                  minHeight: 4,
                                  backgroundColor: AppColors.primary.withValues(
                                    alpha: 0.1,
                                  ),
                                  color: AppColors.primary,
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  controller.progressLabel(entity),
                                  style: AppTextStyles.labelSmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(CupertinoIcons.play_circle_fill),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
