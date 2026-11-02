import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'app/common/keyboard_dismiss_wrapper.dart';
import 'app/routes/app_pages.dart';
import 'app/design/theme/app_appearance_scope.dart';
import 'app/design/theme/theme.dart';
import 'app/design/theme/theme_manager.dart';
import 'app/utils/performance_monitor.dart';
import 'app_session.dart';
import 'app/services/shortplay/shortplay_resume_navigation.dart';

void main() async {
  await initServices();

  // 初始化主题管理器
  ThemeManager.init();

  // 启用性能监控（仅在调试模式下）
  if (kDebugMode) {
    PerformanceMonitor.enable();
  }

  runApp(
    Obx(() {
      return GetMaterialApp(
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
        title: '帧盒文音',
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
          final smartDialogChild = FlutterSmartDialog.init()(context, child);
          return AppAppearanceScope(
            brightness: ThemeManager.currentBrightness.value,
            systemUiOverlayStyle: ThemeManager.systemUiOverlayStyle,
            child: KeyboardDismissWrapper(child: smartDialogChild),
          );
        },
      );
    }),
  );
}
