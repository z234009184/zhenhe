import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/data/douban_review_entity.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/services/douban_review_service.dart';
import 'package:zhenhe/app/services/douban_load_models.dart';
import 'package:zhenhe/app/common/douban_id_mixin.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:logger/logger.dart';

typedef DoubanReviewLoader =
    Future<DoubanLoadResult<DoubanReviewPage>> Function(
      String doubanId, {
      int start,
      int limit,
      bool forceRefresh,
    });

/// 豆瓣短评底部弹窗
class DoubanReviewBottomSheet extends StatefulWidget {
  final String? doubanId;
  final String movieName;
  final int vodId;
  final String? year;
  final String? movieType;
  final VoidCallback? onClose;
  final ScrollController? sheetScrollController;
  final DoubanReviewLoader? reviewLoader;

  const DoubanReviewBottomSheet({
    super.key,
    this.doubanId,
    required this.movieName,
    required this.vodId,
    this.year,
    this.movieType,
    this.onClose,
    this.sheetScrollController,
    this.reviewLoader,
  });

  @override
  State<DoubanReviewBottomSheet> createState() =>
      _DoubanReviewBottomSheetState();
}

class _DoubanReviewBottomSheetState extends State<DoubanReviewBottomSheet> {
  final DoubanReviewService _reviewService = DoubanReviewService();
  final Logger _logger = Logger();
  late final ScrollController _scrollController;
  late final bool _ownsScrollController;

  bool _isLoading = true;
  bool _isLoadingMore = false;
  bool _isSearchingDoubanId = false;
  List<DoubanReviewEntity> _reviews = [];
  String? _errorMessage;
  DoubanFailure? _warning;
  DoubanFailure? _loadMoreFailure;
  String? _currentDoubanId;
  final int _limit = 20;
  int? _nextStart;
  bool _fromCache = false;
  bool _isStale = false;
  DateTime? _updatedAt;
  final Set<String> _expandedReviewIds = {};

  @override
  void initState() {
    super.initState();
    _scrollController = widget.sheetScrollController ?? ScrollController();
    _ownsScrollController = widget.sheetScrollController == null;
    _currentDoubanId = widget.doubanId;
    _initialize();
    _scrollController.addListener(_onScroll);
  }

  Future<void> _initialize() async {
    // 如果没有豆瓣ID或者豆瓣ID为0，先搜索
    if (_currentDoubanId == null ||
        _currentDoubanId!.isEmpty ||
        _currentDoubanId == '0') {
      await _searchDoubanId();
    }

    // 加载短评（确保ID有效）
    if (_currentDoubanId != null &&
        _currentDoubanId!.isNotEmpty &&
        _currentDoubanId != '0') {
      await _loadReviews();
    } else if (mounted) {
      setState(() {
        _isLoading = false;
        _errorMessage = '未找到该影片的豆瓣信息';
      });
    }
  }

  Future<void> _searchDoubanId() async {
    try {
      setState(() {
        _isSearchingDoubanId = true;
        _isLoading = true;
      });

      _logger.i('搜索豆瓣ID: ${widget.movieName}');

      final doubanId = await _reviewService.searchDoubanId(
        movieName: widget.movieName,
        vodId: widget.vodId,
        year: widget.year,
        movieType: widget.movieType,
      );

      if (mounted) {
        setState(() {
          _currentDoubanId = doubanId;
          _isSearchingDoubanId = false;
        });
      }
    } catch (e) {
      _logger.e('搜索豆瓣ID失败: $e');
      if (mounted) {
        setState(() {
          _isSearchingDoubanId = false;
        });
      }
    }
  }

  @override
  void dispose() {
    if (_ownsScrollController) {
      _scrollController.dispose();
    }
    super.dispose();
  }

