import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../design/colors/color_font.dart';
import '../../../design/theme/theme_manager.dart';
import '../../../common/liquid_glass_widget.dart';
import '../controllers/qrcode_controller.dart';

class QrcodeView extends GetView<QrcodeController> {
  const QrcodeView({super.key});

  Widget _buildScannerOverlay(BoxConstraints constraints) {
    final width = constraints.maxWidth * 0.7;
    final height = width;

    return Stack(
      children: [
        Container(color: Colors.black.withOpacity(0.5)),
        Align(
          alignment: Alignment.center,
          child: Container(
            width: width,
            height: height,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.white, width: 2),
              borderRadius: BorderRadius.circular(16),
              color: Colors.transparent,
            ),
          ),
        ),
        Positioned(
          bottom: 100,
          left: 0,
          right: 0,
          child: const Center(
            child: Text(
              '请将二维码置于框内扫描',
              style: TextStyle(color: Colors.white, fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        systemOverlayStyle:
            ThemeManager.systemUiOverlayStyleWithStatusBarForeground(
              Brightness.light,
            ),
        foregroundColor: Colors.white,
        leadingWidth: 56,
        leading: const Center(
          child: LiquidGlassBackButton(color: Colors.white),
        ),
        title: const Text('扫描二维码'),
        backgroundColor: AppColors.transparent,
        actions: [_buildFlashlightBtn(context)],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              MobileScanner(
                controller: controller.scannerController,
                fit: BoxFit.cover,
                onDetect: controller.onDetect,
              ),
              _buildScannerOverlay(constraints),
            ],
          );
        },
      ),
    );
  }

  // 灯光按钮
  Widget _buildFlashlightBtn(BuildContext context) {
    return ValueListenableBuilder<MobileScannerState>(
      valueListenable: controller.scannerController,
      builder: (context, state, child) {
        if (!state.isInitialized || !state.isRunning) {
          return const SizedBox.shrink();
        }

        switch (state.torchState) {
          case TorchState.auto:
            return LiquidGlassButton(
              isNavigationAction: true,
              semanticLabel: '切换闪光灯',
              sfSymbol: 'flash.auto.fill',
              icon: Icons.flash_auto_rounded,
              iconColor: Colors.white,
              onTap: () async {
                await controller.scannerController.toggleTorch();
              },
            );
          case TorchState.off:
            return LiquidGlassButton(
              isNavigationAction: true,
              semanticLabel: '开启闪光灯',
              sfSymbol: 'flashlight.off.fill',
              icon: Icons.flashlight_off_rounded,
              iconColor: Colors.white,
              onTap: () async {
                await controller.scannerController.toggleTorch();
              },
            );
          case TorchState.on:
            return LiquidGlassButton(
              isNavigationAction: true,
              semanticLabel: '关闭闪光灯',
              sfSymbol: 'flashlight.on.fill',
              icon: Icons.flashlight_on_rounded,
              iconColor: Colors.white,
              onTap: () async {
                await controller.scannerController.toggleTorch();
              },
            );
          case TorchState.unavailable:
            return const SizedBox.square(
              dimension: 48.0,
              child: Icon(Icons.no_flash, color: Colors.grey),
            );
        }
      },
    );
  }
}
