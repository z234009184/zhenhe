import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/data/type_model.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/theme/theme_manager.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

import '../../../common/video_card.dart';
import '../controllers/home_controller.dart';

/// 优化的首页推荐页面
///
/// 性能优化特性：
/// - 使用 const 构造函数减少重建
/// - 实现图片预加载和智能缓存
/// - 优化 ListView 性能
/// - 减少不必要的 Widget 重建
class OptimizedHomeRecommendView extends GetView<HomeController> {
  const OptimizedHomeRecommendView({
    super.key,
    this.useCompactVipBanner = false,
  });

  final bool useCompactVipBanner;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        if (!useCompactVipBanner) _buildVipBannerSection(),
        const _SectionHeader(title: '热门剧集', subtitle: '精选口碑内容'),
        _buildHotPlaySection(),
        if (useCompactVipBanner) _buildVipBannerSection(compact: true),
        const _SectionHeader(title: '年度榜单', subtitle: '豆瓣年度盘点'),
        _buildAnnualBannerSection(),
        _buildDiscoverSection(),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
      ],
    );
  }

  /// 构建 VIP 推广横幅（非 VIP 用户可见，可滚动）
  Widget _buildVipBannerSection({bool compact = false}) {
    return SliverToBoxAdapter(
      child: Obx(() {
        final vipService = Get.find<VipService>();
        if (!vipService.showVipPromotion) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () {
                HapticFeedback.lightImpact();
                Get.toNamed(Routes.VIP);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFFFD700).withValues(alpha: 0.15),
                      const Color(0xFFFFA500).withValues(alpha: 0.08),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFFFA500).withValues(alpha: 0.2),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: compact ? 28 : 30,
                      height: compact ? 28 : 30,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFFFFD700),
                            Color(0xFFFFA500),
                            Color(0xFFFF8C00),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.workspace_premium_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: compact
                          ? Text(
                              '解锁 VIP 专属体验',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyle.bodyMedium.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            )
                          : Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'VIP 体验更省心',
                                  style: AppTextStyle.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '智能选源、音乐模式、工具箱等体验优化',
                                  style: AppTextStyle.bodySmall.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFFFFA500)],
                        ),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        compact ? '查看' : '开通',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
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

  /// 构建年度榜单 Banner 区域
  Widget _buildAnnualBannerSection() {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: 82,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          itemCount: _annualBannerItems.length,
          itemBuilder: (context, index) {
            final item = _annualBannerItems[index];
            return Padding(
              padding: EdgeInsets.only(
                right: index < _annualBannerItems.length - 1 ? 10 : 0,
              ),
              child: _AnnualBannerCard(item: item, isFeatured: index == 0),
            );
          },
        ),
      ),
    );
  }

  /// 年度榜单数据
  List<_AnnualBannerItem> get _annualBannerItems => [
    _AnnualBannerItem(year: 2025, colorIndex: 0),
    _AnnualBannerItem(year: 2024, colorIndex: 1),
    _AnnualBannerItem(year: 2023, colorIndex: 2),
    _AnnualBannerItem(year: 2022, colorIndex: 3),
    _AnnualBannerItem(year: 2021, colorIndex: 4),
    _AnnualBannerItem(year: 2020, colorIndex: 5),
    _AnnualBannerItem(year: 2019, colorIndex: 6),
    _AnnualBannerItem(year: 2018, colorIndex: 7),
    _AnnualBannerItem(year: 2017, colorIndex: 8),
  ];

  /// 构建热门播放区域
  Widget _buildHotPlaySection() {
    return SliverSafeArea(
      top: false,
      bottom: false,
      left: false,
      right: false,
      sliver: SliverToBoxAdapter(
        child: SizedBox(
          height: 270,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            itemExtent: 250,
            itemCount: controller.hotList.length,
            scrollCacheExtent: const ScrollCacheExtent.pixels(500),
            itemBuilder: (context, index) {
              final typeModel = controller.hotList[index];
              return _HotItemWidget(
                typeModel: typeModel,
                controller: controller,
              );
            },
          ),
        ),
      ),
    );
  }

  /// 构建发现区域
  Widget _buildDiscoverSection() {
    return SliverSafeArea(
      top: false,
      bottom: true,
      left: false,
      right: false,
      sliver: SliverFixedExtentList(
        itemExtent: 230,
        delegate: SliverChildBuilderDelegate((BuildContext context, int index) {
          final typeModel = controller.discoverList[index];
          return _DiscoverItemWidget(
            typeModel: typeModel,
            controller: controller,
          );
        }, childCount: controller.discoverList.length),
      ),
    );
  }
}

