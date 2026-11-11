import 'dart:convert';

import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:zhenhe/app/utils/cache_util.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/common/ios26_dialog.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../data/video_source_entity.dart';
import '../../../routes/app_pages.dart';
import '../views/vod_config_view.dart';
import '../views/cache_management_view.dart';
import '../views/source_filter_view.dart';

class SettingController extends GetxController {
  //TODO: Implement SettingController

  List<VideoSourceEntity> customVodList = app.customSources;
  var isLoading = false.obs;

  void fetchCustomVodList() async {
    try {
      customVodList = await app.fetchCustomResource();
    } catch (e) {
      ToastUtil.show(e.toString());
    } finally {
      app.combineResources();
      update();
    }
  }

  void onTapCustomVodConfig() {
    Get.to(const VodConfigView());
  }

  void onTapSourceFilter() {
    Get.to(() => const SourceFilterView());
  }

  void removeVodConfig(VideoSourceEntity entity) async {
    showDialog(
      context: Get.context!,
      barrierDismissible: false,
      builder: (ctx) {
        return Dialog(
          backgroundColor: Colors.transparent,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            decoration: BoxDecoration(
              color: AppColors.cardBackground,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: AppColors.textSecondary.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 标题栏
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.error.withOpacity(0.1),
                        AppColors.error.withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(20),
                      topRight: Radius.circular(20),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          CupertinoIcons.trash,
                          color: AppColors.error,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        '删除视频源',
                        style: AppTextStyle.AppTextStyle.headlineLarge.copyWith(
                          fontWeight: FontWeight.bold,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Get.back();
                        },
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.textSecondary.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Icon(
                            CupertinoIcons.xmark,
                            color: AppColors.textSecondary,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 内容区域
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      // 警告图标
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Icon(
                          CupertinoIcons.exclamationmark_triangle,
                          color: AppColors.error,
                          size: 30,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 标题
                      Text(
                        '确定要删除这个视频源吗？',
                        style: AppTextStyle.AppTextStyle.headlineMedium
                            .copyWith(
                              fontWeight: FontWeight.bold,
                              color: AppColors.textPrimary,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 8),

                      // 视频源信息
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              entity.name.isNotEmpty ? entity.name : '未命名源',
                              style: AppTextStyle.AppTextStyle.bodyLarge
                                  .copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.textPrimary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              entity.flag >= 100 ? '自定义播放源' : '内置播放源',
                              style: AppTextStyle.AppTextStyle.bodySmall
                                  .copyWith(color: AppColors.textSecondary),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 警告信息
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.error.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: AppColors.error.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              CupertinoIcons.info_circle,
                              color: AppColors.error,
                              size: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '删除后将无法恢复，请谨慎操作',
                                style: AppTextStyle.AppTextStyle.bodySmall
                                    .copyWith(color: AppColors.error),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                // 按钮区域
                Container(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            Get.back();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: AppColors.textSecondary.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '取消',
                              style: AppTextStyle.AppTextStyle.bodyLarge
                                  .copyWith(
                                    color: AppColors.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () async {
                            HapticFeedback.mediumImpact();
                            final userId =
                                app.supabase.client.auth.currentUser!.id;
                            try {
                              await app.supabase.client
                                  .from('custom_vod_resource')
                                  .delete()
                                  .eq('url', entity.url)
                                  .eq('uid', userId);
                              fetchCustomVodList();
                              Get.back();
                              ToastUtil.show('视频源删除成功');
                            } catch (e) {
                              logger.e(e.toString());
                              ToastUtil.show('删除失败：${e.toString()}');
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.error,
                                  AppColors.error.withOpacity(0.8),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.error.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              '删除',
                              style: AppTextStyle.AppTextStyle.bodyLarge
                                  .copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                              textAlign: TextAlign.center,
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
      },
    );
  }

  void showCustomVodConfigAlert({VideoSourceEntity? entity}) {
    final urlController = TextEditingController(text: entity?.url);
    final nameController = TextEditingController(text: entity?.name);
    final danmakuApiController = TextEditingController(
      text: entity?.danmakuApiUrl,
    );
    final isEdit = entity != null;

    showCupertinoModalPopup(
      context: Get.context!,
      builder: (ctx) {
        return Container(
          height: MediaQuery.of(ctx).size.height * 0.75,
          decoration: BoxDecoration(
            color: AppColors.cardBackground,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(20),
              topRight: Radius.circular(20),
            ),
          ),
          child: Column(
            children: [
              // 顶部拖动条
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // 标题栏
              Container(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        isEdit ? CupertinoIcons.pencil : CupertinoIcons.add,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      isEdit ? '编辑视频源' : '添加视频源',
                      style: AppTextStyle.AppTextStyle.headlineSmall.copyWith(
                        fontWeight: FontWeight.bold,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    GestureDetector(
                      onTap: () {
                        HapticFeedback.lightImpact();
                        Get.back();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.textSecondary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(
                          CupertinoIcons.xmark,
                          color: AppColors.textSecondary,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // 内容区域（可滚动）
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 名称输入框
                      Text(
                        '源名称',
                        style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: nameController,
                          style: AppTextStyle.AppTextStyle.bodyLarge.copyWith(
                            color: AppColors.textPrimary,
                          ),
                          decoration: InputDecoration(
                            hintText: '请输入视频源名称',
                            hintStyle: AppTextStyle.AppTextStyle.bodyLarge
                                .copyWith(color: AppColors.textSecondary),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // URL输入框
                      Text(
                        '源地址',
                        style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: urlController,
                          style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontFamily: 'monospace',
                          ),
                          maxLines: 3,
                          minLines: 2,
                          decoration: InputDecoration(
                            hintText: 'https://example.com/provide/vod/',
                            hintStyle: AppTextStyle.AppTextStyle.bodyMedium
                                .copyWith(
                                  color: AppColors.textSecondary,
                                  fontFamily: 'monospace',
                                ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      Text(
                        '弹幕解析地址',
                        style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: AppColors.divider,
                            width: 1,
                          ),
                        ),
                        child: TextField(
                          controller: danmakuApiController,
                          style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
                            color: AppColors.textPrimary,
                            fontFamily: 'monospace',
                          ),
                          maxLines: 2,
                          minLines: 1,
                          decoration: InputDecoration(
                            hintText: 'https://example.com/api/?dm&url=',
                            hintStyle: AppTextStyle.AppTextStyle.bodyMedium
                                .copyWith(
                                  color: AppColors.textSecondary,
                                  fontFamily: 'monospace',
                                ),
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 提示信息
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.warning.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              CupertinoIcons.info_circle_fill,
                              color: AppColors.warning,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '仅支持苹果CMS的JSON结构',
                                style: AppTextStyle.AppTextStyle.bodySmall
                                    .copyWith(color: AppColors.warning),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),

              // 按钮区域
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: BoxDecoration(
                  color: AppColors.cardBackground,
                  border: Border(
                    top: BorderSide(
                      color: AppColors.divider.withOpacity(0.5),
                      width: 0.5,
                    ),
                  ),
                ),
                child: SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      // 确认按钮
                      Obx(() {
                        if (isLoading.value) {
                          return Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.3),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const CupertinoActivityIndicator(),
                          );
                        }
                        return GestureDetector(
                          onTap: () async {
                            HapticFeedback.mediumImpact();
                            await _saveVideoSource(
                              urlController.text,
                              nameController.text,
                              danmakuApiController.text,
                              entity,
                            );
                          },
                          child: Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.primary,
                                  AppColors.primary.withOpacity(0.8),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text(
                              isEdit ? '保存' : '添加',
                              style: AppTextStyle.AppTextStyle.bodyLarge
                                  .copyWith(
                                    color: AppColors.onPrimary,
                                    fontWeight: FontWeight.bold,
                                  ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 10),
                      // 取消按钮
                      GestureDetector(
                        onTap: () {
                          HapticFeedback.lightImpact();
                          Get.back();
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(
                            '取消',
                            style: AppTextStyle.AppTextStyle.bodyMedium
                                .copyWith(
                                  color: AppColors.textSecondary,
                                  fontWeight: FontWeight.w500,
                                ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _saveVideoSource(
    String url,
    String name,
    String danmakuApiUrl,
    VideoSourceEntity? entity,
  ) async {
    if (url.isEmpty) {
      ToastUtil.show('请输入视频源地址');
      return;
    }

    final userId = app.supabase.client.auth.currentUser!.id;
    Map<String, dynamic> vod = {
      'uid': userId,
      'name': name.isEmpty ? '未命名源' : name,
      'url': url,
      'flag': 100,
      'danmaku_api_url': danmakuApiUrl.trim(),
    };

    isLoading.value = true;

    try {
      // 测试当前源
      final res = await app.http.get(url);
      Map resMap = {};
      if (res is String) {
        resMap = jsonDecode(res);
      }
      if (res is Map) {
        resMap = res;
      }

      List resList = [];
      resList = resMap['list'] ?? [];
      if (resMap['list'] == null) {
        resList = resMap['data']['list'] ?? [];
      }

      if (resList.isNotEmpty) {
        bool isUpdate = false;
        for (var e in customVodList) {
          if (e.url == url) {
            isUpdate = true;
            break;
          }
        }

        if (isUpdate) {
          await app.supabase.client
              .from('custom_vod_resource')
              .update(vod)
              .eq('url', url);
        } else {
          await app.supabase.client
              .from('custom_vod_resource')
              .upsert(vod)
              .eq('url', url);
        }

        fetchCustomVodList();
        Get.back();
        ToastUtil.show(isUpdate ? '视频源更新成功' : '视频源添加成功');
      } else {
        ToastUtil.show('当前添加源帧盒文音无法解析');
      }
    } catch (e) {
      logger.e(e.toString());
      ToastUtil.show('添加失败：${e.toString()}');
    } finally {
      isLoading.value = false;
    }
  }

  void onJumpDeviceSupport() {
    Get.toNamed(Routes.DEVICE_SUPPORT);
  }

  void onJumpUserPrivacy() {
    Get.toNamed(Routes.PRIVACY);
  }

  void onJumpAbout() {
    Get.toNamed(Routes.ABOUT);
  }

  void onJumpException() {
    Get.toNamed(Routes.EXCEPTION);
  }

  void onTapOther() {
    showIOS26Dialog(
      context: Get.context!,
      title: '退出',
      content: '确定退出登录吗?',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '确定',
          isPrimary: true,
          onPressed: () async {
            Get.close(2);
            app.signOut();
          },
        ),
      ],
    );
  }

  /// 清除缓存
  void onTapClearCache() async {
    // 获取缓存大小
    String cacheSize = await CacheUtil.getCacheSize();

    showIOS26Dialog(
      context: Get.context!,
      title: '清除缓存',
      content: '当前缓存大小：$cacheSize\n\n确定要清除所有缓存吗？这将清除网络缓存、下载缓存、图片缓存等，但会保留您的设置。',
      actions: [
        iOS26DialogAction(label: '取消', onPressed: () => Get.back()),
        iOS26DialogAction(
          label: '确定',
          isPrimary: true,
          onPressed: () async {
            Get.back();
            try {
              await CacheUtil.clearAllCache();
              ToastUtil.show('缓存清除成功');
            } catch (_) {
              ToastUtil.show('清除缓存失败');
            }
          },
        ),
      ],
    );
  }

  /// 跳转到缓存管理页面
  void onJumpCacheManagement() {
    Get.to(() => const CacheManagementView());
  }
}
