import 'package:zhenhe/app/design/components/zh_bottom_bar.dart';
import 'package:zhenhe/app/design/components/zh_loading.dart';
import 'package:zhenhe/app/design/components/zh_side_rail.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/modules/media/controllers/media_home_controller.dart';
import 'package:zhenhe/app/modules/music_player/controllers/music_player_controller.dart';
import 'package:zhenhe/app/modules/music_player/views/mini_player_widget.dart';
import 'package:zhenhe/app/modules/root/models/root_tab_destination.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import '../controllers/root_controller.dart';

class RootView extends GetView<RootController> {
  const RootView({super.key});

  @override
  Widget build(BuildContext context) {
    final useSideNavRail = MediaQuery.sizeOf(context).width >= 600;
    final showSideNavDetail = MediaQuery.sizeOf(context).width >= 900;
    return GetBuilder<RootController>(
      builder: (controller) {
        // 使用 PopScope 包装，拦截 Android 返回键
        return PopScope(
          canPop: false, // 阻止默认返回行为
          onPopInvokedWithResult: (didPop, result) {
            if (didPop) return; // 如果已经 pop 了，不做处理
            // 调用双击返回处理逻辑
            controller.handleBackPressed();
          },
          child: _buildContent(
            context,
            controller,
            useSideNavRail,
            showSideNavDetail,
          ),
        );
      },
    );
  }

  /// 构建主体内容
  Widget _buildContent(
    BuildContext context,
    RootController controller,
    bool useSideNavRail,
    bool showSideNavDetail,
  ) {
    final items = [
      for (final destination in controller.destinations)
        ZhNavItem(
          label: destination.label,
          icon: destination.icon,
          selectedIcon: destination.selectedIcon,
          accent: switch (destination.id) {
            RootTabId.movies => ZhColors.of(context).brand,
            RootTabId.shortplay => ZhColors.of(context).coral,
            RootTabId.live => ZhColors.of(context).blue,
            RootTabId.media => ZhColors.of(context).violet,
            RootTabId.player => ZhColors.of(context).teal,
            RootTabId.profile => ZhColors.of(context).amber,
          },
        ),
    ];
    return FocusableActionDetector(
      autofocus: true,
      child: Scaffold(
        extendBody: true,
        body: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
          },
          child: Row(
            children: [
              if (useSideNavRail)
                Column(
                  children: [
                    SafeArea(
                      bottom: false,
                      right: false,
                      child: GestureDetector(
                        onLongPress: controller.onLongPressLogo,
                        child: Container(
                          margin: const EdgeInsets.only(top: 20),
                          decoration: BoxDecoration(
                            color: ZhColors.of(context).surface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: IconButton(
                            padding: const EdgeInsets.all(3),
                            tooltip: '系统通知',
                            icon: Image.asset(
                              'assets/images/app_logo.png',
                              width: 35,
                              height: 35,
                            ),
                            onPressed: controller.onTapNotice,
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: Obx(
                        () => ZhSideRail(
                          items: items,
                          currentIndex: controller.selectedIndex.value,
                          onTap: controller.onTap,
                          extended: showSideNavDetail,
                        ),
                      ),
                    ),
                  ],
                ),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Obx(() => _buildTabContent(context, controller)),
                    ),
                    if (useSideNavRail)
                      SafeArea(top: false, child: _buildMiniPlayer(controller)),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: useSideNavRail
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildMiniPlayer(controller),
                  Obx(
                    () => ZhBottomBar(
                      currentIndex: controller.selectedIndex.value,
                      items: items,
                      onTap: controller.onTap,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildMiniPlayer(RootController controller) {
    return Obx(() {
      final current = controller.currentIndex.value;
      final segment = Get.isRegistered<MediaHomeController>()
          ? Get.find<MediaHomeController>().segment.value
          : null;
      final track = Get.isRegistered<MusicPlayerController>()
          ? Get.find<MusicPlayerController>().currentTrack
          : null;
      final isMusicSegment =
          controller.tabIdAt(current) == RootTabId.media &&
          segment == MediaSegment.music;
      if (track == null || isMusicSegment) return const SizedBox.shrink();
      return MiniPlayerWidget(onOpen: controller.openMusicFullPlayer);
    });
  }

  Widget _buildTabContent(BuildContext context, RootController controller) {
    final current = controller.currentIndex.value;
    final retained = controller.retainedMediaIndex.value;
    final pendingMedia = controller.pendingMediaIndex.value;
    final isChangingMedia = pendingMedia != null && pendingMedia != current;
    final mediaIndex = controller.isMediaTab(current) ? current : retained;
    final ordinaryIndices = [
      for (var index = 0; index < controller.tabIds.length; index++)
        if (!controller.isMediaTab(index)) index,
    ];

    return Stack(
      children: [
        if (mediaIndex != null)
          Positioned.fill(
            key: ValueKey('root-media-$mediaIndex'),
            child: ExcludeFocus(
              excluding: current != mediaIndex || isChangingMedia,
              child: Offstage(
                offstage: current != mediaIndex || isChangingMedia,
                child: TickerMode(
                  enabled: current == mediaIndex && !isChangingMedia,
                  child: controller.widgets[mediaIndex],
                ),
              ),
            ),
          ),
        for (final index in ordinaryIndices)
          if (controller.visitedNonMediaTabs.contains(index))
            Positioned.fill(
              key: ValueKey('root-ordinary-$index'),
              child: ExcludeFocus(
                excluding: current != index || isChangingMedia,
                child: Offstage(
                  offstage: current != index || isChangingMedia,
                  child: TickerMode(
                    enabled: current == index && !isChangingMedia,
                    child: controller.widgets[index],
                  ),
                ),
              ),
            ),
        if (isChangingMedia)
          Positioned.fill(
            child: ColoredBox(
              color: ZhColors.of(context).bg,
              child: const ZhLoading(message: '正在切换页面…'),
            ),
          ),
      ],
    );
  }
}
