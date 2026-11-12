import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../design/components/zh_empty_state.dart';
import '../../../design/components/zh_segmented.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../music_player/views/music_home_view.dart';
import '../../reading/views/reading_pages.dart';
import '../controllers/media_home_controller.dart';

class MediaHomeView extends StatefulWidget {
  const MediaHomeView({super.key, this.musicBuilder, this.readingBuilder});

  final WidgetBuilder? musicBuilder;
  final WidgetBuilder? readingBuilder;

  @override
  State<MediaHomeView> createState() => _MediaHomeViewState();
}

class _MediaHomeViewState extends State<MediaHomeView> {
  late final MediaHomeController _controller = Get.find<MediaHomeController>();
  bool _musicVisited = false;
  bool _readingVisited = false;

  @override
  Widget build(BuildContext context) => Obx(() {
    final c = ZhColors.of(context);
    final requested = _controller.segment.value;
    final showMusic = _controller.showMusic;
    final isVip = _controller.isVip;
    final selected = showMusic ? requested : MediaSegment.reading;
    _musicVisited |= selected == MediaSegment.music && isVip;
    _readingVisited |= selected == MediaSegment.reading;

    return ColoredBox(
      color: c.bg,
      // 整页统一避让顶部安全区，避免分段下方的子页面重复留白。
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            if (showMusic)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ZhSpace.lg,
                  ZhSpace.sm,
                  ZhSpace.lg,
                  ZhSpace.xs,
                ),
                child: ZhSegmented<MediaSegment>(
                  segments: const [
                    (MediaSegment.music, '音乐'),
                    (MediaSegment.reading, '阅读'),
                  ],
                  selected: selected,
                  accent: selected == MediaSegment.music ? c.violet : c.teal,
                  onChanged: _controller.select,
                ),
              ),
            Expanded(
              child: IndexedStack(
                index: selected.index,
                children: [
                  TickerMode(
                    enabled: selected == MediaSegment.music,
                    child: !showMusic
                        ? const SizedBox.shrink()
                        : !isVip
                        ? ZhEmptyState(
                            title: '音乐为会员功能',
                            actionLabel: '开通会员',
                            onAction: _controller.requireVip,
                          )
                        : _musicVisited
                        ? (widget.musicBuilder?.call(context) ??
                              const MusicHomeView(embedded: true))
                        : const SizedBox.shrink(),
                  ),
                  TickerMode(
                    enabled: selected == MediaSegment.reading,
                    child: _readingVisited
                        ? (widget.readingBuilder?.call(context) ??
                              const ReadingHomeView(embedded: true))
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  });
}
