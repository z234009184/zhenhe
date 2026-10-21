import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:get_storage/get_storage.dart';

import '../../../design/colors/app_colors.dart';
import '../../../design/colors/color_font.dart' as app_text_style;
import '../../../data/video_source_entity.dart';
import '../../../../app_session.dart';
import '../../../common/liquid_glass_widget.dart';
import '../controllers/setting_controller.dart';

class SourceFilterView extends StatefulWidget {
  const SourceFilterView({super.key});

  @override
  State<SourceFilterView> createState() => _SourceFilterViewState();
}

enum _SourceFilter { all, enabled, disabled, custom }

class _SourceFilterViewState extends State<SourceFilterView> {
  late List<VideoSourceEntity> allSources;
  late Map<String, bool> sourceEnabledMap;
  late GetStorage storage;
  final SettingController controller = Get.find<SettingController>();
  _SourceFilter selectedFilter = _SourceFilter.all;

  @override
  void initState() {
    super.initState();
    storage = GetStorage('SourceFilter');
    _loadSourceStates();
  }

  void _loadSourceStates() {
    allSources = app.sources.where((s) => s.flag >= 0).toList();
    sourceEnabledMap = {};

    // 从存储中加载每个源的启用状态，默认为true
    for (var source in allSources) {
      String key = 'source_${source.url}_${source.flag}';
      sourceEnabledMap[source.url] = storage.read(key) ?? true;
    }
  }

  void _saveSourceState(String sourceUrl, bool enabled) {
    String key =
        'source_${sourceUrl}_${allSources.firstWhere((s) => s.url == sourceUrl).flag}';
    storage.write(key, enabled);
  }

  void _toggleSource(String sourceUrl) {
    setState(() {
      sourceEnabledMap[sourceUrl] = !(sourceEnabledMap[sourceUrl] ?? true);
      _saveSourceState(sourceUrl, sourceEnabledMap[sourceUrl]!);
    });
  }

  void _selectAll() {
    setState(() {
      for (var source in allSources) {
        sourceEnabledMap[source.url] = true;
        _saveSourceState(source.url, true);
      }
    });
  }

  void _deselectAll() {
    setState(() {
      for (var source in allSources) {
        sourceEnabledMap[source.url] = false;
        _saveSourceState(source.url, false);
      }
    });
  }

  int get enabledCount =>
      sourceEnabledMap.values.where((enabled) => enabled).length;

  int get disabledCount => allSources.length - enabledCount;

  int get customCount => allSources.where(_isCustomSource).length;

  int get availableCount =>
      allSources.where((source) => source.available).length;

  List<VideoSourceEntity> get visibleSources {
    switch (selectedFilter) {
      case _SourceFilter.enabled:
        return allSources
            .where((source) => sourceEnabledMap[source.url] ?? true)
            .toList();
      case _SourceFilter.disabled:
        return allSources
            .where((source) => !(sourceEnabledMap[source.url] ?? true))
            .toList();
      case _SourceFilter.custom:
        return allSources.where(_isCustomSource).toList();
      case _SourceFilter.all:
        return allSources;
    }
  }

  bool _isCustomSource(VideoSourceEntity source) => source.flag >= 100;

  String _filterLabel(_SourceFilter filter) {
    switch (filter) {
      case _SourceFilter.all:
        return '全部';
      case _SourceFilter.enabled:
        return '启用';
      case _SourceFilter.disabled:
        return '停用';
      case _SourceFilter.custom:
        return '自定义';
    }
  }

