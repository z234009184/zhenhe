import 'package:zhenhe/app/utils/toast_util.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zhenhe/app/data/update_info_entity.dart';
import 'package:zhenhe/app/design/colors/app_colors.dart';
import 'package:zhenhe/app/design/colors/color_font.dart' as AppTextStyle;
import 'package:zhenhe/app/modules/update/controllers/update_controller.dart';

class UpdateDialog extends StatelessWidget {
  final UpdateController controller;

  const UpdateDialog({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final isForce = controller.updateInfo?.isForce ?? false;

    return PopScope(
      canPop: !isForce,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340, maxHeight: 600),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24),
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
                  _buildHeaderSection(),
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 16,
                      ),
                      child: _buildContentSection(),
                    ),
                  ),
                  _buildButtonSection(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderSection() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withOpacity(0.1),
            AppColors.secondary.withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppColors.primary, AppColors.primary.withOpacity(0.8)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: const Icon(
              CupertinoIcons.arrow_up_circle_fill,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            controller.updateInfo?.title ?? '发现新版本',
            style: AppTextStyle.AppTextStyle.headlineSmall.copyWith(
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'v${controller.updateInfo?.version}',
              style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                color: AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            controller.updateInfo?.content ?? '修复了一些问题，提升了应用稳定性',
            style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
              color: AppColors.textPrimary,
              height: 1.5,
            ),
          ),
        ),
        const SizedBox(height: 16),
        Obx(() => _buildProgressSection()),
      ],
    );
  }

  Widget _buildProgressSection() {
    final progress = controller.downloadProgress.value;

    switch (progress.status) {
      case DownloadStatus.idle:
        return const SizedBox.shrink();

      case DownloadStatus.resolving:
        return Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 12),
            Text(
              '解析下载链接...',
              style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ],
        );

      case DownloadStatus.downloading:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.percentage,
                backgroundColor: AppColors.background,
                valueColor: AlwaysStoppedAnimation<Color>(AppColors.primary),
                minHeight: 8,
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${(progress.percentage * 100).toStringAsFixed(0)}%',
                  style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  _formatBytes(progress.bytesReceived, progress.totalBytes),
                  style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        );

      case DownloadStatus.completed:
        return Row(
          children: [
            Icon(
              CupertinoIcons.check_mark_circled_solid,
              color: Colors.green.shade600,
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              '下载完成',
              style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                color: Colors.green.shade600,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        );

      case DownloadStatus.failed:
        final isInstallPermissionError =
            progress.errorMessage?.contains('安装权限') == true ||
            progress.errorMessage?.contains('REQUEST_INSTALL_PACKAGES') == true;
        final isStoragePermissionError =
            progress.errorMessage?.contains('存储权限') == true;
        final isSpaceError = progress.errorMessage?.contains('存储空间不足') == true;
        final canGoToSettings =
            isInstallPermissionError || isStoragePermissionError;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  CupertinoIcons.exclamationmark_circle_fill,
                  color: Colors.red.shade600,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    progress.errorMessage ?? '下载失败',
                    style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                      color: Colors.red.shade600,
                    ),
                  ),
                ),
              ],
            ),
            if (canGoToSettings) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  await controller.openInstallPermissionSettings();
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.orange.withOpacity(0.3)),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.gear_solid,
                        size: 16,
                        color: Colors.orange.shade700,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isStoragePermissionError
                              ? '前往系统设置开启存储权限'
                              : '前往系统设置开启安装权限',
                          style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                            color: Colors.orange.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        CupertinoIcons.arrow_up_right,
                        size: 14,
                        color: Colors.orange.shade700,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (!canGoToSettings &&
                !isSpaceError &&
                controller.updateInfo?.websiteUrl != null) ...[
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final url = controller.updateInfo!.websiteUrl!;
                  if (url.trim().isEmpty) {
                    ToastUtil.show('暂未开放');
                    return;
                  }
                  if (await canLaunchUrl(Uri.parse(url))) {
                    await launchUrl(
                      Uri.parse(url),
                      mode: LaunchMode.externalApplication,
                    );
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: AppColors.primary.withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        CupertinoIcons.globe,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '前往官网下载',
                          style: AppTextStyle.AppTextStyle.bodySmall.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Icon(
                        CupertinoIcons.arrow_up_right,
                        size: 14,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        );
    }
  }

  Widget _buildButtonSection() {
    return Container(
      padding: const EdgeInsets.all(20),
      child: Obx(() => _buildButtons()),
    );
  }

  Widget _buildButtons() {
    final progress = controller.downloadProgress.value;
    final isForce = controller.updateInfo?.isForce ?? false;

    return Column(
      children: [
        _buildActionButton(progress),
        if (!isForce && progress.status == DownloadStatus.idle) ...[
          const SizedBox(height: 10),
          _buildCancelButton(),
        ],
      ],
    );
  }

  Widget _buildActionButton(DownloadProgress progress) {
    String text;
    VoidCallback? onPressed;

    switch (progress.status) {
      case DownloadStatus.idle:
        text = '立即更新';
        onPressed = () {
          HapticFeedback.mediumImpact();
          controller.startDownload();
        };
        break;

      case DownloadStatus.resolving:
      case DownloadStatus.downloading:
        text = '下载中...';
        onPressed = null;
        break;

      case DownloadStatus.completed:
        text = '安装';
        onPressed = () {
          HapticFeedback.mediumImpact();
          controller.installUpdate();
        };
        break;

      case DownloadStatus.failed:
        final isInstallPermissionError =
            progress.errorMessage?.contains('安装权限') == true ||
            progress.errorMessage?.contains('REQUEST_INSTALL_PACKAGES') == true;
        final hasDownloadedFile = progress.filePath != null;

        if (isInstallPermissionError && hasDownloadedFile) {
          text = '重试安装';
          onPressed = () {
            HapticFeedback.mediumImpact();
            controller.installUpdate();
          };
        } else {
          text = '重试';
          onPressed = () {
            HapticFeedback.mediumImpact();
            controller.reset();
            controller.startDownload();
          };
        }
        break;
    }

    return GestureDetector(
      onTap: onPressed,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: onPressed == null
              ? null
              : LinearGradient(
                  colors: [
                    AppColors.primary,
                    AppColors.primary.withOpacity(0.8),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
          color: onPressed == null
              ? AppColors.textSecondary.withOpacity(0.3)
              : null,
          borderRadius: BorderRadius.circular(12),
          boxShadow: onPressed == null
              ? null
              : [
                  BoxShadow(
                    color: AppColors.primary.withOpacity(0.3),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (progress.status == DownloadStatus.resolving ||
                progress.status == DownloadStatus.downloading)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              ),
            if (progress.status == DownloadStatus.idle)
              const Padding(
                padding: EdgeInsets.only(right: 8),
                child: Icon(
                  CupertinoIcons.download_circle,
                  color: Colors.white,
                  size: 20,
                ),
              ),
            Text(
              text,
              style: AppTextStyle.AppTextStyle.bodyLarge.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCancelButton() {
    return GestureDetector(
      onTap: () {
        HapticFeedback.lightImpact();
        Get.back();
      },
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          '稍后更新',
          style: AppTextStyle.AppTextStyle.bodyMedium.copyWith(
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w500,
          ),
          textAlign: TextAlign.center,
        ),
      ),
    );
  }

  String _formatBytes(int bytes, int totalBytes) {
    if (totalBytes <= 0) return '';
    final mb = bytes / 1024 / 1024;
    final totalMb = totalBytes / 1024 / 1024;
    return '${mb.toStringAsFixed(1)}MB / ${totalMb.toStringAsFixed(1)}MB';
  }
}
