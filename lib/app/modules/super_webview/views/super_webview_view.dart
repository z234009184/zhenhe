import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import '../../../common/liquid_glass_widget.dart';

import '../../../common/loading_widget.dart';
import '../../../common/empty_widget.dart';
import '../../../design/colors/color_font.dart';
import '../controllers/super_webview_controller.dart';
import '../utils/webview_ad_blocker.dart';

/// 超级强大的WebView页面
/// 功能包括：广告拦截、图片保存、完整日志、豆瓣拦截、长按菜单等
class SuperWebviewView extends GetView<SuperWebviewController> {
  const SuperWebviewView({super.key});

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, result) async {
        if (didPop) return;

        // 检查是否可以返回上一页
        if (await controller.webViewController?.canGoBack() == true) {
          controller.goBack();
        } else {
          Get.back();
        }
      },
      child: Scaffold(
        appBar: _buildAppBar(),
        body: _buildBody(),
        bottomNavigationBar: _buildBottomBar(),
      ),
    );
  }

  /// 构建应用栏
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      title: Obx(
        () => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              controller.webTitle.value.isEmpty
                  ? '加载中...'
                  : controller.webTitle.value,
              style: const TextStyle(fontSize: 16),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (controller.currentUrl.value.isNotEmpty)
              Text(
                _formatUrl(controller.currentUrl.value),
                style: const TextStyle(fontSize: 12, color: Colors.grey),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
          ],
        ),
      ),
      leadingWidth: 56,
      leading: Center(
        child: LiquidGlassBackButton(
          onTap: () async {
            HapticFeedback.lightImpact();
            await controller.goBack();
          },
        ),
      ),
      actions: [
        // 安全指示器
        Obx(
          () => controller.isSecure.value
              ? Icon(Icons.lock, color: AppColors.primary, size: 20)
              : Icon(Icons.lock_open, color: AppColors.primary, size: 20),
        ),
        const SizedBox(width: 8),

        // 屏幕旋转
        if (GetPlatform.isMobile)
          Obx(
            () => LiquidGlassButton(
              isNavigationAction: true,
              semanticLabel: controller.isLandscape.value ? '恢复竖屏' : '旋转屏幕',
              icon: Icons.screen_rotation_rounded,
              sfSymbol: controller.isLandscape.value
                  ? 'screen.rotation'
                  : 'rotate.right',
              onTap: controller.rotateScreen,
            ),
          ),

        // 更多选项
        PopupMenuButton<String>(
          color: AppColors.cardBackground,
          icon: const Icon(Icons.more_vert),
          onSelected: _handleMenuAction,
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'refresh',
              child: ListTile(
                leading: Icon(Icons.refresh),
                title: Text('刷新'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'forward',
              child: ListTile(
                leading: Icon(Icons.arrow_forward_ios),
                title: Text('前进'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'external',
              child: ListTile(
                leading: Icon(Icons.open_in_browser),
                title: Text('外部浏览器打开'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'info',
              child: ListTile(
                leading: Icon(Icons.info_outline),
                title: Text('页面信息'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
            const PopupMenuItem(
              value: 'clear_cache',
              child: ListTile(
                leading: Icon(Icons.clear_all),
                title: Text('清除缓存'),
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 构建主体内容
  Widget _buildBody() {
    return controller.obx(
      (state) => Column(
        children: [
          // 加载进度条
          Obx(
            () => controller.isLoading.value
                ? LinearProgressIndicator(
                    minHeight: 3,
                    value: controller.loadProgress.value / 100,
                    backgroundColor: AppColors.background,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  )
                : const SizedBox.shrink(),
          ),

          // WebView内容
          Expanded(
            child: InAppWebView(
              initialSettings: _getWebViewSettings(),
              initialUserScripts: WebviewAdBlocker.initialUserScripts,
              onWebViewCreated: controller.onWebViewCreated,
              onLoadStart: controller.onLoadStart,
              onLoadStop: controller.onLoadStop,
              onProgressChanged: controller.onProgressChanged,
              onLoadError: controller.onLoadError,
              onLoadHttpError: controller.onLoadHttpError,
              shouldInterceptRequest: controller.shouldInterceptRequest,
              shouldOverrideUrlLoading: controller.shouldOverrideUrlLoading,
              onPermissionRequest: controller.onPermissionRequest,
              onConsoleMessage: controller.onConsoleMessage,
              onReceivedServerTrustAuthRequest: (controller, challenge) async {
                // SSL证书处理
                return ServerTrustAuthResponse(
                  action: ServerTrustAuthResponseAction.PROCEED,
                );
              },
              onReceivedClientCertRequest: (controller, challenge) async {
                // 客户端证书处理
                return ClientCertResponse(
                  certificatePath: '',
                  certificatePassword: '',
                  keyStoreType: 'PKCS12',
                  action: ClientCertResponseAction.CANCEL,
                );
              },
              onReceivedHttpAuthRequest: (controller, challenge) async {
                // HTTP认证处理
                return HttpAuthResponse(action: HttpAuthResponseAction.CANCEL);
              },
              onDownloadStartRequest: controller.onDownloadStartRequest,
            ),
          ),
        ],
      ),
      onError: (error) => EmptyWidget(
        onPressed: () async {
          if (controller.currentUrl.value.isNotEmpty) {
            await controller.loadUrl(controller.currentUrl.value);
          } else if (controller.initialUrl.isNotEmpty) {
            await controller.loadUrl(controller.initialUrl);
          }
        },
      ),
      onLoading: const LoadingWidget(),
    );
  }

  /// 构建底部栏
  Widget? _buildBottomBar() {
    return Obx(() {
      // 只在有统计信息时显示底部栏
      if (controller.blockedAdsCount.value > 0 ||
          controller.totalRequests.value > 0) {
        return Container(
          height: 40,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            color: AppColors.background,
            border: Border(top: BorderSide(color: AppColors.divider)),
          ),
          child: Row(
            children: [
              // 广告拦截统计
              if (controller.blockedAdsCount.value > 0) ...[
                Icon(Icons.block, size: 16, color: AppColors.error),
                const SizedBox(width: 4),
                Text(
                  '已拦截 ${controller.blockedAdsCount.value} 个广告',
                  style: TextStyle(fontSize: 12, color: AppColors.error),
                ),
                const SizedBox(width: 16),
              ],

              // 请求统计
              Icon(Icons.network_check, size: 16, color: AppColors.primary),
              const SizedBox(width: 4),
              Text(
                '总请求 ${controller.totalRequests.value}',
                style: TextStyle(fontSize: 12, color: AppColors.primary),
              ),

              const Spacer(),

              // 加载状态
              if (controller.isLoading.value) ...[
                SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${controller.loadProgress.value}%',
                  style: TextStyle(fontSize: 12, color: AppColors.secondary),
                ),
              ],
            ],
          ),
        );
      }
      return const SizedBox.shrink();
    });
  }

  /// 获取WebView设置
  InAppWebViewSettings _getWebViewSettings() {
    return InAppWebViewSettings(
      // 基础设置
      javaScriptEnabled: true,
      domStorageEnabled: true,
      databaseEnabled: true,

      // 缓存设置
      cacheEnabled: true,
      clearCache: false,

      // 媒体设置
      mediaPlaybackRequiresUserGesture: false,
      allowsInlineMediaPlayback: true,
      allowsPictureInPictureMediaPlayback: true,

      // 安全设置
      allowsLinkPreview: true,
      isFraudulentWebsiteWarningEnabled: true,

      // 用户体验设置
      supportZoom: false,
      displayZoomControls: false,
      builtInZoomControls: false,

      // 网络设置
      useShouldInterceptRequest: true,
      useShouldOverrideUrlLoading: true,
      useOnLoadResource: true,

      // 上下文菜单
      disableContextMenu: false,

      // 权限设置
      geolocationEnabled: true,

      // 调试设置 - 在flutter_inappwebview 6.x中已移除此参数

      // 其他设置
      transparentBackground: false,
      disableVerticalScroll: false,
      disableHorizontalScroll: false,

      // Android特定设置
      useHybridComposition: true,
      useWideViewPort: true,
      loadWithOverviewMode: true,

      // iOS特定设置
      allowsBackForwardNavigationGestures: true,
      allowsAirPlayForMediaPlayback: true,

      // 内容设置
      preferredContentMode: UserPreferredContentMode.RECOMMENDED,

      // 滚动设置
      verticalScrollBarEnabled: true,
      horizontalScrollBarEnabled: true,

      // 选择设置
      disableLongPressContextMenuOnLinks: false,

      // 网络超时
      initialScale: 100,

      // 字体设置
      minimumFontSize: 8,

      // 视频设置 - 在flutter_inappwebview 6.x中已移除此参数

      // 下载设置
      useOnDownloadStart: true,

      // 历史记录
      incognito: false,

      // 滚动条
      scrollBarStyle: ScrollBarStyle.SCROLLBARS_INSIDE_OVERLAY,

      // 文本选择
      disableDefaultErrorPage: false,

      // 混合内容
      mixedContentMode: MixedContentMode.MIXED_CONTENT_COMPATIBILITY_MODE,

      // 安全浏览
      safeBrowsingEnabled: true,

      // 第三方Cookie
      thirdPartyCookiesEnabled: true,

      // 硬件加速
      hardwareAcceleration: true,

      // 网络状态
      supportMultipleWindows: false,

      // 正则表达式
      regexToCancelSubFramesLoading: null,

      // 资源自定义方案
      resourceCustomSchemes: [],

      // 在广告脚本执行前拦截资源，避免只依赖平台回调。
      contentBlockers: WebviewAdBlocker.contentBlockers,

      // 首选语言 - 在flutter_inappwebview 6.x中已移除此参数

      // 应用缓存
      appCachePath: null,

      // 数据目录 - 在flutter_inappwebview 6.x中已移除此参数
    );
  }

  /// 格式化URL显示
  String _formatUrl(String url) {
    try {
      final uri = Uri.parse(url);
      return uri.host;
    } catch (e) {
      return url.length > 30 ? '${url.substring(0, 30)}...' : url;
    }
  }

  /// 处理菜单操作
  void _handleMenuAction(String action) {
    HapticFeedback.lightImpact();

    switch (action) {
      case 'refresh':
        controller.reload();
        break;
      case 'forward':
        controller.goForward();
        break;
      case 'external':
        controller.openInExternalBrowser();
        break;
      case 'info':
        controller.showPageInfo();
        break;
      case 'clear_cache':
        _showClearCacheDialog();
        break;
    }
  }

  /// 显示清除缓存对话框
  void _showClearCacheDialog() {
    Get.dialog(
      AlertDialog(
        title: const Text('清除缓存'),
        content: const Text('确定要清除WebView缓存吗？这将删除所有已保存的网页数据。'),
        actions: [
          TextButton(onPressed: () => Get.back(), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Get.back();
              controller.clearCache();
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}
