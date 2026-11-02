import 'package:flutter/services.dart';
import 'package:zhenhe/app/design/components/zh_icon_button.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:zhenhe/app/design/colors/color_font.dart';
import 'package:zhenhe/app/utils/cache_util.dart';
import 'package:zhenhe/app/utils/toast_util.dart';
import '../../../common/ios26_dialog.dart';

class CacheManagementView extends StatefulWidget {
  const CacheManagementView({super.key});

  @override
  State<CacheManagementView> createState() => _CacheManagementViewState();
}

class _CacheManagementViewState extends State<CacheManagementView> {
  String networkCacheSize = '0 MB';
  String downloadCacheSize = '0 MB';
  String imageCacheSize = '0 MB';
  String totalCacheSize = '0 MB';
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadCacheSizes();
  }

  Future<void> _loadCacheSizes() async {
    setState(() {
      isLoading = true;
    });

    try {
      // 并行获取各种类型的缓存大小
      final results = await Future.wait([
        CacheUtil.getCacheSize(),
        CacheUtil.getNetworkCacheSize(),
        CacheUtil.getDownloadCacheSize(),
        CacheUtil.getImageCacheSize(),
      ]);

      setState(() {
        totalCacheSize = results[0];
        networkCacheSize = results[1];
        downloadCacheSize = results[2];
        imageCacheSize = results[3];
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: CupertinoPageScaffold(
        backgroundColor: AppColors.background,
        navigationBar: CupertinoNavigationBar(
          backgroundColor: AppColors.background,
          leading: Builder(
            builder: (context) => (ModalRoute.of(context)?.canPop ?? false)
                ? ZhIconButton(
                    icon: Icons.arrow_back,
                    tooltip: '返回',
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Get.back();
                    },
                  )
                : const SizedBox.shrink(),
          ),
          middle: Text(
            '缓存管理',
            style: AppTextStyle.headlineSmall.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        child: SingleChildScrollView(
          physics: const ClampingScrollPhysics(),
          padding: const EdgeInsets.all(15),
          child: Column(
            children: [
              // 缓存总览
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: CupertinoListSection.insetGrouped(
                  backgroundColor: AppColors.background,
                  separatorColor: AppColors.divider,
                  dividerMargin: 15,
                  margin: EdgeInsets.zero,
                  topMargin: 0,
                  children: [
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(
                        Icons.storage_rounded,
                        color: AppColors.primary,
                      ),
                      title: Text('总缓存大小', style: AppTextStyle.bodyLarge),
                      trailing: isLoading
                          ? CupertinoActivityIndicator()
                          : Text(
                              totalCacheSize,
                              style: AppTextStyle.bodyLarge.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // 缓存类型详情
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: CupertinoListSection.insetGrouped(
                  backgroundColor: AppColors.background,
                  separatorColor: AppColors.divider,
                  dividerMargin: 15,
                  margin: EdgeInsets.zero,
                  topMargin: 0,
                  children: [
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(Icons.wifi_rounded),
                      title: Text('网络缓存', style: AppTextStyle.bodyLarge),
                      subtitle: Text(
                        'HTTP请求缓存数据',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: isLoading
                          ? CupertinoActivityIndicator(radius: 8)
                          : Text(
                              networkCacheSize,
                              style: AppTextStyle.bodyMedium,
                            ),
                    ),
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(Icons.download_rounded),
                      title: Text('下载缓存', style: AppTextStyle.bodyLarge),
                      subtitle: Text(
                        '已下载的视频文件',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: isLoading
                          ? CupertinoActivityIndicator(radius: 8)
                          : Text(
                              downloadCacheSize,
                              style: AppTextStyle.bodyMedium,
                            ),
                    ),
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(Icons.image_rounded),
                      title: Text('图片缓存', style: AppTextStyle.bodyLarge),
                      subtitle: Text(
                        '网络图片缓存数据',
                        style: AppTextStyle.bodySmall.copyWith(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: isLoading
                          ? CupertinoActivityIndicator(radius: 8)
                          : Text(
                              imageCacheSize,
                              style: AppTextStyle.bodyMedium,
                            ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 15),

              // 操作按钮
              ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: CupertinoListSection.insetGrouped(
                  backgroundColor: AppColors.background,
                  separatorColor: AppColors.divider,
                  dividerMargin: 15,
                  margin: EdgeInsets.zero,
                  topMargin: 0,
                  children: [
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(Icons.refresh_rounded),
                      title: Text('刷新缓存大小', style: AppTextStyle.bodyLarge),
                      trailing: Icon(Icons.arrow_forward_ios_rounded, size: 15),
                      onTap: _loadCacheSizes,
                    ),
                    CupertinoListTile(
                      backgroundColor: AppColors.cardBackground,
                      leading: Icon(
                        Icons.cleaning_services_rounded,
                        color: AppColors.warning,
                      ),
                      title: Text(
                        '清除所有缓存',
                        style: AppTextStyle.bodyLarge.copyWith(
                          color: AppColors.warning,
                        ),
                      ),
                      trailing: Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 15,
                        color: AppColors.warning,
                      ),
                      onTap: _showClearAllCacheDialog,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 20),

              // 说明文字
              Container(
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '缓存说明',
                      style: AppTextStyle.bodyLarge.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '• 网络缓存：HTTP请求的缓存数据，提高加载速度\n• 下载缓存：已下载的视频文件\n• 图片缓存：网络图片的缓存数据\n\n清除缓存会保留您的个人设置，但会清除所有缓存数据。',
                      style: AppTextStyle.bodySmall.copyWith(
                        color: AppColors.textSecondary,
                      ),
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

  void _showClearAllCacheDialog() {
    showIOS26Dialog(
      context: context,
      title: '清除所有缓存',
      content: '确定要清除所有缓存吗？\n\n这将清除：\n• 网络缓存\n• 下载缓存\n• 图片缓存\n\n您的个人设置将被保留。',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '确定',
          isDestructive: true,
          onPressed: () async {
            Get.back();
            await _clearAllCache();
          },
        ),
      ],
    );
  }

  Future<void> _clearAllCache() async {
    try {
      await CacheUtil.clearAllCache();
      ToastUtil.show('缓存清除成功');
      // 重新加载缓存大小
      await _loadCacheSizes();
    } catch (e) {
      ToastUtil.show('清除缓存失败');
    }
  }
}
