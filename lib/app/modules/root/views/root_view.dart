import 'package:zhenhe/app/common/liquid_glass_bottom_nav_bar.dart';
import 'package:zhenhe/app/common/widgets/liquid_glass_tab_bar.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/glass/app_glass_side_navigation_rail.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import '../controllers/root_controller.dart';
import '../../music_player/views/music_home_view.dart';

class RootView extends GetView<RootController> {
  const RootView({super.key});

  @override
  Widget build(BuildContext context) {
    final useSideNavRail = MediaQuery.sizeOf(context).width >= 600;
    final showSideNavDetail = MediaQuery.sizeOf(context).width >= 700;
    return GetBuilder<RootController>(
      builder: (controller) {
        return Obx(() {
          final isMusicMode = controller.isMusicMode.value;
          // 使用 PopScope 包装，拦截 Android 返回键
          return PopScope(
            canPop: false, // 阻止默认返回行为
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return; // 如果已经 pop 了，不做处理
              // 调用双击返回处理逻辑
              controller.handleBackPressed();
            },
            child: isMusicMode
                ? const MusicHomeView()
                : _buildContent(
                    context,
                    controller,
                    useSideNavRail,
                    showSideNavDetail,
                  ),
          );
        });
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
                Obx(() {
                  return AppGlassSideNavigationRail(
                    selectedIndex: controller.selectedIndex.value,
                    onSelected: controller.onTap,
                    extended: showSideNavDetail,
                    destinations: controller.destinations,
                    leading: GestureDetector(
                      onLongPress: controller.onLongPressLogo,
                      child: Container(
                        margin: EdgeInsets.only(top: 20),
                        decoration: BoxDecoration(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? AppColors.black
                              : AppColors.cardBackground,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: IconButton(
                          padding: EdgeInsets.all(3),
                          tooltip: '系统通知',
                          icon: Image.asset(
                            'assets/images/logo_egg.png',
                            width: 35,
                            height: 35,
                          ),
                          onPressed: controller.onTapNotice,
                          constraints: const BoxConstraints(),
                        ),
                      ),
                    ),
                  );
                }),
              Expanded(child: Obx(() => _buildTabContent(controller))),
            ],
          ),
        ),
        bottomNavigationBar: useSideNavRail
            ? null
            : Obx(
                () => LiquidGlassBottomNavBar(
                  currentIndex: controller.selectedIndex.value,
                  items: [
                    for (final destination in controller.destinations)
                      TabItem(
                        label: destination.label,
                        icon: destination.icon,
                        selectedIcon: destination.selectedIcon,
                      ),
                  ],
                  onTap: controller.onTap,
                ),
              ),
      ),
    );
  }

  Widget _buildTabContent(RootController controller) {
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
              color: AppColors.background,
              child: const Center(child: Text('正在切换页面…')),
            ),
          ),
      ],
    );
  }
}
