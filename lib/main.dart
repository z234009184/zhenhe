import 'package:adaptive_platform_ui/adaptive_platform_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'app/common/keyboard_dismiss_wrapper.dart';
import 'app/design/glass/app_glass_ui.dart';
import 'app/routes/app_pages.dart';
import 'app/design/theme/app_appearance_scope.dart';
import 'app/design/theme/theme.dart';
import 'app/design/theme/theme_manager.dart';
import 'app/utils/performance_monitor.dart';
import 'app/utils/app_util.dart';
import 'app_session.dart';
import 'app/services/shortplay/shortplay_resume_navigation.dart';

void main() async {
  await initServices();

  // 初始化 iOS 版本检测（用于判断是否启用原生液态玻璃效果）
  await AppUtil.initIOSVersionCheck();

  // 原生 iOS 26 不加载 Flutter 着色器；其余平台暂不预热未使用的 premium 着色器。
  if (!AppGlassPlatform.useNative) {
    await LiquidGlassWidgets.initialize(warmUpMode: GlassWarmUpMode.never);
  }

  // 初始化主题管理器
  ThemeManager.init();

  // 启用性能监控（仅在调试模式下）
  if (kDebugMode) {
    PerformanceMonitor.enable();
  }

  runApp(
    Obx(() {
      final appWidget = GetMaterialApp(
        debugShowCheckedModeBanner: false,
        defaultTransition: Transition.native,
        opaqueRoute: Get.isOpaqueRouteDefault,
        popGesture: Get.isPopGestureEnable,
        supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        title: 'Danbo',
        theme: AppTheme.theme(),
        darkTheme: AppTheme.theme(),
        themeMode: ThemeManager.currentBrightness.value == Brightness.dark
            ? ThemeMode.dark
            : ThemeMode.light,
        getPages: AppPages.routes,
        initialRoute: app.supabase.client.auth.currentUser == null
            ? Routes.LOGIN
            : Routes.ROOT,
        unknownRoute: AppPages.routes.first,
        useInheritedMediaQuery: kReleaseMode ? false : true,
        routingCallback: (routing) {
          app.currentRoute.value = routing?.current ?? Routes.ROOT;
          ShortplayResumeNavigation.routeReady(routing?.current);
        },
        navigatorObservers: [FlutterSmartDialog.observer],
        builder: (context, child) {
          // 固定工具栏必须与 GetX Navigator 同树；SmartDialog 外层 Overlay 保持在其上方。
          final navigatorChild = AppGlassPlatform.useNative && child != null
              ? AdaptiveToolbarHost(child: child)
              : child;
          final smartDialogChild = FlutterSmartDialog.init()(
            context,
            navigatorChild,
          );
          return AppAppearanceScope(
            brightness: ThemeManager.currentBrightness.value,
            systemUiOverlayStyle: ThemeManager.systemUiOverlayStyle,
            child: KeyboardDismissWrapper(child: smartDialogChild),
          );
        },
      );
      if (AppGlassPlatform.useNative) return appWidget;
      return LiquidGlassWidgets.wrap(
        child: appWidget,
        theme: AppGlassTheme.data,
        brightnessResolver: Theme.maybeBrightnessOf,
      );
    }),
  );
}