/// 优化的热门项目组件
class _HotItemWidget extends StatefulWidget {
  final TypeModel typeModel;
  final HomeController controller;

  const _HotItemWidget({required this.typeModel, required this.controller});

  @override
  State<_HotItemWidget> createState() => _HotItemWidgetState();
}

class _HotItemWidgetState extends State<_HotItemWidget> {
  List<MovieInfoEntity>? _movieList;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({int retryCount = 0}) async {
    if (widget.typeModel.movieList.isNotEmpty) {
      setState(() {
        _movieList = widget.typeModel.movieList;
        _isLoading = false;
      });
      return;
    }

    try {
      final data = await widget.controller.loadTypeList(
        'tv',
        widget.typeModel.typeName,
        limit: 3,
      );

      if (mounted) {
        // 数据为空且未达到最大重试次数时，延迟重试
        if (data.isEmpty && retryCount < 2) {
          await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
          if (mounted) return _loadData(retryCount: retryCount + 1);
          return;
        }
        setState(() {
          _movieList = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && retryCount < 2) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        if (mounted) return _loadData(retryCount: retryCount + 1);
        return;
      }
      if (mounted) {
        setState(() {
          _movieList = [];
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const _HotItemShimmer();
    }

    if (_movieList == null || _movieList!.isEmpty) {
      return const SizedBox.shrink();
    }

    return _HotItemContent(
      typeModel: widget.typeModel,
      movieList: _movieList!,
      controller: widget.controller,
    );
  }
}

/// 热门项目内容组件
class _HotItemContent extends StatelessWidget {
  final TypeModel typeModel;
  final List<MovieInfoEntity> movieList;
  final HomeController controller;

  const _HotItemContent({
    required this.typeModel,
    required this.movieList,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      child: ClipRRect(
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (movieList.isNotEmpty)
              CachedNetworkImageWidget(
                movieList.first.cover,
                fit: BoxFit.cover,
              ),
            const _GradientOverlay(),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(typeModel.typeName, style: AppTextStyle.xiBodyLarge),
                  const SizedBox(height: 10),
                  Expanded(
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: movieList.length > 3 ? 3 : movieList.length,
                      itemExtent: 68,
                      physics: const NeverScrollableScrollPhysics(),
                      itemBuilder: (context, index) {
                        return _HotItemMovieCard(
                          movie: movieList[index],
                          controller: controller,
                        );
                      },
                    ),
                  ),
                  _MoreButton(
                    onTap: () =>
                        controller.onJumpHomeMore('tv', typeModel.typeName),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 热门项目电影卡片
class _HotItemMovieCard extends StatelessWidget {
  final MovieInfoEntity movie;
  final HomeController controller;

  const _HotItemMovieCard({required this.movie, required this.controller});

  @override
  Widget build(BuildContext context) {
    return FocusableActionDetector(
      autofocus: true,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => controller.onJumpSearch(movie.title),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.all(Radius.circular(3)),
                child: CachedNetworkImageWidget(
                  movie.cover,
                  width: 45,
                  height: 60,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Text(
                      movie.title,
                      softWrap: true,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyle.bodyMedium,
                    ),
                    _RatingWidget(rate: movie.rate),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 评分组件
class _RatingWidget extends StatelessWidget {
  final String? rate;

  const _RatingWidget({this.rate});

  @override
  Widget build(BuildContext context) {
    final rating = (double.tryParse(rate ?? '0') ?? 10) * 0.5;

    return Row(
      children: [
        RatingBarIndicator(
          rating: rating,
          itemBuilder: (context, i) =>
              Icon(Icons.star, color: AppColors.warning),
          itemCount: 5,
          itemSize: 11.0,
          direction: Axis.horizontal,
        ),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            rate ?? '--',
            style: AppTextStyle.labelSmall,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// 更多按钮
class _MoreButton extends StatelessWidget {
  final VoidCallback onTap;

  const _MoreButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        alignment: Alignment.center,
        child: Text(
          '查看更多',
          style: AppTextStyle.bodySmall.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// 渐变遮罩
class _GradientOverlay extends StatelessWidget {
  const _GradientOverlay();

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: AppColors.maskGradient,
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeader({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              title,
              style: AppTextStyle.xiHeadlineSmall.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 热门项目骨架屏
class _HotItemShimmer extends StatelessWidget {
  const _HotItemShimmer();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.cardBackground,
      highlightColor: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(4)),
          child: Stack(
            fit: StackFit.expand,
            children: [
              Padding(
                padding: const EdgeInsets.all(10.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      height: 20,
                      color: AppColors.primary,
                    ),
                    const SizedBox(height: 10),
                    Expanded(
                      child: ListView.builder(
                        itemCount: 3,
                        itemExtent: 65,
                        physics: const NeverScrollableScrollPhysics(),
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                ClipRRect(
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(3),
                                  ),
                                  child: Container(
                                    width: 45,
                                    height: double.infinity,
                                    color: AppColors.primary,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 80,
                                        height: 15,
                                        color: AppColors.primary,
                                      ),
                                      const SizedBox(height: 10),
                                      Container(
                                        width: 60,
                                        height: 15,
                                        color: AppColors.primary,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      alignment: Alignment.center,
                      height: 20,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 优化的发现项目组件
class _DiscoverItemWidget extends StatefulWidget {
  final TypeModel typeModel;
  final HomeController controller;

  const _DiscoverItemWidget({
    required this.typeModel,
    required this.controller,
  });

  @override
  State<_DiscoverItemWidget> createState() => _DiscoverItemWidgetState();
}

class _DiscoverItemWidgetState extends State<_DiscoverItemWidget> {
  List<MovieInfoEntity>? _movieList;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData({int retryCount = 0}) async {
    if (widget.typeModel.movieList.isNotEmpty) {
      setState(() {
        _movieList = widget.typeModel.movieList;
        _isLoading = false;
      });
      return;
    }

    try {
      final data = await widget.controller.loadTypeList(
        'movie',
        widget.typeModel.typeName,
        limit: 15,
      );

      if (mounted) {
        // 数据为空且未达到最大重试次数时，延迟重试
        if (data.isEmpty && retryCount < 2) {
          await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
          if (mounted) return _loadData(retryCount: retryCount + 1);
          return;
        }
        setState(() {
          _movieList = data;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted && retryCount < 2) {
        await Future.delayed(Duration(seconds: 2 * (retryCount + 1)));
        if (mounted) return _loadData(retryCount: retryCount + 1);
        return;
      }
      if (mounted) {
        setState(() {
          _movieList = [];
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const _DiscoverItemShimmer();
    }

    if (_movieList == null || _movieList!.isEmpty) {
      return const SizedBox.shrink();
    }

    return _DiscoverItemContent(
      typeModel: widget.typeModel,
      movieList: _movieList!,
      controller: widget.controller,
    );
  }
}

/// 发现项目内容组件
class _DiscoverItemContent extends StatelessWidget {
  final TypeModel typeModel;
  final List<MovieInfoEntity> movieList;
  final HomeController controller;

  const _DiscoverItemContent({
    required this.typeModel,
    required this.movieList,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
      ),
      margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      padding: const EdgeInsets.all(10),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  typeModel.typeName,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyle.xiBodyLarge,
                ),
              ),
              GestureDetector(
                onTap: () {
                  controller.onJumpHomeMore('movie', typeModel.typeName);
                },
                child: Text('更多', style: AppTextStyle.bodySmall),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                color: AppColors.white,
                size: 12,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Expanded(
            child: ListView.builder(
              itemBuilder: (ctx, index) {
                final movie = movieList[index];
                return GestureDetector(
                  onTap: () {},
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: AspectRatio(
                      aspectRatio: 250 / 400,
                      child: VideoCard(
                        imgUrl: movie.cover,
                        updateText: '评分:${movie.rate ?? '-'}',
                        title: movie.title,
                      ),
                    ),
                  ),
                );
              },
              itemCount: movieList.length,
              scrollDirection: Axis.horizontal,
            ),
          ),
        ],
      ),
    );
  }
}

/// 发现项目骨架屏
class _DiscoverItemShimmer extends StatelessWidget {
  const _DiscoverItemShimmer();

  @override
  Widget build(BuildContext context) {
    return Shimmer.fromColors(
      baseColor: AppColors.cardBackground,
      highlightColor: AppColors.textTertiary,
      child: Container(
        decoration: const BoxDecoration(
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
        margin: const EdgeInsets.fromLTRB(10, 10, 10, 0),
        padding: const EdgeInsets.all(10),
        child: Column(
          children: [
            Row(
              children: [
                Container(width: 60, height: 20, color: AppColors.primary),
                const Spacer(),
                Container(width: 40, height: 20, color: AppColors.primary),
              ],
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                itemBuilder: (ctx, index) {
                  return AspectRatio(
                    aspectRatio: 250 / 400,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: const BorderRadius.all(
                          Radius.circular(8),
                        ),
                      ),
                    ),
                  );
                },
                separatorBuilder: (ctx, index) => const SizedBox(width: 10),
                itemCount: 20,
                scrollDirection: Axis.horizontal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 年度榜单数据模型
class _AnnualBannerItem {
  final int year;
  final int colorIndex;

  const _AnnualBannerItem({required this.year, required this.colorIndex});

  /// 获取跳转 URL
  String get url =>
      'https://movie.douban.com/annual/$year/?fullscreen=1&dt_from=movie_navigation';

  /// 获取显示标题
  String get title => '$year 年度电影榜单';
}

/// 年度榜单卡片组件
class _AnnualBannerCard extends StatefulWidget {
  final _AnnualBannerItem item;
  final bool isFeatured;

  const _AnnualBannerCard({required this.item, required this.isFeatured});

  @override
  State<_AnnualBannerCard> createState() => _AnnualBannerCardState();
}

class _AnnualBannerCardState extends State<_AnnualBannerCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  /// 获取年度配色（支持明暗主题）
  List<Color> _getGradientColors() {
    final isDark = ThemeManager.currentBrightness.value == Brightness.dark;

    // 9种不同的年度配色方案 - 暗色模式更深沉，亮色模式更柔和
    final colorSchemes = [
      // 2025 - 金色
      isDark
          ? [const Color(0xFF3D2E0A), const Color(0xFF4A3810)]
          : [const Color(0xFFF5E6C8), const Color(0xFFE8D5A8)],
      // 2024 - 紫色
      isDark
          ? [const Color(0xFF2D1B4E), const Color(0xFF1F1535)]
          : [const Color(0xFFE8DEF8), const Color(0xFFD0BCFF)],
      // 2023 - 蓝色
      isDark
          ? [const Color(0xFF1A2744), const Color(0xFF0F1A2E)]
          : [const Color(0xFFD6E4FF), const Color(0xFFB8CFFF)],
      // 2022 - 青色
      isDark
          ? [const Color(0xFF0A2E33), const Color(0xFF062228)]
          : [const Color(0xFFCCF4F8), const Color(0xFFADE8F0)],
      // 2021 - 绿色
      isDark
          ? [const Color(0xFF0F2A1A), const Color(0xFF081F12)]
          : [const Color(0xFFD4F2DC), const Color(0xFFB8E8C4)],
      // 2020 - 橙色
      isDark
          ? [const Color(0xFF3A2010), const Color(0xFF2E1A0C)]
          : [const Color(0xFFFEE8D6), const Color(0xFFFDD8BB)],
      // 2019 - 粉色
      isDark
          ? [const Color(0xFF3A1A28), const Color(0xFF2E1420)]
          : [const Color(0xFFFDE7F0), const Color(0xFFFBD0E0)],
      // 2018 - 靛蓝
      isDark
          ? [const Color(0xFF1A1A3A), const Color(0xFF12122A)]
          : [const Color(0xFFE0E0F8), const Color(0xFFC8C8F0)],
      // 2017 - 棕色
      isDark
          ? [const Color(0xFF2E2015), const Color(0xFF251A10)]
          : [const Color(0xFFF0E4D8), const Color(0xFFE8D8C8)],
    ];

    return colorSchemes[widget.item.colorIndex % colorSchemes.length];
  }

  void _onTapDown(TapDownDetails details) {
    if (MediaQuery.disableAnimationsOf(context)) return;
    _animationController.forward();
  }

  void _onTapUp(TapUpDetails details) {
    _animationController.reverse();
  }

  void _onTapCancel() {
    _animationController.reverse();
  }

  void _onTap() {
    HapticFeedback.lightImpact();
    // 跳转到网页
    Get.toNamed(Routes.WEBPAGE, arguments: widget.item.url);
  }

  @override
  Widget build(BuildContext context) {
    final gradientColors = _getGradientColors();
    final isDark = ThemeManager.currentBrightness.value == Brightness.dark;

    // 根据主题模式设置文字颜色
    final textColor = isDark ? Colors.white : Colors.black87;
    final subTextColor = isDark ? Colors.white70 : Colors.black54;
    final decorColor = isDark
        ? Colors.white.withValues(alpha: 0.1)
        : Colors.black.withValues(alpha: 0.05);

    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) {
        return Transform.scale(scale: _scaleAnimation.value, child: child);
      },
      child: Semantics(
        button: true,
        label: widget.item.title,
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: _onTap,
          child: Container(
            width: widget.isFeatured ? 300 : 154,
            height: 82,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: gradientColors,
              ),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: decorColor),
            ),
            child: Stack(
              children: [
                // 装饰元素
                Positioned(
                  right: -20,
                  top: -20,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: decorColor,
                    ),
                  ),
                ),
                Positioned(
                  right: 20,
                  bottom: -30,
                  child: Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: decorColor,
                    ),
                  ),
                ),
                // 主要内容
                Padding(
                  padding: EdgeInsets.all(widget.isFeatured ? 16 : 12),
                  child: Row(
                    children: [
                      // 年份
                      Text(
                        widget.item.year.toString(),
                        style: TextStyle(
                          fontSize: widget.isFeatured ? 36 : 28,
                          fontWeight: FontWeight.bold,
                          color: textColor,
                          height: 1,
                        ),
                      ),
                      SizedBox(width: widget.isFeatured ? 12 : 8),
                      // 文字内容
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              widget.isFeatured ? '年度电影榜单' : '年度榜单',
                              style: TextStyle(
                                fontSize: widget.isFeatured ? 18 : 13,
                                fontWeight: FontWeight.w600,
                                color: textColor,
                              ),
                            ),
                            if (widget.isFeatured) ...[
                              const SizedBox(height: 4),
                              Text(
                                '豆瓣年度盘点',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: subTextColor,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      // 箭头图标
                      if (widget.isFeatured)
                        Icon(
                          Icons.arrow_forward_ios,
                          color: subTextColor,
                          size: 16,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
