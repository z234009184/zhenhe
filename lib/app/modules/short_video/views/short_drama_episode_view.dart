import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/app_constants.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_episode_controller.dart';
import 'package:zhenhe/app/modules/short_video/controllers/short_drama_player_controller.dart';
import 'package:zhenhe/app/modules/short_video/views/short_drama_player_widget.dart';
import 'package:zhenhe/app/services/short_drama_follow_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';
import 'package:share_plus/share_plus.dart';

class ShortDramaEpisodeView extends GetView<ShortDramaEpisodeController> {
  const ShortDramaEpisodeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Obx(
        () => controller.episodes.isEmpty
            ? _EpisodeEmptyState(title: controller.drama.vodName ?? '短剧')
            : _EpisodePageView(controller: controller),
      ),
    );
  }
}

class _EpisodePageView extends StatefulWidget {
  const _EpisodePageView({required this.controller});
  final ShortDramaEpisodeController controller;

  @override
  State<_EpisodePageView> createState() => _EpisodePageViewState();
}

class _EpisodePageViewState extends State<_EpisodePageView> {
  late final PageController _pageController;
  late final ShortDramaPlayerController _playerController;
  late final ShortDramaFollowService _followService;
  int _currentPage = 0;
  bool _disposed = false;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.controller.currentIndex.value;
    _pageController = PageController(initialPage: _currentPage);
    _followService = Get.find<ShortDramaFollowService>();
    _playerController = Get.put(
      ShortDramaPlayerController(),
      tag: 'short_drama_episode_player',
    );
    _playerController.isPageVisible = () => !_disposed;
    _playerController.onVideoFinished = () {
      if (_disposed || !app.isAutoPlayNext.value) return;
      _goToEpisode(_currentPage + 1);
    };
    _initializeVideo(_currentPage, seekToStart: true);
    _followService.loadFollows();
  }

  Future<void> _initializeVideo(int index, {bool seekToStart = false}) async {
    if (_disposed || index < 0 || index >= widget.controller.episodes.length) {
      return;
    }
    await _playerController.initialize(
      drama: widget.controller.drama,
      episodeIndex: index,
    );
    if (!_disposed && seekToStart && widget.controller.startPosition > 0) {
      await _playerController.seekTo(
        Duration(seconds: widget.controller.startPosition),
      );
    }
  }

  void _onPageChanged(int index) {
    _currentPage = index;
    widget.controller.onPageChanged(index);
    _initializeVideo(index);
  }

  void _goToEpisode(int index) {
    if (index < 0 || index >= widget.controller.episodes.length) return;
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _share() async {
    final website = app.config?.webside ?? AppConstants.defaultWebsite;
    if (website.trim().isEmpty) {
      ToastUtil.show('暂未开放');
      return;
    }
    await SharePlus.instance.share(
      ShareParams(
        text:
            '我正在帧盒文音看《${widget.controller.drama.vodName ?? '短剧'}》\n下载与了解帧盒文音：$website',
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _pageController.dispose();
    if (Get.isRegistered<ShortDramaPlayerController>(
      tag: 'short_drama_episode_player',
    )) {
      Get.delete<ShortDramaPlayerController>(tag: 'short_drama_episode_player');
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PageView.builder(
      controller: _pageController,
      scrollDirection: Axis.vertical,
      itemCount: widget.controller.episodes.length,
      onPageChanged: _onPageChanged,
      itemBuilder: (_, index) => Obx(() {
        final isCurrent = widget.controller.currentIndex.value == index;
        if (!isCurrent) {
          return _EpisodePosterPlaceholder(
            poster: widget.controller.drama.vodPic ?? '',
          );
        }
        return ShortDramaPlayerWidget(
          drama: widget.controller.drama,
          controller: _playerController,
          showBackButton: true,
          onBack: Get.back,
          isFollowing: _followService.isFollowing(widget.controller.drama),
          onFollow: () => _followService.toggleFollow(widget.controller.drama),
          onShare: _share,
          onEpisodeSelected: _goToEpisode,
        );
      }),
    );
  }
}

class _EpisodePosterPlaceholder extends StatelessWidget {
  const _EpisodePosterPlaceholder({required this.poster});
  final String poster;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Colors.black,
    child: Stack(
      fit: StackFit.expand,
      children: [
        if (poster.isNotEmpty)
          Opacity(
            opacity: 0.35,
            child: Image.network(
              poster,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          ),
        Center(
          child: LoadingAnimationWidget.flickr(
            leftDotColor: AppColors.primary,
            rightDotColor: Colors.white70,
            size: 36,
          ),
        ),
      ],
    ),
  );
}

class _EpisodeEmptyState extends StatelessWidget {
  const _EpisodeEmptyState({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.playlist_remove_rounded,
              color: AppColors.primary,
              size: 52,
            ),
            const SizedBox(height: 16),
            const Text(
              '暂无可播放剧集',
              style: TextStyle(color: Colors.white, fontSize: 20),
            ),
            const SizedBox(height: 8),
            Text(
              '$title 暂时没有有效剧集。',
              style: const TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 20),
            FilledButton(onPressed: Get.back, child: const Text('返回')),
          ],
        ),
      ),
    ),
  );
}
