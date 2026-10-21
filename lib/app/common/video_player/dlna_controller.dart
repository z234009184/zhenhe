import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_to_airplay/flutter_to_airplay.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../design/colors/app_colors.dart';
import '../../design/typography/app_text_styles.dart';
import '../../services/casting/cast_models.dart';
import '../../utils/toast_util.dart';

/// 统一投屏弹窗控制器，协议和会话状态由 CastService 持有。
class DLNAController extends GetxController {
  CastMediaRequest? _media;
  Future<void> Function()? _pauseLocal;
  Future<void> Function()? _resumeLocal;
  Future<void> Function()? _switchToSystemPlayer;
  bool _isSystemPlayer = false;
  bool _airPlayPickerVisible = false;

  Future<void> open({
    required CastMediaRequest media,
    Future<void> Function()? pauseLocal,
    Future<void> Function()? resumeLocal,
    Future<void> Function()? switchToSystemPlayer,
    required bool isSystemPlayer,
  }) async {
    _media = media;
    _pauseLocal = pauseLocal;
    _resumeLocal = resumeLocal;
    _switchToSystemPlayer = switchToSystemPlayer;
    _isSystemPlayer = isSystemPlayer;
    unawaited(app.castService.startDiscovery());
    final context = Get.context;
    if (context == null) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => _buildDialog(),
    );
    await app.castService.closeDiscovery();
  }

  Widget _buildDialog() {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420, maxHeight: 640),
        decoration: BoxDecoration(
          color: AppColors.cardBackground,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.1),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHeader(),
            if (GetPlatform.isIOS) _buildAirPlaySection(),
            if (GetPlatform.isIOS) _buildSectionDivider(),
            Expanded(child: _buildDeviceList()),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.05),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Row(
        children: [
          Icon(Icons.cast, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '投屏设备',
                  style: AppTextStyles.headlineSmall.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  '手机与电视需要连接同一网络',
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '关闭投屏设备选择',
            onPressed: Get.back,
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildAirPlaySection() {
    return GetBuilder<DLNAController>(
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Material(
          color: AppColors.background,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _isSystemPlayer ? null : _prepareAirPlay,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _isSystemPlayer
                        ? AirPlayRoutePickerView(
                            width: 44,
                            height: 44,
                            prioritizesVideoDevices: true,
                            tintColor: AppColors.primary,
                            activeTintColor: AppColors.primary,
                            onShowPickerView: () {
                              _airPlayPickerVisible = true;
                              update();
                            },
                            onClosePickerView: () {
                              _airPlayPickerVisible = false;
                              update();
                            },
                          )
                        : Icon(Icons.airplay, color: AppColors.primary),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AirPlay',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _isSystemPlayer
                              ? (_airPlayPickerVisible
                                    ? '正在显示系统设备列表'
                                    : '点击左侧图标选择 Apple 设备')
                              : '切换到系统播放器后使用 AirPlay',
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!_isSystemPlayer) const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _prepareAirPlay() async {
    final confirmed = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('切换播放器'),
        content: const Text('AirPlay 需要使用 iOS 系统播放器。切换时会保留当前地址、剧集和播放进度。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('切换'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _switchToSystemPlayer?.call();
      _isSystemPlayer = true;
      update();
      ToastUtil.show('已切换，请点击 AirPlay 图标选择设备');
    } catch (_) {
      ToastUtil.show('切换系统播放器失败');
    }
  }

  Widget _buildSectionDivider() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          const Expanded(child: Divider()),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              '其他投屏设备',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.textSecondary,
              ),
            ),
          ),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }

  Widget _buildDeviceList() {
    return Obx(() {
      final service = app.castService;
      final devices = service.devices;
      if (devices.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (service.state.value == CastSessionState.discovering)
                  CircularProgressIndicator(color: AppColors.primary)
                else
                  const Icon(Icons.tv_off_outlined, size: 38),
                const SizedBox(height: 12),
                Text(service.statusMessage.value, textAlign: TextAlign.center),
                if (service.state.value == CastSessionState.failed) ...[
                  const SizedBox(height: 10),
                  TextButton.icon(
                    onPressed: service.startDiscovery,
                    icon: const Icon(Icons.refresh),
                    label: const Text('重新搜索'),
                  ),
                ],
              ],
            ),
          ),
        );
      }
      return ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: devices.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, index) => _buildDeviceItem(devices[index]),
      );
    });
  }

  Widget _buildDeviceItem(CastDevice device) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(14),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        leading: Icon(Icons.tv, color: AppColors.primary),
        title: Text(device.name),
        subtitle: Text(
          device.provider == CastProviderKind.androidJupnp
              ? '增强兼容模式'
              : 'DLNA 兼容模式',
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _cast(device),
      ),
    );
  }

  Future<void> _cast(CastDevice device) async {
    final media = _media;
    if (media == null) return;
    HapticFeedback.lightImpact();
    final success = await app.castService.startCast(
      device,
      media,
      pauseLocal: _pauseLocal,
      resumeLocal: _resumeLocal,
    );
    if (success) {
      ToastUtil.show('投屏已开始');
      Get.back();
    } else {
      ToastUtil.show(app.castService.statusMessage.value);
    }
  }

  Widget _buildFooter() {
    return Obx(() {
      final diagnostic = app.castService.latestDiagnostic;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Row(
          children: [
            Expanded(
              child: Text(
                app.castService.statusMessage.value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (diagnostic != null)
              TextButton.icon(
                onPressed: () async {
                  await Clipboard.setData(
                    ClipboardData(text: diagnostic.summary),
                  );
                  ToastUtil.show('诊断摘要已复制');
                },
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('复制诊断'),
              ),
            if (app.castService.hasActiveSession)
              TextButton(
                onPressed: () async {
                  await app.castService.stopCast();
                  await app.castService.startDiscovery();
                },
                child: const Text('停止投屏'),
              ),
          ],
        ),
      );
    });
  }
}
