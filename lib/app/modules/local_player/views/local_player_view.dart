import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../common/video_player/player_widget.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../controllers/local_player_controller.dart';

/// 播放器工具播放页：复用影视详情同一套播放内核与控件。
class LocalPlayerView extends GetView<LocalPlayerController> {
  const LocalPlayerView({super.key});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) controller.rememberProgress();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: Stack(
          children: [
            Positioned.fill(child: PlayerWidget()),
            SafeArea(
              child: Obx(() {
                if (controller.player.isFullScreen) {
                  return const SizedBox.shrink();
                }
                return Align(
                  alignment: Alignment.topLeft,
                  child: Padding(
                    padding: const EdgeInsets.all(ZhSpace.sm),
                    child: ZhIconButton(
                      icon: Icons.arrow_back_rounded,
                      tooltip: '返回',
                      onPressed: () => Get.back(),
                    ),
                  ),
                );
              }),
            ),
            SafeArea(
              child: Obx(() {
                final message = controller.errorMessage.value;
                if (message.isEmpty) return const SizedBox.shrink();
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(ZhSpace.xl),
                    child: Text(
                      message,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 15, color: c.textSecondary),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
