import 'package:zhenhe/app/common/loading_widget.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../common/liquid_glass_widget.dart';

import '../../../common/empty_widget.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/webpage_controller.dart';
import 'package:webview_flutter/webview_flutter.dart';

class WebpageView extends GetView<WebpageController> {
  const WebpageView({super.key});
  @override
  Widget build(BuildContext context) {
    return GetBuilder<WebpageController>(
      builder: (controller) {
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (bool didPop, result) async {
            if (didPop) {
              return;
            }
            // 检查是否可以返回上一页
            bool canGoBack = await controller.webViewController.canGoBack();
            if (canGoBack) {
              // 如果可以返回上一页，则返回上一页
              controller.webViewController.goBack();
              return; // 阻止页面关闭
            }
            // 如果不能返回上一页，则关闭当前页面
            Get.back();
            return; // 允许页面关闭
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(controller.webTitle),
              leadingWidth: 56,
              leading: Center(
                child: LiquidGlassBackButton(
                  onTap: () async {
                    // 检查是否可以返回上一页
                    bool canGoBack = await controller.webViewController
                        .canGoBack();
                    if (canGoBack) {
                      // 如果可以返回上一页，则返回上一页
                      controller.webViewController.goBack();
                    } else {
                      // 如果不能返回上一页，则关闭当前页面
                      Get.back();
                    }
                  },
                ),
              ),
              actions: <Widget>[
                LiquidGlassButton(
                  isNavigationAction: true,
                  semanticLabel: controller.isLandscape ? '恢复竖屏' : '旋转屏幕',
                  sfSymbol: controller.isLandscape
                      ? 'screen.rotation'
                      : 'rotate.right',
                  icon: controller.isLandscape
                      ? Icons.screen_rotation_rounded
                      : Icons.rotate_right_rounded,
                  onTap: controller.rotate,
                ),
                LiquidGlassButton(
                  isNavigationAction: true,
                  semanticLabel: '在浏览器中打开',
                  sfSymbol: 'link.circle.fill',
                  icon: Icons.open_in_browser_rounded,
                  onTap: controller.openExternal,
                ),
              ],
            ),
            body: controller.obx(
              (state) =>
                  WebViewWidget(controller: controller.webViewController),
              onError: (error) => EmptyWidget(
                onPressed: () async {
                  String? url = await controller.webViewController.currentUrl();
                  if (url == null) return;
                  controller.loadRequest(url);
                },
              ),
              onLoading: const LoadingWidget(),
            ),
          ),
        );
      },
    );
  }
}
