import 'dart:io';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/colors/app_colors.dart';
import '../../../data/reading/reading_speech.dart';
import '../../../services/reading/reading_tts_service.dart';
import 'reading_style.dart';

/// 页面只发出命令，朗读和章节队列由长生命周期服务持有。
class ReadingTtsPanel extends StatefulWidget {
  const ReadingTtsPanel({
    super.key,
    required this.service,
    this.onStartHere,
    this.onContinue,
    this.bookId,
    this.palette = 'system',
  });

  final ReadingTtsService service;
  final Future<void> Function()? onStartHere, onContinue;
  final String? bookId;
  final String palette;

  @override
  State<ReadingTtsPanel> createState() => _ReadingTtsPanelState();
}

class _ReadingTtsPanelState extends State<ReadingTtsPanel> {
  double? draftRate;
  bool hasSaved = false;
  @override
  void initState() {
    super.initState();
    _loadPreferences();
    if (widget.bookId != null) {
      widget.service
          .savedPositionFor(widget.bookId!)
          .then((value) {
            if (mounted) setState(() => hasSaved = value != null);
          })
          .catchError((Object _) {});
    }
  }

  Future<void> _loadPreferences() async {
    try {
      await widget.service.loadSettings();
      if (!mounted) return;
      if (!widget.service.settings.value.isOnline && !Platform.isLinux) {
        await widget.service.loadVoices();
      }
    } catch (_) {
      if (mounted) widget.service.error.value = '无法读取朗读设置，请重试';
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReadingColors.of(context, palette: widget.palette);
    final service = widget.service;
    final brightness = colors.dark ? Brightness.dark : Brightness.light;
    return Theme(
      data: Theme.of(context).copyWith(
        brightness: brightness,
        canvasColor: colors.surface,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primary,
          brightness: brightness,
          surface: colors.surface,
          onSurface: colors.foreground,
        ),
        textTheme: Theme.of(context).textTheme.apply(
          bodyColor: colors.foreground,
          displayColor: colors.foreground,
        ),
      ),
      child: Obx(() {
        final settings = service.settings.value;
        final voices = service.availableVoices;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 560,
              maxHeight: MediaQuery.sizeOf(context).height * .85,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '朗读文字',
                      style: TextStyle(
                        color: colors.foreground,
                        fontSize: 20,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      service.hasBook
                          ? '${service.bookName.value} · ${service.chapterName.value} · 第 ${service.currentParagraph.value + 1} 段'
                          : '离开阅读页也可继续听。',
                      style: TextStyle(color: colors.secondary, fontSize: 13),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        ChoiceChip(
                          label: const Text('在线云泽'),
                          selected: settings.isOnline,
                          onSelected: (_) => _start(
                            () => service.setMode(ReadingSpeechMode.online),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('系统朗读'),
                          selected: !settings.isOnline,
                          onSelected: Platform.isLinux
                              ? null
                              : (_) => _start(
                                  () =>
                                      service.setMode(ReadingSpeechMode.system),
                                ),
                        ),
                      ],
                    ),
                    if (settings.isOnline) const SizedBox(height: 8),
                    if (service.loading.value) ...[
                      const SizedBox(height: 8),
                      Text(settings.isOnline ? '正在合成…' : '正在准备朗读…'),
                    ],
                    if (service.error.value.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        service.error.value,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    if (service.error.value.isNotEmpty && service.hasBook)
                      TextButton.icon(
                        onPressed: () => _start(service.resume),
                        icon: const Icon(Icons.refresh),
                        label: const Text('重试朗读'),
                      ),
                    const SizedBox(height: 18),
                    if (widget.onStartHere != null)
                      LayoutBuilder(
                        builder: (context, bounds) {
                          final start = _startButton(
                            label: '从当前位置朗读',
                            icon: Icons.play_arrow_rounded,
                            action: widget.onStartHere!,
                            colors: colors,
                            primary: true,
                            disabled: service.loading.value,
                          );
                          if (widget.onContinue == null || !hasSaved) {
                            return start;
                          }
                          final resume = _startButton(
                            label: '继续上次朗读',
                            icon: Icons.history_rounded,
                            action: widget.onContinue!,
                            colors: colors,
                            primary: false,
                            disabled: service.loading.value,
                          );
                          if (bounds.maxWidth < 440) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                start,
                                const SizedBox(height: 8),
                                resume,
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: start),
                              const SizedBox(width: 8),
                              Expanded(child: resume),
                            ],
                          );
                        },
                      ),
                    if (service.hasBook) ...[
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton.filledTonal(
                            tooltip: '上一段',
                            onPressed: () => service.skip(-1),
                            icon: const Icon(Icons.skip_previous_rounded),
                          ),
                          const SizedBox(width: 16),
                          IconButton.filled(
                            tooltip: service.playing.value ? '暂停朗读' : '继续朗读',
                            onPressed: () => service.playing.value
                                ? service.pause()
                                : service.resume(),
                            icon: Icon(
                              service.playing.value
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton.filledTonal(
                            tooltip: '下一段',
                            onPressed: () => service.skip(1),
                            icon: const Icon(Icons.skip_next_rounded),
                          ),
                          const SizedBox(width: 16),
                          IconButton(
                            tooltip: '停止朗读',
                            onPressed: service.stop,
                            icon: const Icon(Icons.stop_rounded),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        const Icon(Icons.speed_rounded, size: 20),
                        const SizedBox(width: 10),
                        const Text('语速'),
                        Expanded(
                          child: Slider(
                            value: draftRate ?? settings.activeRate,
                            min: settings.isOnline ? .5 : .25,
                            max: settings.isOnline ? 2 : .9,
                            onChanged: (value) =>
                                setState(() => draftRate = value),
                            onChangeEnd: (value) {
                              setState(() => draftRate = null);
                              _start(() => service.setRate(value));
                            },
                            activeColor: AppColors.primary,
                          ),
                        ),
                        Text(
                          '${(draftRate ?? settings.activeRate).toStringAsFixed(2)}×',
                        ),
                      ],
                    ),
                    if (!settings.isOnline && voices.isNotEmpty)
                      DropdownButtonFormField<String>(
                        key: ValueKey(
                          '${settings.voice['name']}/${settings.voice['locale']}',
                        ),
                        decoration: const InputDecoration(labelText: '系统声音'),
                        dropdownColor: colors.surface,
                        style: TextStyle(color: colors.foreground),
                        initialValue:
                            voices.indexWhere(
                                  (v) =>
                                      v['name'] == settings.voice['name'] &&
                                      v['locale'] == settings.voice['locale'],
                                ) >=
                                0
                            ? '${voices.indexWhere((v) => v['name'] == settings.voice['name'] && v['locale'] == settings.voice['locale'])}'
                            : null,
                        hint: const Text('系统默认'),
                        items: [
                          for (var i = 0; i < voices.length; i++)
                            DropdownMenuItem(
                              value: '$i',
                              child: Text(
                                '${voices[i]['name']} · ${voices[i]['locale'] ?? ''}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (index) {
                          if (index != null) {
                            _start(
                              () => service.setVoice(voices[int.parse(index)]),
                            );
                          }
                        },
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        ActionChip(
                          label: const Text('15 分钟后暂停'),
                          onPressed: () =>
                              service.sleepAfter(const Duration(minutes: 15)),
                        ),
                        ActionChip(
                          label: const Text('30 分钟后暂停'),
                          onPressed: () =>
                              service.sleepAfter(const Duration(minutes: 30)),
                        ),
                        ActionChip(
                          label: const Text('取消定时'),
                          onPressed: () => service.sleepAfter(null),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Future<void> _start(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('无法开始朗读：$error')));
    }
  }

  Widget _startButton({
    required String label,
    required IconData icon,
    required Future<void> Function() action,
    required ReadingColors colors,
    required bool primary,
    required bool disabled,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 48,
      child: FilledButton.icon(
        onPressed: disabled ? null : () => _start(action),
        style: FilledButton.styleFrom(
          backgroundColor: primary ? scheme.primaryContainer : colors.surface,
          foregroundColor: primary
              ? scheme.onPrimaryContainer
              : colors.foreground,
          disabledBackgroundColor: colors.surface,
          disabledForegroundColor: colors.secondary,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          iconSize: 20,
          shape: const StadiumBorder(),
          side: primary ? BorderSide.none : BorderSide(color: colors.border),
        ),
        icon: Icon(icon, size: 20),
        label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}
