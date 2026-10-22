import 'package:zhenhe/app/data/movie_info_entity.dart';
import 'package:zhenhe/app/modules/home/controllers/home_category_controller.dart';
import 'package:zhenhe/app/common/empty_widget.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/modules/home/home_ui_policy.dart';
import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import 'package:get/get.dart';

import '../../../common/video_card.dart';

class HomeCategoryView extends GetView<HomeCategoryController> {
  HomeCategoryView(this.typeName, {super.key});

  final String typeName;

  @override
  late final HomeCategoryController controller = Get.put(
    HomeCategoryController(typeName),
    tag: typeName,
  );

  @override
  Widget build(BuildContext context) {
    return OrientationBuilder(
      builder: (context, orientation) {
        final count = HomeUiPolicy.categoryColumnCount(Get.width);
        return controller.obx(
          (state) {
            List<MovieInfoEntity> dataList = state ?? [];
            return _buildGridView(context, dataList, count);
          },
          onLoading: _buildLoadingState(count),
          onError: (err) => _buildErrorState(),
          onEmpty: _buildEmptyState(),
        );
      },
    );
  }

  /// 构建网格视图
  Widget _buildGridView(
    BuildContext context,
    List<MovieInfoEntity> dataList,
    int count,
  ) {
    return CustomScrollView(
      controller: controller.scroll,
      slivers: [
        // 顶部间距
        SliverToBoxAdapter(child: SizedBox(height: 16)),

        // 网格内容
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverGrid(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              mainAxisSpacing: 16,
              crossAxisSpacing: 12,
              crossAxisCount: count,
              childAspectRatio: 0.62, // 优化比例
            ),
            delegate: SliverChildBuilderDelegate((context, index) {
              return _buildMovieCard(context, dataList[index], index);
            }, childCount: dataList.length),
          ),
        ),

        // 底部间距
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.of(context).padding.bottom + 16),
        ),
      ],
    );
  }

  /// 构建影视卡片
  Widget _buildMovieCard(
    BuildContext context,
    MovieInfoEntity movie,
    int index,
  ) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      duration: reduceMotion
          ? Duration.zero
          : Duration(milliseconds: 300 + (index % 6) * 50),
      tween: Tween(begin: 0.0, end: 1.0),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: VideoCard(
              imgUrl: movie.cover,
              updateText: movie.rate != null ? '评分: ${movie.rate}' : '',
              title: movie.title,
            ),
          ),
        );
      },
    );
  }

  /// 构建加载状态
  Widget _buildLoadingState(int count) {
    return Shimmer.fromColors(
      baseColor: AppColors.cardBackground,
      highlightColor: AppColors.surface,
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          mainAxisSpacing: 16,
          crossAxisSpacing: 12,
          crossAxisCount: count,
          childAspectRatio: 0.62,
        ),
        itemCount: count * 2,
        itemBuilder: (context, index) {
          return Column(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.cardBackground,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                height: 14,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  borderRadius: BorderRadius.circular(7),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 构建错误状态
  Widget _buildErrorState() {
    return Container(
      color: AppColors.background,
      child: EmptyWidget(
        icon: Icons.cloud_off_rounded,
        title: '加载失败',
        message: '请检查网络后轻触重试',
        onPressed: controller.requestData,
      ),
    );
  }

  /// 构建空状态
  Widget _buildEmptyState() {
    return Container(
      color: AppColors.background,
      child: EmptyWidget(
        icon: Icons.movie_filter_outlined,
        title: '暂时没有内容',
        message: '稍后再来看看，或轻触刷新',
        onPressed: controller.requestData,
      ),
    );
  }
}
