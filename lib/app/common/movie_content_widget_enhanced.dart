import 'package:zhenhe/app/common/douban_id_mixin.dart';
import 'package:zhenhe/app/common/widgets/celebrity_card.dart';
import 'package:zhenhe/app/common/widgets/photo_gallery.dart';
import 'package:zhenhe/app/data/douban_movie_detail_entity.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/data/movie_detail_entity.dart';
import 'package:zhenhe/app/utils/app_util.dart';
import 'package:zhenhe/app/common/douban_review_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:get/get.dart';

/// 增强版影视内容详情组件
/// 包含简介、演员、导演、编剧等信息
/// 如果有豆瓣数据，会展示更丰富的内容
class MovieContentWidgetEnhanced extends StatelessWidget {
  final MovieDetailEntity movieEntity;
  final DoubanIdMixin? doubanController;
  final ValueChanged<Widget>? showOverlay;
  final VoidCallback? closeOverlay;

  const MovieContentWidgetEnhanced({
    super.key,
    required this.movieEntity,
    this.doubanController,
    this.showOverlay,
    this.closeOverlay,
  });

  String getString(String? obj) {
    return AppUtil.isEmpty(obj) ? '--' : obj!;
  }

  @override
  Widget build(BuildContext context) {
    final controller = doubanController;

    return Column(
      children: [
        _buildSummarySection(controller),
        const SizedBox(height: 15),
        if (controller != null)
          Obx(() {
            final doubanData = controller.doubanMovieDetail.value;
            final castState = controller.doubanCastState.value;
            final isLoading =
                controller.isLoadingDoubanMovie.value || castState.isLoading;
            final effectiveId = controller.getEffectiveDoubanId();
            final hasDoubanId =
                effectiveId != null &&
                effectiveId.isNotEmpty &&
                effectiveId != '0';

            if (_hasDoubanCast(doubanData)) {
              return _buildSectionContainer(
                marginBottom: 15,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (castState.isStale) _buildCacheNotice(castState.failure),
                    _buildCastSection(doubanData!),
                  ],
                ),
              );
            }

            return _buildLocalCastSection(
              marginBottom: 15,
              sourceEntity: controller.movieEntity,
              showLoading: isLoading,
              onRetry: hasDoubanId && !isLoading
                  ? (doubanData != null
                        ? controller.refreshDoubanCast
                        : controller.refreshDoubanMovieDetail)
                  : null,
              failure: castState.failure,
            );
          })
        else
          _buildLocalCastSection(marginBottom: 15),
        if (controller != null)
          Obx(() {
            final doubanData = controller.doubanMovieDetail.value;
            final photoState = controller.doubanPhotoState.value;
            final effectiveId = controller.getEffectiveDoubanId();
            final hasDoubanId =
                effectiveId != null &&
                effectiveId.isNotEmpty &&
                effectiveId != '0';
            final isLoading =
                controller.isLoadingDoubanMovie.value || photoState.isLoading;

            if (doubanData?.photos != null && doubanData!.photos!.isNotEmpty) {
              return _buildSectionContainer(
                marginBottom: 15,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (photoState.isStale)
                      _buildCacheNotice(photoState.failure),
                    PhotoGallery(photos: doubanData.photos!),
                    const SizedBox(height: 15),
                  ],
                ),
              );
            }

            if (hasDoubanId && isLoading) {
              return _buildLoadingSection(title: '剧照', message: '豆瓣剧照加载中...');
            }

            if (hasDoubanId) {
              return _buildEmptySection(
                title: '剧照',
                message: photoState.failure?.userMessage ?? '该影片暂无豆瓣剧照',
                onRetry: controller.refreshDoubanPhotos,
                retryLabel: photoState.failure == null ? '重新检查' : '重试',
              );
            }

            return const SizedBox.shrink();
          }),
        if (controller != null)
          Obx(() => _buildDoubanReviewButton(context, controller: controller))
        else
          _buildDoubanReviewButton(context),
      ],
    );
  }

  bool _hasDoubanCast(DoubanMovieDetailEntity? doubanData) {
    if (doubanData == null) {
      return false;
    }

    return (doubanData.directors?.isNotEmpty ?? false) ||
        (doubanData.writers?.isNotEmpty ?? false) ||
        (doubanData.actors?.isNotEmpty ?? false);
  }

  Widget _buildSectionContainer({
    required Widget child,
    double marginBottom = 0,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: marginBottom),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.textSecondary.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: child,
    );
  }

  Widget _buildLocalCastSection({
    double marginBottom = 0,
    MovieDetailEntity? sourceEntity,
    bool showLoading = false,
    VoidCallback? onRetry,
    DoubanFailure? failure,
  }) {
    final baseEntity = sourceEntity ?? movieEntity;

    return _buildSectionContainer(
      marginBottom: marginBottom,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.people_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '演职员',
                style: AppTextStyle.xiHeadlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '导演: ${getString(baseEntity.vodDirector)} \n编剧: ${getString(baseEntity.vodWriter)} \n演员: ${getString(baseEntity.vodActor)}',
            style: AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              height: 1.4,
            ),
          ),
          if (showLoading) ...[
            const SizedBox(height: 12),
            _buildInlineStatus('豆瓣演职员加载中...'),
          ] else if (onRetry != null) ...[
            const SizedBox(height: 8),
            if (failure != null)
              Text(
                failure.userMessage,
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.warning,
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: onRetry,
                child: Text(failure == null ? '加载豆瓣演职员' : '重试'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingSection({
    required String title,
    required String message,
  }) {
    return _buildSectionContainer(
      marginBottom: 15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: AppTextStyle.xiHeadlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _buildInlineStatus(message),
        ],
      ),
    );
  }

  Widget _buildEmptySection({
    required String title,
    required String message,
    VoidCallback? onRetry,
    String retryLabel = '重试',
  }) {
    return _buildSectionContainer(
      marginBottom: 15,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: AppTextStyle.xiHeadlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            message,
            style: AppTextStyle.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            TextButton(onPressed: onRetry, child: Text(retryLabel)),
          ],
        ],
      ),
    );
  }

  Widget _buildInlineStatus(String message) {
    return Row(
      children: [
        SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          message,
          style: AppTextStyle.bodySmall.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildCacheNotice(DoubanFailure? warning) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        warning == null ? '当前展示缓存内容' : '${warning.userMessage}，当前展示缓存内容',
        style: AppTextStyle.bodySmall.copyWith(color: AppColors.warning),
      ),
    );
  }

  /// 简介区域
  Widget _buildSummarySection(DoubanIdMixin? controller) {
    return _buildSectionContainer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.description_outlined,
                  color: AppColors.primary,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '剧情简介',
                style: AppTextStyle.xiHeadlineSmall.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // 如果有豆瓣数据，优先使用豆瓣简介
          if (controller != null)
            Obx(() {
              final doubanData = controller.doubanMovieDetail.value;
              final summary =
                  doubanData?.summary ??
                  controller.movieEntity.vodContent ??
                  movieEntity.vodContent;

              if (AppUtil.isEmpty(summary)) {
                return Text(
                  '暂无简介',
                  style: AppTextStyle.bodyMedium.copyWith(
                    color: AppColors.textSecondary,
                  ),
                );
              }

              return Html(
                data: summary,
                style: {
                  "body": Style(
                    color: AppColors.textPrimary,
                    fontSize: FontSize(14),
                    lineHeight: const LineHeight(1.6),
                    margin: Margins.zero,
                    padding: HtmlPaddings.zero,
                  ),
                },
              );
            })
          else if (!AppUtil.isEmpty(movieEntity.vodContent))
            Html(
              data: movieEntity.vodContent!,
              style: {
                "body": Style(
                  color: AppColors.textPrimary,
                  fontSize: FontSize(14),
                  lineHeight: const LineHeight(1.6),
                  margin: Margins.zero,
                  padding: HtmlPaddings.zero,
                ),
              },
            )
          else
            Text(
              '暂无简介',
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
        ],
      ),
    );
  }

  /// 演员优先展示，幕后职员随后合并为一行，减少详情页纵向占用。
  Widget _buildCastSection(DoubanMovieDetailEntity doubanData) {
    final celebrities = <DoubanCelebritySimple>[
      for (final person in doubanData.actors ?? const <DoubanCelebritySimple>[])
        _creditWithRole(person, '演员'),
      for (final person
          in doubanData.directors ?? const <DoubanCelebritySimple>[])
        _creditWithRole(person, '导演'),
      for (final person
          in doubanData.writers ?? const <DoubanCelebritySimple>[])
        _creditWithRole(person, '编剧'),
    ];
    if (celebrities.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.people_outlined,
                color: AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '演职员',
              style: AppTextStyle.xiHeadlineSmall.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '(${celebrities.length})',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 200,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: celebrities.length,
            itemBuilder: (context, index) {
              return CelebrityCard(celebrity: celebrities[index]);
            },
          ),
        ),
      ],
    );
  }

  DoubanCelebritySimple _creditWithRole(
    DoubanCelebritySimple person,
    String role,
  ) {
    return DoubanCelebritySimple(
      id: person.id,
      name: person.name,
      avatar: person.avatar,
      role: role,
      roleTitle: person.roleTitle,
    );
  }

  /// 豆瓣短评按钮
  Widget _buildDoubanReviewButton(
    BuildContext context, {
    DoubanIdMixin? controller,
  }) {
    final size = MediaQuery.sizeOf(context);
    final useInPlace = size.width > 600;
    return InkWell(
      onTap: () {
        showDoubanReviewBottomSheet(
          context: context,
          doubanId:
              controller?.getEffectiveDoubanId() ??
              movieEntity.vodDoubanId?.toString(),
          movieName:
              controller?.movieEntity.vodName ?? movieEntity.vodName ?? '未知影片',
          vodId: controller?.movieEntity.vodId ?? movieEntity.vodId ?? 0,
          year: controller?.movieEntity.vodYear ?? movieEntity.vodYear,
          movieType: controller?.movieEntity.vodClass ?? movieEntity.vodClass,
          showInPlace: useInPlace ? showOverlay : null,
          onClose: useInPlace ? closeOverlay : null,
        );
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.textSecondary.withValues(alpha: 0.1),
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.comment_outlined,
                color: AppColors.primary,
                size: 18,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '豆瓣短评',
                    style: AppTextStyle.xiHeadlineSmall.copyWith(
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '查看真实用户短评',
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 16,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
