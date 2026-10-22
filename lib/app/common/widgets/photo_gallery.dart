import 'dart:io';

import 'package:zhenhe/app/common/cached_network_image_widget.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:get/get.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app_session.dart';

/// 剧照横向滚动组件
class PhotoGallery extends StatelessWidget {
  final List<String> photos;
  final String title;

  const PhotoGallery({super.key, required this.photos, this.title = '剧照'});

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(Icons.photo, color: AppColors.primary, size: 18),
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: AppTextStyle.xiHeadlineSmall.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '(${photos.length})',
              style: AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: photos.length,
            itemBuilder: (context, index) {
              return _buildPhotoItem(photos[index], index);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildPhotoItem(String photoUrl, int index) {
    return GestureDetector(
      onTap: () => _showImageGallery(index),
      child: Container(
        width: 200,
        height: 150,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Stack(
            fit: StackFit.expand,
            children: [
              CachedNetworkImageWidget(
                photoUrl,
                customPlaceholder: Container(
                  color: AppColors.textTertiary.withOpacity(0.1),
                  child: const Center(child: CircularProgressIndicator()),
                ),
              ),
              // 放大图标提示
              Positioned(
                right: 8,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Icon(
                    Icons.zoom_out_map,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showImageGallery(int initialIndex) {
    Get.to(
      () => _PhotoGalleryView(photos: photos, initialIndex: initialIndex),
      fullscreenDialog: true,
      transition: Transition.fadeIn,
    );
  }
}

/// 图片查看器（带状态管理）
/// 可独立使用，也可通过 PhotoGallery 组件调用
///
/// 使用示例：
/// ```dart
/// // 方式1：通过 PhotoGallery 组件
/// PhotoGallery(photos: [...], title: '剧照')
///
/// // 方式2：直接调用查看器
/// Get.to(() => PhotoGalleryView(
///   photos: [...],
///   initialIndex: 0,
/// ));
/// ```
class PhotoGalleryView extends StatefulWidget {
  final List<String> photos;
  final int initialIndex;

  const PhotoGalleryView({
    super.key,
    required this.photos,
    required this.initialIndex,
  });

  @override
  State<PhotoGalleryView> createState() => _PhotoGalleryViewState();
}

/// 私有实现类（向后兼容）
class _PhotoGalleryView extends PhotoGalleryView {
  const _PhotoGalleryView({required super.photos, required super.initialIndex});
}

class _PhotoGalleryViewState extends State<PhotoGalleryView> {
  late int currentIndex;
  late PageController pageController;

  @override
  void initState() {
    super.initState();
    currentIndex = widget.initialIndex;
    pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: pageController,
            itemCount: widget.photos.length,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              setState(() {
                currentIndex = index;
              });
            },
            itemBuilder: (BuildContext context, int index) {
              return GestureDetector(
                onTap: () => Get.back(),
                child: Hero(
                  tag: 'photo_$index',
                  child: InteractiveViewer(
                    minScale: 1.0,
                    maxScale: 5.0,
                    child: CachedNetworkImageWidget(
                      widget.photos[index],
                      fit: BoxFit.contain,
                      borderRadius: 0,
                    ),
                  ),
                ),
              );
            },
          ),
          // 顶部工具栏
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: '关闭图片预览',
                    icon: const Icon(
                      Icons.close,
                      color: Colors.white,
                      size: 30,
                    ),
                    onPressed: () => Get.back(),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${currentIndex + 1} / ${widget.photos.length}',
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                    ),
                  ),
                  IconButton(
                    tooltip: '保存图片',
                    icon: const Icon(
                      Icons.downloading_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                    onPressed: () => _saveImage(widget.photos[currentIndex]),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 保存图片到本地
  Future<void> _saveImage(String imageUrl) async {
    try {
      ToastUtil.show('正在保存图片...');

      final dio = Dio();
      final fileName = 'Zhenhe_${DateTime.now().millisecondsSinceEpoch}.jpg';

      if (GetPlatform.isMobile) {
        // 移动端：使用 gal 保存到相册
        final hasAccess = await Gal.hasAccess();
        if (!hasAccess) {
          await Gal.requestAccess();
          if (!await Gal.hasAccess()) {
            ToastUtil.show('需要相册权限才能保存图片');
            return;
          }
        }

        // 下载图片到临时目录
        final tempDir = await getTemporaryDirectory();
        final filePath = '${tempDir.path}/$fileName';

        await dio.download(
          imageUrl,
          filePath,
          options: Options(
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
              'Referer': 'https://movie.douban.com/',
            },
          ),
        );

        // 保存到相册
        await Gal.putImage(filePath);
        ToastUtil.show('图片已保存到相册');

        // 清理临时文件
        try {
          final tempFile = File(filePath);
          if (await tempFile.exists()) {
            await tempFile.delete();
          }
        } catch (_) {}
      } else {
        // 桌面端：保存到下载目录
        final directory = await getDownloadsDirectory();
        if (directory == null) {
          ToastUtil.show('无法访问下载目录');
          return;
        }

        // 创建图片保存目录
        final imageDir = Directory('${directory.path}/Zhenhe/Images');
        if (!await imageDir.exists()) {
          await imageDir.create(recursive: true);
        }

        final filePath = '${imageDir.path}/$fileName';

        await dio.download(
          imageUrl,
          filePath,
          options: Options(
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
              'Referer': 'https://movie.douban.com/',
            },
          ),
        );

        ToastUtil.show('图片已保存到: ${imageDir.path}');
      }
    } on GalException catch (e) {
      logger.e('保存图片失败: ${e.type.message}');
      ToastUtil.show('保存图片失败: ${e.type.message}');
    } catch (e) {
      logger.e('保存图片失败: $e');
      ToastUtil.show('保存图片失败');
    }
  }
}
