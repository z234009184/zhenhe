import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'dart:async';

import 'package:zhenhe/app/common/liquid_glass_widget.dart';

import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/data/short_drama_source_entity.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_video_controller.dart';
import 'package:zhenhe/app/modules/short_video/views/short_drama_player_widget.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:share_plus/share_plus.dart';

int resolveShortDramaInitialPage(int requestedIndex, int itemCount) {
  if (itemCount <= 0) return 0;
  return requestedIndex.clamp(0, itemCount - 1);
}

class ShortVideoView extends StatefulWidget {
  const ShortVideoView({super.key});

  @override
  State<ShortVideoView> createState() => _ShortVideoViewState();
}

class _ShortVideoViewState extends State<ShortVideoView> {
  late final ShortVideoController controller = Get.find<ShortVideoController>();
  bool _canPop = false;
  bool _isLeaving = false;

  Future<void> _leavePage() async {
    if (_isLeaving || !mounted) return;
    _isLeaving = true;
    try {
      await controller.prepareToLeavePage();
      if (!mounted) return;
      setState(() => _canPop = true);
      await WidgetsBinding.instance.endOfFrame;
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        Navigator.of(context).pop();
      }
    } catch (error) {
      logger.w('退出短剧页清理失败: ${error.runtimeType}');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('播放资源释放失败，请重试返回')));
      }
    } finally {
      _isLeaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final pageController = controller;
    return PopScope(
      canPop: _canPop,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_leavePage());
      },
      child: Obx(() {
        final section = pageController.selectedSection.value;
        return Scaffold(
          backgroundColor: section == ShortDramaSection.recommend
              ? Colors.black
              : AppColors.background,
          body: Stack(
            children: [
              Positioned.fill(
                child: switch (section) {
                  ShortDramaSection.recommend => _RecommendationFeed(
                    controller: controller,
                  ),
                  ShortDramaSection.theater => _TheaterPage(
                    controller: controller,
                  ),
                  ShortDramaSection.following => _FollowingPage(
                    controller: controller,
                  ),
                },
              ),
              _SectionHeader(
                controller: pageController,
                section: section,
                onBack: _leavePage,
              ),
            ],
          ),
        );
      }),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.controller,
    required this.section,
    required this.onBack,
  });
  final VoidCallback onBack;
  final ShortVideoController controller;
  final ShortDramaSection section;

  @override
  Widget build(BuildContext context) {
    final isCinema = section == ShortDramaSection.recommend;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: SafeArea(
        bottom: false,
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 54),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Container(
                  margin: const EdgeInsets.only(top: 8),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isCinema
                        ? Colors.black.withValues(alpha: 0.42)
                        : AppColors.cardBackground.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: isCinema
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppColors.divider,
                    ),
                    boxShadow: isCinema
                        ? null
                        : [
                            BoxShadow(
                              color: AppColors.mask.withValues(alpha: 0.08),
                              blurRadius: 18,
                            ),
                          ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: ShortDramaSection.values.map((item) {
                      final selected = item == section;
                      final label = switch (item) {
                        ShortDramaSection.recommend => '推荐',
                        ShortDramaSection.theater => '剧场',
                        ShortDramaSection.following => '追剧',
                      };
                      return Semantics(
                        button: true,
                        selected: selected,
                        label: '$label短剧',
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => controller.selectSection(item),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.primary
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : isCinema
                                    ? Colors.white70
                                    : AppColors.textSecondary,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 6,
              top: 8,
              child: LiquidGlassBackButton(onTap: onBack, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecommendationFeed extends StatefulWidget {
  const _RecommendationFeed({required this.controller});
  final ShortVideoController controller;

  @override
  State<_RecommendationFeed> createState() => _RecommendationFeedState();
}

class _RecommendationFeedState extends State<_RecommendationFeed> {
  late final PageController _pageController;
  late final ShortDramaPlayerController _playerController;
  late final Worker _dramaWorker;
  bool _disposed = false;
  int _currentPage = 0;

  @override
  void initState() {
    super.initState();
    _currentPage = resolveShortDramaInitialPage(
      widget.controller.currentIndex.value,
      widget.controller.dramas.length,
    );
    if (widget.controller.dramas.isNotEmpty &&
        widget.controller.currentIndex.value != _currentPage) {
      widget.controller.currentIndex.value = _currentPage;
    }
    _pageController = PageController(initialPage: _currentPage);
    _playerController = Get.put(
      ShortDramaPlayerController(),
      tag: 'short_drama_main_player',
    );
    widget.controller.registerPlayerController(_playerController);
    _playerController.isPageVisible = () =>
        !_disposed && widget.controller.isPageVisible.value;
    _playerController.onVideoFinished = () {
      if (!_disposed && app.isAutoPlayNext.value) _goToPage(_currentPage + 1);
    };
    _dramaWorker = ever<List<MovieDetailEntity>>(widget.controller.dramas, (_) {
      if (_disposed || widget.controller.dramas.isEmpty) return;
      final index = widget.controller.currentIndex.value.clamp(
        0,
        widget.controller.dramas.length - 1,
      );
      if (_playerController.currentDrama.value == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_disposed) return;
          if (_pageController.hasClients && index != 0) {
            _pageController.jumpToPage(index);
          }
          _currentPage = index;
          _initialize(index);
        });
      }
    });
    if (widget.controller.dramas.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _initialize(_currentPage),
      );
    }
  }

  Future<void> _initialize(int index) async {
    if (_disposed ||
        !widget.controller.isPageVisible.value ||
        index < 0 ||
        index >= widget.controller.dramas.length) {
      return;
    }
    await _playerController.initialize(drama: widget.controller.dramas[index]);
  }

  void _goToPage(int index) {
    if (index < 0 || index >= widget.controller.dramas.length) return;
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _onPageChanged(int index) {
    _currentPage = index;
    widget.controller.onPageChanged(index);
    _initialize(index);
  }

  Future<void> _openFull(MovieDetailEntity drama) async {
    HapticFeedback.lightImpact();
    widget.controller.setPageVisible(false);
    await Get.toNamed(
      Routes.SHORT_DRAMA_EPISODE,
      arguments: ShortDramaPlaybackArgs(drama: drama),
    );
    if (!_disposed) widget.controller.setPageVisible(true);
  }

  Future<void> _share(MovieDetailEntity drama) async {
    final website = app.config?.webside ?? AppConstants.defaultWebsite;
    if (website.trim().isEmpty) {
      ToastUtil.show('暂未开放');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text: '我正在帧盒文音看《${drama.vodName ?? '短剧'}》\n下载与了解帧盒文音：$website',
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _dramaWorker.dispose();
    _pageController.dispose();
    widget.controller.unregisterPlayerController();
    if (Get.isRegistered<ShortDramaPlayerController>(
      tag: 'short_drama_main_player',
    )) {
      Get.delete<ShortDramaPlayerController>(tag: 'short_drama_main_player');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      if (widget.controller.isLoading.value &&
          widget.controller.dramas.isEmpty) {
        return const _StateView(
          title: '正在加载短剧',
          message: '先加载轻量推荐，再按需获取播放详情',
          loading: true,
          cinema: true,
        );
      }
      if (widget.controller.dramas.isEmpty) {
        return _StateView(
          title: '短剧暂时不可用',
          message: widget.controller.error.value.isEmpty
              ? '后台还没有可播放内容'
              : widget.controller.error.value,
          actionLabel: '重新加载',
          onAction: widget.controller.fetchShortDramas,
          cinema: true,
        );
      }
      return PageView.builder(
        controller: _pageController,
        scrollDirection: Axis.vertical,
        itemCount: widget.controller.dramas.length,
        onPageChanged: _onPageChanged,
        itemBuilder: (_, index) {
          final drama = widget.controller.dramas[index];
          return Obx(() {
            if (widget.controller.currentIndex.value != index) {
              return _PosterCard(drama: drama, cinema: true);
            }
            return ShortDramaPlayerWidget(
              drama: drama,
              controller: _playerController,
              isFollowing: widget.controller.followService.isFollowing(drama),
              onFollow: () =>
                  widget.controller.followService.toggleFollow(drama),
              onShare: () => _share(drama),
              onWatchFull: () => _openFull(drama),
              onEpisodeSelected: (episode) async {
                widget.controller.setPageVisible(false);
                await Get.toNamed(
                  Routes.SHORT_DRAMA_EPISODE,
                  arguments: ShortDramaPlaybackArgs(
                    drama: drama,
                    initialEpisodeIndex: episode,
                  ),
                );
                if (!_disposed) widget.controller.setPageVisible(true);
              },
            );
          });
        },
      );
    });
  }
}

class _TheaterPage extends StatefulWidget {
  const _TheaterPage({required this.controller});
  final ShortVideoController controller;

  @override
  State<_TheaterPage> createState() => _TheaterPageState();
}

class _TheaterPageState extends State<_TheaterPage> {
  late final TextEditingController _searchController;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: widget.controller.searchKeyword.value,
    );
  }

  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      widget.controller.search(value);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 64),
        child: Obx(() {
          if (widget.controller.isTheaterLoading.value &&
              widget.controller.theaterDramas.isEmpty) {
            return const _StateView(
              title: '剧场加载中',
              message: '正在整理今日上新和热门题材',
              loading: true,
            );
          }
          if (widget.controller.theaterDramas.isEmpty &&
              widget.controller.theaterError.value.isNotEmpty) {
            return _StateView(
              title: '剧场加载失败',
              message: widget.controller.theaterError.value,
              actionLabel: '重试',
              onAction: () => widget.controller.loadTheater(refresh: true),
            );
          }
          return NotificationListener<ScrollNotification>(
            onNotification: (notification) {
              if (notification.metrics.extentAfter < 500) {
                widget.controller.loadTheater();
              }
              return false;
            },
            child: CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                  sliver: SliverToBoxAdapter(
                    child: TextField(
                      controller: _searchController,
                      onChanged: _onSearchChanged,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: '搜索短剧名称',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: widget.controller.isSearching.value
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                ),
                              )
                            : null,
                        filled: true,
                        fillColor: AppColors.cardBackground,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ),
                if (widget.controller.todayDramas.isNotEmpty) ...[
                  const _SectionTitle(title: '今日上新', subtitle: '24 小时内更新'),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 178,
                      child: ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        scrollDirection: Axis.horizontal,
                        itemCount: widget.controller.todayDramas.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (_, index) => SizedBox(
                          width: 106,
                          child: _PosterCard(
                            drama: widget.controller.todayDramas[index],
                            onTap: () => _openDrama(
                              widget.controller.todayDramas[index],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 18)),
                ],
                const _SectionTitle(title: '短剧剧场', subtitle: '按题材发现好剧'),
                SliverToBoxAdapter(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                    child: Row(
                      children: widget.controller.genres.map((genre) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(genre),
                            selected:
                                widget.controller.selectedGenre.value == genre,
                            onSelected: (_) =>
                                widget.controller.selectGenre(genre),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ),
                if (widget.controller.filteredTheaterDramas.isEmpty)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: _StateView(title: '没有找到短剧', message: '换个关键词或题材试试'),
                  )
                else
                  SliverLayoutBuilder(
                    builder: (context, constraints) {
                      final width = constraints.crossAxisExtent;
                      final columns = width >= 1200
                          ? 6
                          : width >= 720
                          ? 4
                          : 2;
                      final items = widget.controller.filteredTheaterDramas;
                      return SliverPadding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                        sliver: SliverGrid(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                childAspectRatio: 0.64,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 16,
                              ),
                          delegate: SliverChildBuilderDelegate(
                            (_, index) => _PosterCard(
                              drama: items[index],
                              onTap: () => _openDrama(items[index]),
                            ),
                            childCount: items.length,
                          ),
                        ),
                      );
                    },
                  ),
                if (widget.controller.isTheaterLoading.value)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }

  Future<void> _openDrama(MovieDetailEntity rawDrama) async {
    final drama = await widget.controller.preparePlaybackDrama(rawDrama);
    await Get.toNamed(
      Routes.SHORT_DRAMA_EPISODE,
      arguments: ShortDramaPlaybackArgs(
        drama: drama,
        initialEpisodeIndex: app.historyService.resolveHistoryEpisodeIndex(
          drama,
        ),
        initialPosition: drama.historyPosition,
      ),
    );
  }
}

class _FollowingPage extends StatelessWidget {
  const _FollowingPage({required this.controller});
  final ShortVideoController controller;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 64),
        child: Obx(() {
          if (!controller.followService.isLoggedIn) {
            return _StateView(
              title: '登录后开启追剧',
              message: '追剧列表会跟随账号同步，并在多设备间保留',
              actionLabel: '去登录',
              onAction: () async {
                await Get.toNamed(Routes.LOGIN);
                await controller.followService.loadFollows();
              },
            );
          }
          if (controller.followService.isLoading.value) {
            return const _StateView(
              title: '正在同步追剧',
              message: '稍等一下，正在读取你的追剧列表',
              loading: true,
            );
          }
          final follows = controller.followService.follows
              .map((item) => item.drama)
              .toList();
          final watching = controller.continueWatching;
          final completed = controller.completedFollows;
          if (follows.isEmpty && watching.isEmpty) {
            return const _StateView(
              title: '还没有追剧',
              message: '在推荐或剧场点击“追剧”，内容会出现在这里',
            );
          }
          return RefreshIndicator(
            onRefresh: controller.followService.loadFollows,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                if (watching.isNotEmpty)
                  _FollowSection(
                    title: '继续观看',
                    items: watching,
                    controller: controller,
                  ),
                if (follows.isNotEmpty)
                  _FollowSection(
                    title: '追剧中',
                    items: follows
                        .where((item) => !completed.contains(item))
                        .toList(),
                    controller: controller,
                  ),
                if (completed.isNotEmpty)
                  _FollowSection(
                    title: '已看完',
                    items: completed,
                    controller: controller,
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _FollowSection extends StatelessWidget {
  const _FollowSection({
    required this.title,
    required this.items,
    required this.controller,
  });
  final String title;
  final List<MovieDetailEntity> items;
  final ShortVideoController controller;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Text(
            title,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 220,
            childAspectRatio: 0.66,
            crossAxisSpacing: 12,
            mainAxisSpacing: 16,
          ),
          itemCount: items.length,
          itemBuilder: (_, index) => _PosterCard(
            drama: items[index],
            onTap: () async {
              final drama = await controller.preparePlaybackDrama(items[index]);
              await Get.toNamed(
                Routes.SHORT_DRAMA_EPISODE,
                arguments: ShortDramaPlaybackArgs(
                  drama: drama,
                  initialEpisodeIndex: app.historyService
                      .resolveHistoryEpisodeIndex(drama),
                  initialPosition: drama.historyPosition,
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _PosterCard extends StatelessWidget {
  const _PosterCard({required this.drama, this.onTap, this.cinema = false});
  final MovieDetailEntity drama;
  final VoidCallback? onTap;
  final bool cinema;

  @override
  Widget build(BuildContext context) {
    final poster = drama.vodPic ?? '';
    final card = Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.black, AppColors.primary.withValues(alpha: 0.38)],
            ),
          ),
        ),
        if (poster.isNotEmpty)
          Image.network(
            poster,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.transparent,
                Colors.black.withValues(alpha: 0.86),
              ],
            ),
          ),
        ),
        Positioned(
          left: 10,
          right: 10,
          bottom: 9,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                drama.vodName ?? '短剧',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if ((drama.vodRemarks ?? '').isNotEmpty)
                Text(
                  drama.vodRemarks!,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
    if (cinema) return card;
    return Semantics(
      button: true,
      label: '播放${drama.vodName ?? '短剧'}',
      child: Material(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, child: card),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
    sliver: SliverToBoxAdapter(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            title,
            style: TextStyle(
              color: AppColors.textPrimary,
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            subtitle,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class _StateView extends StatelessWidget {
  const _StateView({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.loading = false,
    this.cinema = false,
  });
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool loading;
  final bool cinema;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading)
            LoadingAnimationWidget.flickr(
              leftDotColor: AppColors.primary,
              rightDotColor: cinema ? Colors.white70 : AppColors.textSecondary,
              size: 38,
            )
          else
            Icon(
              Icons.movie_filter_rounded,
              color: cinema ? Colors.white70 : AppColors.primary,
              size: 48,
            ),
          const SizedBox(height: 18),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cinema ? Colors.white : AppColors.textPrimary,
              fontSize: 20,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: cinema ? Colors.white70 : AppColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (actionLabel != null) ...[
            const SizedBox(height: 20),
            FilledButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    ),
  );
}
