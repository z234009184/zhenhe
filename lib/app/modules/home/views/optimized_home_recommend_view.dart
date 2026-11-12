import 'dart:math' as math;
import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/data/type_model.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/design/tokens/zh_colors.dart';
import 'package:zhenhe/app/routes/app_pages.dart';
import 'package:zhenhe/app/services/vip_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:shimmer/shimmer.dart';

import '../../../common/video_card.dart';
import '../../../design/components/zh_button.dart';
import '../../../design/tokens/zh_metrics.dart';
import '../../../design/tokens/zh_typography.dart';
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
        if (!useCompactVipBanner) _buildVipBannerSection(context),
        const _SectionHeader(
          title: '热门剧集',
          subtitle: '精选口碑内容',
          icon: Icons.local_fire_department_rounded,
        ),
        _buildHotPlaySection(context),
        if (useCompactVipBanner) _buildVipBannerSection(context, compact: true),
        const _SectionHeader(
          title: '年度榜单',
          subtitle: '豆瓣年度盘点',
          icon: Icons.auto_awesome_rounded,
          annual: true,
        ),
        _buildAnnualBannerSection(context),
        _buildDiscoverSection(context),
        const SliverToBoxAdapter(child: SizedBox(height: 10)),
      ],
    );
  }

  /// 构建 VIP 推广横幅（非 VIP 用户可见，可滚动）
  Widget _buildVipBannerSection(BuildContext context, {bool compact = false}) {
    final c = ZhColors.of(context);
    return SliverToBoxAdapter(
      child: Obx(() {
        final vipService = Get.find<VipService>();
        if (!vipService.showVipPromotion) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            ZhSpace.lg,
            ZhSpace.md,
            ZhSpace.lg,
            0,
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
              onTap: () {
                HapticFeedback.lightImpact();
                Get.toNamed(Routes.VIP);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: ZhSpace.md,
                  vertical: ZhSpace.md,
                ),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    c.coin.withValues(alpha: 0.08),
                    c.surface,
                  ),
                  borderRadius: BorderRadius.circular(ZhRadius.sheet),
                  border: Border.all(color: c.coin.withValues(alpha: 0.22)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: ZhSize.minTap,
                      height: ZhSize.minTap,
                      decoration: BoxDecoration(
                        color: c.coin.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(ZhRadius.card),
                      ),
                      child: Icon(
                        Icons.workspace_premium_rounded,
                        color: c.coin,
                        size: ZhSpace.xl,
                      ),
                    ),
                    const SizedBox(width: ZhSpace.md),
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
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyle.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '智能选源 · 音乐 · 专属工具',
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
                    Icon(
                      Icons.chevron_right_rounded,
                      color: c.coin,
                      size: ZhSpace.xl,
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
  Widget _buildAnnualBannerSection(BuildContext context) {
    return SliverToBoxAdapter(
      child: SizedBox(
        height: _HomeLayout.annualHeight(context),
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
          itemCount: _annualBannerItems.length,
          itemBuilder: (context, index) {
            final item = _annualBannerItems[index];
            return Padding(
              padding: EdgeInsets.only(
                right: index < _annualBannerItems.length - 1 ? ZhSpace.md : 0,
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
  Widget _buildHotPlaySection(BuildContext context) {
    return SliverSafeArea(
      top: false,
      bottom: false,
      left: false,
      right: false,
      sliver: SliverToBoxAdapter(
        child: SizedBox(
          height: _HomeLayout.hotHeight(context),
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: ZhSpace.lg),
            itemExtent: math.min(
              MediaQuery.sizeOf(context).width - ZhSpace.xxl,
              ZhSize.featureArt * 4,
            ),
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
  Widget _buildDiscoverSection(BuildContext context) {
    return SliverSafeArea(
      top: false,
      bottom: true,
      left: false,
      right: false,
      sliver: SliverFixedExtentList(
        itemExtent:
            ZhSize.featureArt * 2 +
            ZhSize.minTap +
            ZhSpace.xxl +
            MediaQuery.textScalerOf(context).scale(24),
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
    final c = ZhColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: ZhSpace.md),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(ZhRadius.hero),
        child: Stack(
          fit: StackFit.expand,
          children: [
            CachedNetworkImageWidget(movieList.first.cover, fit: BoxFit.cover),
            const _GradientOverlay(),
            Padding(
              padding: const EdgeInsets.all(ZhSpace.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: ZhSpace.md,
                      vertical: ZhSpace.sm,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(ZhRadius.card),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.movie_filter_rounded,
                          color: ZhColors.dark.brand,
                          size: ZhSpace.lg,
                        ),
                        const SizedBox(width: ZhSpace.sm),
                        Expanded(
                          child: Text(
                            typeModel.typeName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: ZhTypography.headline(ZhColors.dark),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: ZhSpace.sm),
                  Expanded(
                    child: ListView.builder(
                      padding: EdgeInsets.zero,
                      itemCount: math.min(movieList.length, 3),
                      itemExtent: _HomeLayout.hotRowHeight(context),
                      physics: const NeverScrollableScrollPhysics(),
                      itemBuilder: (context, index) => _HotItemMovieCard(
                        movie: movieList[index],
                        controller: controller,
                      ),
                    ),
                  ),
                  Material(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(ZhRadius.card),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(ZhRadius.card),
                      onTap: () =>
                          controller.onJumpHomeMore('tv', typeModel.typeName),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: ZhSize.minTap,
                        ),
                        child: Center(
                          child: Text(
                            '查看更多',
                            style: ZhTypography.callout(
                              c,
                            ).copyWith(color: c.brand),
                          ),
                        ),
                      ),
                    ),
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

/// 条目使用透明底面，海报遮罩上的文字统一使用亮色令牌。
class _HotItemMovieCard extends StatelessWidget {
  final MovieInfoEntity movie;
  final HomeController controller;
  const _HotItemMovieCard({required this.movie, required this.controller});

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.dark;
    return Padding(
      padding: const EdgeInsets.only(bottom: ZhSpace.sm),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(ZhRadius.card),
        child: InkWell(
          onTap: () => controller.onJumpSearch(movie.title),
          borderRadius: BorderRadius.circular(ZhRadius.card),
          child: Padding(
            padding: const EdgeInsets.all(ZhSpace.sm),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(ZhRadius.poster),
                  child: CachedNetworkImageWidget(
                    movie.cover,
                    width: ZhSize.minTap,
                    height: ZhSize.navBar,
                  ),
                ),
                const SizedBox(width: ZhSpace.md),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        movie.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.body(
                          c,
                        ).copyWith(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: ZhSpace.xs),
                      Row(
                        children: [
                          Icon(
                            Icons.star_rounded,
                            color: c.amber,
                            size: ZhSpace.lg,
                          ),
                          const SizedBox(width: ZhSpace.xs),
                          Expanded(
                            child: Text(
                              movie.rate ?? '--',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: ZhTypography.caption(
                                c,
                              ).copyWith(color: c.amber),
                            ),
                          ),
                        ],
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
            // 顶部和中部也承载片名与评分，保留基础遮罩以压暗高亮海报。
            colors: [
              ZhColors.of(context).scrim.withValues(alpha: 0.55),
              ZhColors.of(context).scrim.withValues(alpha: 0.68),
              ZhColors.of(context).scrim.withValues(alpha: 0.82),
            ],
            stops: const [0, 0.5, 1],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool annual;
  const _SectionHeader({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.annual = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = ZhColors.of(context);
    final accent = annual ? c.violet : c.brand;
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          ZhSpace.lg,
          ZhSpace.xl,
          ZhSpace.lg,
          ZhSpace.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(ZhSpace.sm),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(ZhRadius.card),
              ),
              child: Icon(icon, color: accent, size: ZhSpace.xl),
            ),
            const SizedBox(width: ZhSpace.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: ZhTypography.title(c)),
                  ),
                  Text(subtitle, style: ZhTypography.caption(c)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

abstract final class _HomeLayout {
  static double hotRowHeight(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return math.max(
      ZhSize.navBar + ZhSpace.xl,
      scaler.scale(15) * 1.5 + scaler.scale(12) * 1.5 + ZhSpace.xl + ZhSpace.xs,
    );
  }

  static double hotHeight(BuildContext context) =>
      hotRowHeight(context) * 3 +
      MediaQuery.textScalerOf(context).scale(17) * 1.3 +
      ZhSpace.lg +
      ZhSize.minTap +
      ZhSpace.xxl;

  static double annualHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(28) * 1.3 +
      MediaQuery.textScalerOf(context).scale(13) * 1.5 +
      ZhSpace.xxl +
      ZhSpace.md;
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
    final c = ZhColors.of(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(ZhRadius.sheet),
        border: Border.all(color: c.divider),
      ),
      margin: const EdgeInsets.fromLTRB(ZhSpace.lg, ZhSpace.lg, ZhSpace.lg, 0),
      padding: const EdgeInsets.all(ZhSpace.md),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                Icons.local_movies_outlined,
                color: c.blue,
                size: ZhSpace.lg,
              ),
              const SizedBox(width: ZhSpace.sm),
              Expanded(
                child: Text(
                  typeModel.typeName,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: ZhTypography.headline(c),
                ),
              ),
              ZhButton(
                label: '更多',
                variant: ZhButtonVariant.text,
                onPressed: () {
                  controller.onJumpHomeMore('movie', typeModel.typeName);
                },
              ),
            ],
          ),
          const SizedBox(height: ZhSpace.sm),
          Expanded(
            child: ListView.builder(
              itemBuilder: (ctx, index) {
                final movie = movieList[index];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ZhSpace.xs),
                  child: AspectRatio(
                    aspectRatio: 250 / 400,
                    child: VideoCard(
                      imgUrl: movie.cover,
                      updateText: '评分:${movie.rate ?? '-'}',
                      title: movie.title,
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
    final c = ZhColors.of(context);
    final accents = [c.violet, c.blue, c.teal, c.coral, c.amber];
    final accent = accents[widget.item.colorIndex % accents.length];
    return AnimatedBuilder(
      animation: _scaleAnimation,
      builder: (context, child) =>
          Transform.scale(scale: _scaleAnimation.value, child: child),
      child: Semantics(
        button: true,
        label: widget.item.title,
        child: GestureDetector(
          onTapDown: _onTapDown,
          onTapUp: _onTapUp,
          onTapCancel: _onTapCancel,
          onTap: _onTap,
          child: Container(
            width: widget.isFeatured
                ? ZhSize.featureArt * 3 + ZhSpace.lg
                : ZhSize.featureArt * 2 + ZhSpace.xxl,
            padding: const EdgeInsets.all(ZhSpace.lg),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color.alphaBlend(accent.withValues(alpha: 0.18), c.surface),
                  c.surface,
                ],
              ),
              borderRadius: BorderRadius.circular(ZhRadius.sheet),
              border: Border.all(color: accent.withValues(alpha: 0.22)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${widget.item.year}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ZhTypography.display(c).copyWith(color: accent),
                      ),
                    ),
                    Icon(
                      Icons.north_east_rounded,
                      color: accent,
                      size: ZhSpace.lg,
                    ),
                  ],
                ),
                const SizedBox(height: ZhSpace.sm),
                Text(
                  widget.isFeatured ? '年度电影榜单' : '年度榜单',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ZhTypography.callout(c),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
