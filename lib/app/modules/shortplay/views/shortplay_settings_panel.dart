import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../design/colors/app_colors.dart';
import '../../../services/shortplay/shortplay_features.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../controllers/shortplay_playback_settings_controller.dart';
import '../controllers/shortplay_danmaku_controller.dart';

class ShortplaySettingsPanel extends StatefulWidget {
  const ShortplaySettingsPanel({
    super.key,
    required this.settings,
    required this.onAction,
    this.landscape = false,
    this.danmaku,
    this.cacheLabel,
    this.canCache = false,
    this.mobilePrewarm = false,
    this.onMobilePrewarmChanged,
  });
  final ShortplayPlaybackSettingsController settings;
  final ValueChanged<String> onAction;
  final bool landscape;
  final ShortplayDanmakuController? danmaku;
  final String? cacheLabel;
  final bool canCache;
  final bool mobilePrewarm;
  final ValueChanged<bool>? onMobilePrewarmChanged;
  @override
  State<ShortplaySettingsPanel> createState() => _ShortplaySettingsPanelState();
}

class _SettingChoice {
  const _SettingChoice(
    this.label,
    this.key,
    this.action, {
    this.selected = false,
  });
  final String label;
  final Key key;
  final VoidCallback? action;
  final bool selected;
}

class _ShortplaySettingsPanelState extends State<ShortplaySettingsPanel> {
  Color get _surface => Color.alphaBlend(
    AppColors.textPrimary.withValues(alpha: .07),
    AppColors.background,
  );
  Color get _track =>
      Color.alphaBlend(AppColors.textPrimary.withValues(alpha: .055), _surface);
  String _speed(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(1) : '$value';

  Widget _label(String value, {String? detail}) => Padding(
    padding: const EdgeInsets.only(top: 12, bottom: 6),
    child: Row(
      children: [
        Text(
          value,
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
        if (detail != null) ...[
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              detail,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ],
    ),
  );

  Widget _segments(
    List<_SettingChoice> choices, {
    double fontSize = 13,
  }) => LayoutBuilder(
    builder: (context, bounds) {
      final style = TextStyle(
        fontFamily: Theme.of(context).textTheme.labelMedium?.fontFamily,
        fontFamilyFallback: Theme.of(
          context,
        ).textTheme.labelMedium?.fontFamilyFallback,
        fontSize: fontSize,
        height: 1.25,
        fontWeight: FontWeight.w500,
      );
      var minimum = 44.0, height = 34.0;
      for (final choice in choices) {
        final painter = TextPainter(
          text: TextSpan(text: choice.label, style: style),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        )..layout();
        minimum = math.max(minimum, painter.width + 10);
        height = math.max(height, painter.height + 8);
        painter.dispose();
      }
      final width = math.max(minimum, (bounds.maxWidth - 6) / choices.length);
      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: _track,
          borderRadius: BorderRadius.circular(12),
        ),
        // 通常一行完整显示；窄屏或大字体横向滚动，不把选择条拆成多行。
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final choice in choices)
                SizedBox(
                  width: width,
                  height: height,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 1),
                    child: Semantics(
                      selected: choice.selected,
                      child: TextButton(
                        key: choice.key,
                        onPressed: choice.action,
                        style: TextButton.styleFrom(
                          minimumSize: const Size(44, 34),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 2,
                            vertical: 4,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          foregroundColor: choice.selected
                              ? AppColors.background
                              : AppColors.textSecondary,
                          backgroundColor: choice.selected
                              ? Color.alphaBlend(
                                  AppColors.textPrimary.withValues(alpha: .93),
                                  _surface,
                                )
                              : Colors.transparent,
                          disabledForegroundColor: AppColors.textTertiary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(9),
                          ),
                        ),
                        child: Text(choice.label, style: style, maxLines: 1),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) {
    final c = widget.settings;
    return Material(
      color: _surface,
      borderRadius: widget.landscape
          ? const BorderRadius.horizontal(left: Radius.circular(26))
          : const BorderRadius.vertical(top: Radius.circular(28)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: widget.landscape,
        child: Column(
          children: [
            if (!widget.landscape)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onVerticalDragEnd: (details) {
                  if ((details.primaryVelocity ?? 0) > 180) {
                    widget.onAction('close');
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 9, 0, 1),
                  child: Center(
                    child: Container(
                      width: 34,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.textTertiary.withValues(alpha: .35),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '播放设置',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '关闭播放设置',
                    onPressed: () => widget.onAction('close'),
                    style: IconButton.styleFrom(backgroundColor: _track),
                    icon: Icon(
                      Icons.close_rounded,
                      color: AppColors.textSecondary,
                      size: 20,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                key: const ValueKey('shortplay-settings-scroll'),
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 16),
                child: Obx(
                  () => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (ShortplayFeatures.danmaku)
                        if (widget.danmaku case final danmaku?) ...[
                          Container(
                            padding: const EdgeInsets.fromLTRB(14, 2, 8, 2),
                            decoration: BoxDecoration(
                              color: _track,
                              borderRadius: BorderRadius.circular(17),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.subtitles_outlined,
                                  color: AppColors.textSecondary,
                                  size: 21,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '弹幕',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Switch.adaptive(
                                  key: const ValueKey(
                                    'shortplay-danmaku-switch',
                                  ),
                                  value: danmaku.enabled.value,
                                  activeTrackColor: AppColors.primary,
                                  materialTapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  onChanged: (value) =>
                                      danmaku.setEnabled(value),
                                ),
                              ],
                            ),
                          ),
                          if (danmaku.enabled.value &&
                              danmaku.message.value.isNotEmpty)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                key: const ValueKey('shortplay-danmaku-retry'),
                                onPressed: danmaku.loading.value
                                    ? null
                                    : danmaku.retry,
                                child: const Text('弹幕加载失败，点击重试'),
                              ),
                            ),
                          const SizedBox(height: 10),
                        ],
                      Material(
                        color: _track,
                        borderRadius: BorderRadius.circular(17),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(17),
                          onTap: () => widget.onAction('episodes'),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.video_library_outlined,
                                  color: AppColors.textSecondary,
                                  size: 21,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '选集与剧情简介',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: AppColors.textTertiary,
                                  size: 20,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (widget.cacheLabel != null) ...[
                        const SizedBox(height: 10),
                        Material(
                          color: _track,
                          borderRadius: BorderRadius.circular(17),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 2,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.download_for_offline_outlined,
                                  color: AppColors.textSecondary,
                                  size: 21,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    '离线缓存',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                Tooltip(
                                  message: widget.cacheLabel!,
                                  child: TextButton(
                                    onPressed: widget.canCache
                                        ? () => widget.onAction('cache')
                                        : null,
                                    style: TextButton.styleFrom(
                                      minimumSize: const Size(44, 40),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text('选择集数'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (widget.onMobilePrewarmChanged != null) ...[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _track,
                            borderRadius: BorderRadius.circular(17),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.network_check_rounded,
                                size: 21,
                                color: AppColors.textSecondary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '移动网络预热',
                                      style: TextStyle(
                                        color: AppColors.textPrimary,
                                        fontSize: 14,
                                      ),
                                    ),
                                    Text(
                                      '默认仅 Wi-Fi，提前加载后续剧集',
                                      style: TextStyle(
                                        color: AppColors.textTertiary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Switch.adaptive(
                                key: const ValueKey('shortplay-mobile-prewarm'),
                                value: widget.mobilePrewarm,
                                activeTrackColor: AppColors.primary,
                                materialTapTargetSize:
                                    MaterialTapTargetSize.shrinkWrap,
                                onChanged: widget.onMobilePrewarmChanged,
                              ),
                            ],
                          ),
                        ),
                      ],
                      _label('倍速', detail: '${_speed(c.speed.value)} 倍'),
                      _segments([
                        for (final value in ShortplayLibraryService.speeds)
                          _SettingChoice(
                            '${_speed(value)}x',
                            ValueKey('shortplay-speed-$value'),
                            () => c.setSpeed(value),
                            selected: c.speed.value == value,
                          ),
                      ]),
                      _label(
                        '清晰度',
                        detail: c.changingQuality.value
                            ? '正在切换'
                            : c.definition.toUpperCase(),
                      ),
                      if (c.definitions.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Text(
                            '画面准备完成后显示本集可用档位',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        )
                      else
                        _segments([
                          for (final value in c.definitions)
                            _SettingChoice(
                              value.toUpperCase(),
                              ValueKey('shortplay-quality-$value'),
                              c.canChange ? () => c.changeQuality(value) : null,
                              selected: c.definition == value,
                            ),
                        ]),
                      AnimatedBuilder(
                        animation: c.sleepTimer,
                        builder: (context, _) => Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label(
                              '定时关闭',
                              detail: c.sleepTimer.isDeadline
                                  ? '剩余 ${c.sleepTimer.statusText}'
                                  : null,
                            ),
                            _segments([
                              _SettingChoice(
                                '不开启',
                                const ValueKey('shortplay-sleep-off'),
                                c.sleepTimer.cancel,
                                selected: !c.sleepTimer.isActive,
                              ),
                              for (final value in [15, 30, 60, 90])
                                _SettingChoice(
                                  '$value分钟',
                                  ValueKey('shortplay-sleep-$value'),
                                  () =>
                                      c.startDuration(Duration(minutes: value)),
                                ),
                            ], fontSize: 12),
                          ],
                        ),
                      ),
                      if (c.notice.value.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Text(
                            c.notice.value,
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