  void _onScroll() {
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      if (!_isLoadingMore && _nextStart != null) {
        _loadMoreReviews();
      }
    }
  }

  Future<void> _loadReviews({bool forceRefresh = false}) async {
    if (_currentDoubanId == null ||
        _currentDoubanId!.isEmpty ||
        _currentDoubanId == '0') {
      setState(() {
        _isLoading = false;
        _errorMessage = '缺少豆瓣ID';
      });
      return;
    }

    final hadReviews = _reviews.isNotEmpty;
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
        _loadMoreFailure = null;
      });

      final result = await (widget.reviewLoader ?? _reviewService.fetchReviews)(
        _currentDoubanId!,
        start: 0,
        limit: _limit,
        forceRefresh: forceRefresh,
      );

      if (mounted) {
        final page = result.data;
        if (page == null) {
          setState(() {
            if (hadReviews) {
              _warning =
                  result.failure ??
                  const DoubanFailure(DoubanFailureType.network, '刷新豆瓣短评失败');
              _errorMessage = null;
            } else {
              _errorMessage = result.failure?.userMessage ?? '加载豆瓣短评失败，请稍后重试';
            }
            _isLoading = false;
          });
          return;
        }
        // 去重处理（使用id作为唯一标识）
        final uniqueReviews = <String, DoubanReviewEntity>{};
        for (var review in page.reviews) {
          uniqueReviews[review.id] = review;
        }
        final deduplicatedReviews = uniqueReviews.values.toList();

        _logger.i(
          '加载短评：原始 ${page.reviews.length} 条，去重后 ${deduplicatedReviews.length} 条',
        );

        setState(() {
          _reviews = deduplicatedReviews;
          _isLoading = false;
          _nextStart = page.nextStart;
          _warning = result.failure;
          _fromCache = result.fromCache;
          _isStale = result.isStale;
          _updatedAt = result.updatedAt;
        });
      }
    } catch (e) {
      _logger.e('加载短评失败: $e');
      if (mounted) {
        setState(() {
          if (hadReviews) {
            _warning = DoubanFailure(DoubanFailureType.network, e.toString());
            _errorMessage = null;
          } else {
            _errorMessage = '加载失败，请稍后重试';
          }
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _loadMoreReviews() async {
    final nextStart = _nextStart;
    if (_isLoadingMore || nextStart == null || _currentDoubanId == null) {
      return;
    }

    try {
      setState(() {
        _isLoadingMore = true;
        _loadMoreFailure = null;
      });

      final result = await (widget.reviewLoader ?? _reviewService.fetchReviews)(
        _currentDoubanId!,
        start: nextStart,
        limit: _limit,
      );

      if (mounted) {
        final page = result.data;
        if (page == null) {
          setState(() {
            _isLoadingMore = false;
            _loadMoreFailure =
                result.failure ??
                const DoubanFailure(DoubanFailureType.network, '加载更多短评失败');
          });
          return;
        }
        // 去重处理：过滤掉已存在的短评
        final existingIds = _reviews.map((r) => r.id).toSet();
        final uniqueNewReviews = page.reviews
            .where((r) => !existingIds.contains(r.id))
            .toList();

        _logger.i(
          '加载更多短评：原始 ${page.reviews.length} 条，去重后 ${uniqueNewReviews.length} 条',
        );

        setState(() {
          _reviews.addAll(uniqueNewReviews);
          _isLoadingMore = false;
          _nextStart = page.nextStart;
          _warning ??= result.failure;
          _fromCache = _fromCache || result.fromCache;
          _isStale = _isStale || result.isStale;
        });
      }
    } catch (e) {
      _logger.e('加载更多短评失败: $e');
      if (mounted) {
        setState(() {
          _isLoadingMore = false;
          _loadMoreFailure = DoubanFailure(
            DoubanFailureType.network,
            e.toString(),
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.of(context).size.width > 600;
    final maxHeight = MediaQuery.of(context).size.height * 0.92;

    return Container(
      constraints: BoxConstraints(
        maxHeight: maxHeight,
        maxWidth: isDesktop ? 600 : double.infinity,
      ),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 头部
          _buildHeader(),

          // 内容区域
          Flexible(
            child: _isLoading && _reviews.isEmpty
                ? _buildLoadingState()
                : _errorMessage != null && _reviews.isEmpty
                ? _buildErrorState()
                : _buildReviewList(),
          ),
        ],
      ),
    );
  }

  /// 构建头部
  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border(
          bottom: BorderSide(
            color: AppColors.divider.withValues(alpha: 0.3),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 拖动指示器
          Center(
            child: Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: AppColors.textSecondary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),

          // 标题行
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '豆瓣短评',
                      style: AppTextStyle.xiHeadlineSmall.copyWith(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.movieName,
                      style: AppTextStyle.bodyMedium.copyWith(
                        color: AppColors.textSecondary,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),

              IconButton(
                tooltip: '刷新豆瓣短评',
                onPressed: _isLoading
                    ? null
                    : () => _loadReviews(forceRefresh: true),
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
                color: AppColors.textSecondary,
              ),

              // 关闭按钮
              IconButton(
                tooltip: '关闭短评',
                onPressed: widget.onClose ?? () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: AppColors.textSecondary),
                style: IconButton.styleFrom(
                  backgroundColor: AppColors.background.withValues(alpha: 0.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.verified_outlined, size: 14, color: AppColors.primary),
              const SizedBox(width: 5),
              Text(
                '数据来自豆瓣',
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
              if (_fromCache) ...[
                const SizedBox(width: 8),
                _buildStatusChip(_isStale ? '缓存回退' : '缓存'),
              ],
              if (_updatedAt != null) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '更新于 ${_formatUpdatedAt(_updatedAt!)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textTertiary,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (_warning != null) ...[
            const SizedBox(height: 8),
            Text(
              '${_warning!.userMessage}，当前展示缓存内容',
              style: AppTextStyle.bodySmall.copyWith(color: AppColors.warning),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: AppTextStyle.bodySmall.copyWith(
          color: AppColors.warning,
          fontSize: 10,
        ),
      ),
    );
  }

  String _formatUpdatedAt(DateTime value) {
    final now = DateTime.now();
    final difference = now.difference(value);
    if (difference.inMinutes < 1) return '刚刚';
    if (difference.inHours < 1) return '${difference.inMinutes} 分钟前';
    if (difference.inDays < 1) return '${difference.inHours} 小时前';
    return '${difference.inDays} 天前';
  }

  /// 构建加载状态
  Widget _buildLoadingState() {
    final placeholderColor = AppColors.textSecondary.withValues(alpha: 0.1);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          _isSearchingDoubanId ? '正在搜索豆瓣信息...' : '正在加载短评数据...',
          style: AppTextStyle.bodyMedium.copyWith(
            color: AppColors.textSecondary,
          ),
        ),
        if (_isSearchingDoubanId)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '首次搜索可能需要几秒钟',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary.withValues(alpha: 0.7),
              ),
            ),
          ),
        const SizedBox(height: 16),
        for (var index = 0; index < 3; index++) ...[
          Container(
            height: 142,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.background.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.divider.withValues(alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(radius: 16, backgroundColor: placeholderColor),
                    const SizedBox(width: 12),
                    Container(
                      width: 96,
                      height: 12,
                      decoration: BoxDecoration(
                        color: placeholderColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                for (final width in [double.infinity, double.infinity, 190.0])
                  Container(
                    width: width,
                    height: 10,
                    margin: const EdgeInsets.only(bottom: 9),
                    decoration: BoxDecoration(
                      color: placeholderColor,
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }

  /// 构建错误状态
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 64,
              color: AppColors.textSecondary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              _errorMessage ?? '加载失败',
              style: AppTextStyle.bodyLarge.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _currentDoubanId == null || _currentDoubanId == '0'
                  ? _initialize
                  : () => _loadReviews(forceRefresh: true),
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('重试'),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.onPrimary,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建短评列表
  Widget _buildReviewList() {
    if (_reviews.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.rate_review_outlined,
                size: 64,
                color: AppColors.textSecondary.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                '暂无短评数据',
                style: AppTextStyle.bodyLarge.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount:
          _reviews.length +
          ((_isLoadingMore || _loadMoreFailure != null) ? 1 : 0),
      separatorBuilder: (context, index) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        if (index == _reviews.length) {
          return _loadMoreFailure == null
              ? _buildLoadingMoreIndicator()
              : _buildLoadMoreError();
        }
        return _buildReviewItem(_reviews[index]);
      },
    );
  }

  /// 构建加载更多指示器
  Widget _buildLoadingMoreIndicator() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: CircularProgressIndicator(color: AppColors.primary),
      ),
    );
  }

  Widget _buildLoadMoreError() {
    return Center(
      child: TextButton.icon(
        onPressed: _loadMoreReviews,
        icon: const Icon(Icons.refresh_rounded, size: 18),
        label: Text(_loadMoreFailure?.userMessage ?? '加载更多失败，点击重试'),
      ),
    );
  }

  /// 构建单个短评项
  Widget _buildReviewItem(DoubanReviewEntity review) {
    final isExpanded = _expandedReviewIds.contains(review.id);
    return InkWell(
      onTap: () {
        setState(() {
          if (isExpanded) {
            _expandedReviewIds.remove(review.id);
          } else {
            _expandedReviewIds.add(review.id);
          }
        });
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.background.withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.divider.withValues(alpha: 0.2)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 用户信息和评分
            Row(
              children: [
                // 用户头像
                if (review.authorAvatar != null &&
                    review.authorAvatar!.isNotEmpty)
                  CachedNetworkImageAvatar(review.authorAvatar!, radius: 16)
                else
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                    child: Icon(
                      Icons.person_rounded,
                      size: 18,
                      color: AppColors.primary,
                    ),
                  ),

                const SizedBox(width: 12),

                // 用户名
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        review.author,
                        style: AppTextStyle.bodyMedium.copyWith(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (review.publishTime != null)
                        Text(
                          review.publishTime!,
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),

                // 评分
                if (review.rating != null && review.rating! > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 14,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          review.rating!.toStringAsFixed(1),
                          style: AppTextStyle.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            const SizedBox(height: 12),

            // 短评内容
            Text(
              review.content,
              style: AppTextStyle.bodyMedium.copyWith(
                color: AppColors.textPrimary,
                height: 1.5,
              ),
              maxLines: isExpanded ? null : 6,
              overflow: TextOverflow.ellipsis,
            ),
            if (review.content.length > 120) ...[
              const SizedBox(height: 6),
              Text(
                isExpanded ? '收起' : '展开',
                style: AppTextStyle.bodySmall.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],

            // 底部信息
            const SizedBox(height: 12),
            Row(
              children: [
                // 有用数
                if (review.usefulCount != null && review.usefulCount! > 0) ...[
                  Icon(
                    Icons.thumb_up_outlined,
                    size: 14,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${review.usefulCount} 人觉得有用',
                    style: AppTextStyle.bodySmall.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// 显示豆瓣短评底部弹窗的辅助方法
///
/// 会自动尝试从当前页面的控制器中获取缓存的豆瓣ID
/// 这样可以避免重复搜索豆瓣ID
Future<void> showDoubanReviewBottomSheet({
  required BuildContext context,
  String? doubanId,
  required String movieName,
  required int vodId,
  String? year,
  String? movieType,
  ValueChanged<Widget>? showInPlace,
  VoidCallback? onClose,
  DoubanReviewLoader? reviewLoader,
}) {
  // 尝试从当前页面的控制器获取缓存的豆瓣ID
  String? effectiveDoubanId = doubanId;

  // 如果传入的doubanId无效，尝试从控制器获取
  if (effectiveDoubanId == null ||
      effectiveDoubanId.isEmpty ||
      effectiveDoubanId == '0') {
    // 尝试从当前页面控制器获取
    try {
      if (Get.isRegistered<DoubanIdMixin>()) {
        final controller = Get.find<DoubanIdMixin>();
        final cachedId = controller.getEffectiveDoubanId();
        if (cachedId != null && cachedId.isNotEmpty && cachedId != '0') {
          effectiveDoubanId = cachedId;
          Logger().i('📌 从控制器获取缓存的豆瓣ID: $cachedId');
        }
      }
    } catch (e) {
      // 控制器不存在或不支持DoubanIdMixin
      Logger().d('无法从控制器获取豆瓣ID: $e');
    }
  }

  if (showInPlace != null) {
    showInPlace(
      DoubanReviewBottomSheet(
        doubanId: effectiveDoubanId,
        movieName: movieName,
        vodId: vodId,
        year: year,
        movieType: movieType,
        onClose: onClose,
        reviewLoader: reviewLoader,
      ),
    );
    return Future.value();
  }

  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: true,
    showDragHandle: false,
    backgroundColor: Colors.transparent,
    builder: (context) {
      return DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.55,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) {
          return DoubanReviewBottomSheet(
            doubanId: effectiveDoubanId,
            movieName: movieName,
            vodId: vodId,
            year: year,
            movieType: movieType,
            sheetScrollController: scrollController,
            reviewLoader: reviewLoader,
          );
        },
      );
    },
  );
}
