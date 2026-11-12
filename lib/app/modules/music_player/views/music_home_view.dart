import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../design/colors/color_font.dart';
import '../../../design/components/zh_segmented.dart';
import '../../../design/components/zh_icon_button.dart';
import '../../../design/tokens/zh_colors.dart';
import '../../../design/tokens/zh_typography.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../root/controllers/root_controller.dart';
import '../controllers/music_browse_controller.dart';
import '../controllers/music_player_controller.dart';
import '../models/music_navigation.dart';
import '../widgets/music_visuals.dart';
import 'mini_player_widget.dart';
import 'music_discover_view.dart';
import 'music_download_view.dart';
import 'music_full_player_view.dart';
import 'music_library_view.dart';
import 'music_search_view.dart';

/// 帧盒文音音乐页响应式壳层。
class MusicHomeView extends GetView<MusicBrowseController> {
  const MusicHomeView({super.key, this.embedded = false});

  final bool embedded;

  MusicPlayerController get player => Get.find<MusicPlayerController>();

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final current = player.currentTrack;
      return _MusicKeyboardNavigation(
        child: FocusScope(
          autofocus: true,
          child: Scaffold(
            backgroundColor: AppColors.background,
            body: Stack(
              fit: StackFit.expand,
              children: [
                MusicAmbientBackground(
                  coverUrl: current?.cover,
                  accent: ZhColors.of(context).violet,
                  intensity: 0.45,
                  child: _buildBrowseLayers(),
                ),
                // 覆盖层在 SafeArea 外铺满背景，播放器内部单独避让控件。
                Obx(
                  () => player.showFullPlayer.value
                      ? const Positioned.fill(child: MusicFullPlayerView())
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  Widget _buildBrowseLayers() => SafeArea(
    bottom: false,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= MusicLayout.wideBreakpoint;
        return Stack(
          children: [
            Obx(() {
              final covered =
                  controller.isSearchVisible.value ||
                  player.showFullPlayer.value;
              return ExcludeFocus(
                excluding: covered,
                child: ExcludeSemantics(
                  excluding: covered,
                  child: wide
                      ? _buildWideShell(context)
                      : _buildMobileShell(context),
                ),
              );
            }),
            Obx(
              () => controller.isSearchVisible.value
                  ? Positioned.fill(
                      child: ExcludeFocus(
                        excluding: player.showFullPlayer.value,
                        child: ExcludeSemantics(
                          excluding: player.showFullPlayer.value,
                          child: ColoredBox(
                            color: AppColors.background,
                            child: const MusicSearchView(),
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    ),
  );

  Widget _buildMobileShell(BuildContext context) {
    return Column(
      children: [
        if (embedded)
          _buildEmbeddedNavigation(context)
        else
          _MusicTopBar(
            onSearch: controller.openSearch,
            onDownloads: () => Get.to(() => const MusicDownloadView()),
          ),
        Expanded(child: _buildDestinationContent()),
        if (!embedded) ...[
          const MiniPlayerWidget(),
          _buildMobileNavigation(context),
          SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ],
      ],
    );
  }

  Widget _buildWideShell(BuildContext context) {
    return Row(
      children: [
        _buildSideNavigation(context),
        VerticalDivider(
          width: 1,
          thickness: 1,
          color: AppColors.divider.withValues(alpha: 0.2),
        ),
        Expanded(
          child: Column(
            children: [
              _MusicTopBar(
                compact: true,
                onSearch: controller.openSearch,
                onDownloads: () => Get.to(() => const MusicDownloadView()),
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: MusicLayout.maxContentWidth,
                    ),
                    child: _buildDestinationContent(),
                  ),
                ),
              ),
              if (!embedded)
                const Padding(
                  padding: EdgeInsets.fromLTRB(18, 0, 18, 12),
                  child: MiniPlayerWidget(),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDestinationContent() {
    return Obx(
      () => IndexedStack(
        index: controller.destination.value.index,
        children: const [MusicDiscoverView(), MusicLibraryView()],
      ),
    );
  }

  Widget _buildEmbeddedNavigation(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: ZhSpace.lg,
      vertical: ZhSpace.sm,
    ),
    child: Row(
      children: [
        Expanded(
          child: Obx(
            () => Align(
              alignment: Alignment.centerLeft,
              child: ZhSegmented<MusicDestination>(
                segments: [
                  for (final destination in MusicDestination.values)
                    (destination, destination.label),
                ],
                selected: controller.destination.value,
                accent: ZhColors.of(context).violet,
                onChanged: controller.selectDestination,
              ),
            ),
          ),
        ),
        ZhIconButton(
          tooltip: '下载管理',
          icon: CupertinoIcons.cloud_download,
          onPressed: () => Get.to(() => const MusicDownloadView()),
        ),
        ZhIconButton(
          tooltip: '搜索音乐',
          icon: CupertinoIcons.search,
          onPressed: controller.openSearch,
        ),
      ],
    ),
  );

  Widget _buildMobileNavigation(BuildContext context) {
    return Obx(
      () => Container(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: MusicVisuals.surface(context, alpha: 0.94),
          borderRadius: BorderRadius.circular(22),
          border: MusicVisuals.cardBorder(context),
          boxShadow: [
            BoxShadow(
              color: AppColors.mask.withValues(alpha: 0.1),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: MusicDestination.values.map((destination) {
            final selected = controller.destination.value == destination;
            return Expanded(
              child: Semantics(
                button: true,
                selected: selected,
                label: destination.label,
                child: InkWell(
                  onTap: () => controller.selectDestination(destination),
                  borderRadius: BorderRadius.circular(18),
                  child: AnimatedContainer(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    decoration: BoxDecoration(
                      color: selected
                          ? ZhColors.of(context).violet.withValues(alpha: 0.14)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          destination == MusicDestination.discover
                              ? CupertinoIcons.compass_fill
                              : CupertinoIcons.music_albums_fill,
                          color: selected
                              ? ZhColors.of(context).violet
                              : AppColors.textSecondary,
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          destination.label,
                          style: AppTextStyle.bodyMedium.copyWith(
                            color: selected
                                ? ZhColors.of(context).violet
                                : AppColors.textSecondary,
                            fontWeight: selected
                                ? FontWeight.w800
                                : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildSideNavigation(BuildContext context) {
    return SizedBox(
      width: 208,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: ZhColors.of(
                        context,
                      ).violet.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Image.asset('assets/images/app_logo.png'),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ZHENHE',
                          style: AppTextStyle.labelSmall.copyWith(
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Music',
                          style: AppTextStyle.headlineSmall.copyWith(
                            color: ZhColors.of(context).violet,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 34),
            Obx(
              () => Column(
                children: MusicDestination.values.map((destination) {
                  final selected = controller.destination.value == destination;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _SideNavigationItem(
                      icon: destination == MusicDestination.discover
                          ? CupertinoIcons.compass_fill
                          : CupertinoIcons.music_albums_fill,
                      label: destination.label,
                      selected: selected,
                      onTap: () => controller.selectDestination(destination),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 18),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(
                '快捷入口',
                style: AppTextStyle.labelSmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
            const SizedBox(height: 8),
            _SideNavigationItem(
              icon: CupertinoIcons.heart,
              label: '我的收藏',
              onTap: () =>
                  controller.openCollection(MusicCollectionKind.favorites),
            ),
            _SideNavigationItem(
              icon: CupertinoIcons.time,
              label: '最近播放',
              onTap: () =>
                  controller.openCollection(MusicCollectionKind.history),
            ),
            _SideNavigationItem(
              icon: CupertinoIcons.music_note_list,
              label: '播放队列',
              onTap: () => controller.openCollection(MusicCollectionKind.queue),
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}

class _MusicTopBar extends StatelessWidget {
  const _MusicTopBar({
    required this.onSearch,
    required this.onDownloads,
    this.compact = false,
  });

  final VoidCallback onSearch;
  final VoidCallback onDownloads;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? ZhSpace.xl : ZhSpace.lg,
        ZhSpace.md,
        compact ? ZhSpace.xl : ZhSpace.lg,
        ZhSpace.sm,
      ),
      child: Row(
        children: [
          Container(
            width: ZhSize.minTap,
            height: ZhSize.minTap,
            decoration: BoxDecoration(
              color: c.violet.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(ZhRadius.card),
            ),
            child: Icon(CupertinoIcons.music_note_2, color: c.violet),
          ),
          const SizedBox(width: ZhSpace.md),
          Expanded(child: Text('音乐空间', style: ZhTypography.title(c))),
          ZhIconButton(
            tooltip: '下载管理',
            onPressed: onDownloads,
            icon: CupertinoIcons.cloud_download,
          ),
          ZhIconButton(
            tooltip: '搜索音乐',
            onPressed: onSearch,
            icon: CupertinoIcons.search,
          ),
        ],
      ),
    );
  }
}

class _SideNavigationItem extends StatelessWidget {
  const _SideNavigationItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: selected
                ? ZhColors.of(context).violet.withValues(alpha: 0.14)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(15),
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 19,
                color: selected
                    ? ZhColors.of(context).violet
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Text(
                  label,
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: selected
                        ? ZhColors.of(context).violet
                        : AppColors.textSecondary,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 根页面会主动清空输入焦点，Esc 因此不能只依赖子树 Shortcuts。
/// 监听器随音乐壳层释放，并让上层路由（弹窗、下载页等）优先处理。
class _MusicKeyboardNavigation extends StatefulWidget {
  const _MusicKeyboardNavigation({required this.child});
  final Widget child;

  @override
  State<_MusicKeyboardNavigation> createState() =>
      _MusicKeyboardNavigationState();
}

class _MusicKeyboardNavigationState extends State<_MusicKeyboardNavigation> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_handleKey);
  }

  bool _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return false;
    }
    return Get.find<RootController>().dismissMusicLayer();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleKey);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
