import 'package:zhenhe/app/common/loading_widget.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../design/components/zh_icon_button.dart';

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
                child: ZhIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: '返回',
                  onPressed: () async {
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
                ZhIconButton(
                  tooltip: controller.isLandscape ? '恢复竖屏' : '旋转屏幕',
                  icon: controller.isLandscape
                      ? Icons.screen_rotation_rounded
                      : Icons.rotate_right_rounded,
                  onPressed: controller.rotate,
                ),
                ZhIconButton(
                  tooltip: '在浏览器中打开',
                  icon: Icons.open_in_browser_rounded,
                  onPressed: controller.openExternal,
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