  int _filterCount(_SourceFilter filter) {
    switch (filter) {
      case _SourceFilter.all:
        return allSources.length;
      case _SourceFilter.enabled:
        return enabledCount;
      case _SourceFilter.disabled:
        return disabledCount;
      case _SourceFilter.custom:
        return customCount;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.background,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: AppColors.background,
          leading: const LiquidGlassBackButton(),
          middle: Text(
            '影视源管理',
            style: app_text_style.AppTextStyle.headlineSmall.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              LiquidGlassButton(
                isNavigationAction: true,
                semanticLabel: '添加播放源',
                sfSymbol: 'plus',
                icon: CupertinoIcons.add,
                iconSize: 17,
                minimumSize: const Size(34, 34),
                borderRadius: 12,
                tint: AppColors.primary,
                onTap: () {
                  controller.showCustomVodConfigAlert();
                },
              ),
              const SizedBox(width: 8),
              LiquidGlassButton(
                isNavigationAction: true,
                semanticLabel: '更多播放源操作',
                sfSymbol: 'ellipsis',
                icon: CupertinoIcons.ellipsis,
                iconSize: 17,
                minimumSize: const Size(34, 34),
                borderRadius: 12,
                tint: AppColors.primary,
                onTap: () {
                  _showActionSheet();
                },
              ),
            ],
          ),
        ),
        child: SafeArea(
          child: GetBuilder<SettingController>(
            builder: (_) {
              _loadSourceStates();
              return Column(
                children: [
                  // 统计信息卡片
                  _buildStatsCard(),
                  _buildFilterBar(),

                  // 源列表
                  Expanded(child: _buildSourceList()),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildStatsCard() {
    return Container(
      margin: const EdgeInsets.fromLTRB(15, 15, 15, 10),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.divider, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(CupertinoIcons.tv, color: AppColors.primary, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '已启用 $enabledCount / ${allSources.length} 个源',
                  style: app_text_style.AppTextStyle.headlineMedium.copyWith(
                    fontWeight: FontWeight.bold,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  disabledCount > 0
                      ? '$disabledCount 个已停用，搜索时会自动跳过'
                      : '搜索时将使用所有已启用的播放源',
                  style: app_text_style.AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _buildSummaryPill('可用', availableCount, AppColors.success),
                    _buildSummaryPill('自定义', customCount, AppColors.primary),
                    _buildSummaryPill('停用', disabledCount, AppColors.warning),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryPill(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '$label $count',
        style: app_text_style.AppTextStyle.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildFilterBar() {
    return Container(
      height: 42,
      margin: const EdgeInsets.fromLTRB(15, 0, 15, 12),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _SourceFilter.values.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final filter = _SourceFilter.values[index];
          final isSelected = filter == selectedFilter;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => selectedFilter = filter);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.14)
                    : AppColors.cardBackground,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: isSelected
                      ? AppColors.primary.withValues(alpha: 0.45)
                      : AppColors.divider,
                  width: 1,
                ),
              ),
              child: Text(
                '${_filterLabel(filter)} ${_filterCount(filter)}',
                style: app_text_style.AppTextStyle.bodySmall.copyWith(
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSecondary,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSourceList() {
    if (allSources.isEmpty) {
      return _buildEmptyState();
    }

    final sources = visibleSources;
    if (sources.isEmpty) {
      return _buildFilteredEmptyState();
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
      itemCount: sources.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final source = sources[index];
        final isEnabled = sourceEnabledMap[source.url] ?? true;

        return _buildSourceItem(source, isEnabled);
      },
    );
  }

  Widget _buildSourceItem(VideoSourceEntity source, bool isEnabled) {
    final sourceName = source.name.isNotEmpty ? source.name : '未命名源';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isEnabled
              ? AppColors.primary.withValues(alpha: 0.3)
              : AppColors.divider,
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.textSecondary.withValues(alpha: 0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            HapticFeedback.lightImpact();
            _toggleSource(source.url);
          },
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                // 图标
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isEnabled
                          ? [
                              AppColors.primary.withValues(alpha: 0.2),
                              AppColors.secondary.withValues(alpha: 0.1),
                            ]
                          : [
                              AppColors.textSecondary.withValues(alpha: 0.1),
                              AppColors.textSecondary.withValues(alpha: 0.05),
                            ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _isCustomSource(source)
                        ? CupertinoIcons.slider_horizontal_3
                        : CupertinoIcons.tv,
                    color: isEnabled
                        ? AppColors.primary
                        : AppColors.textSecondary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 16),

                // 内容
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              sourceName,
                              style: app_text_style.AppTextStyle.headlineSmall
                                  .copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: isEnabled
                                        ? AppColors.textPrimary
                                        : AppColors.textSecondary,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusDot(isEnabled),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _buildSourceDescription(source, isEnabled),
                        style: app_text_style.AppTextStyle.bodySmall.copyWith(
                          color: AppColors.textTertiary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 8),
                      _buildSourceTags(source, isEnabled),
                    ],
                  ),
                ),

                if (_isCustomSource(source)) ...[
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.lightImpact();
                      controller.showCustomVodConfigAlert(entity: source);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        CupertinoIcons.pencil,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      HapticFeedback.mediumImpact();
                      controller.removeVodConfig(source);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        CupertinoIcons.trash,
                        color: AppColors.error,
                        size: 18,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],

                // 开关
                LiquidGlassSwitch(
                  value: isEnabled,
                  onChanged: (value) {
                    HapticFeedback.lightImpact();
                    _toggleSource(source.url);
                  },
                  activeColor: AppColors.primary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _buildSourceDescription(VideoSourceEntity source, bool isEnabled) {
    final type = _isCustomSource(source) ? '自定义播放源' : '内置播放源';
    if (!isEnabled) {
      return '$type · 搜索时已跳过';
    }
    if (source.available) {
      return '$type · 可参与搜索';
    }
    return '$type · 等待搜索验证';
  }

  Widget _buildStatusDot(bool isEnabled) {
    final color = isEnabled ? AppColors.success : AppColors.textTertiary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        isEnabled ? '启用中' : '已停用',
        style: app_text_style.AppTextStyle.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildSourceTags(VideoSourceEntity source, bool isEnabled) {
    List<Widget> tags = [];

    if (_isCustomSource(source)) {
      tags.add(_buildTag('自定义', AppColors.primary));
    } else {
      tags.add(_buildTag('内置', AppColors.secondary));
    }

    if (source.available) {
      tags.add(_buildTag('可用', AppColors.success));
    } else {
      tags.add(_buildTag('待验证', AppColors.textTertiary));
    }

    if (!isEnabled) {
      tags.add(_buildTag('搜索跳过', AppColors.warning));
    }

    return Wrap(spacing: 6, runSpacing: 4, children: tags);
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        text,
        style: app_text_style.AppTextStyle.labelSmall.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      margin: const EdgeInsets.all(30),
      padding: const EdgeInsets.all(40),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider, width: 1),
      ),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary.withValues(alpha: 0.2),
                  AppColors.secondary.withValues(alpha: 0.1),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Icon(CupertinoIcons.tv, color: AppColors.primary, size: 40),
          ),
          const SizedBox(height: 24),
          Text(
            '暂无影视源',
            style: app_text_style.AppTextStyle.headlineMedium.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '请先在设置中添加影视源',
            style: app_text_style.AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 20),
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              controller.showCustomVodConfigAlert();
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.28),
                  width: 1,
                ),
              ),
              child: Text(
                '添加播放源',
                style: app_text_style.AppTextStyle.bodySmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilteredEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              CupertinoIcons.slider_horizontal_3,
              color: AppColors.textTertiary,
              size: 38,
            ),
            const SizedBox(height: 14),
            Text(
              '这个筛选下暂无播放源',
              style: app_text_style.AppTextStyle.headlineSmall.copyWith(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '可以切回全部查看，或添加一个自定义源。',
              style: app_text_style.AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  void _showActionSheet() {
    showCupertinoModalPopup(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text('批量操作'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () {
              Get.back();
              _selectAll();
            },
            child: Text('全选所有源'),
          ),
          CupertinoActionSheetAction(
            onPressed: () {
              Get.back();
              _deselectAll();
            },
            child: Text('取消选择所有源'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Get.back(),
          child: Text('取消'),
        ),
      ),
    );
  }
}
