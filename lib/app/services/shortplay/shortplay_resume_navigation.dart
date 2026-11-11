import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

import '../../../app_session.dart';
import '../capability/app_capability.dart';
import '../../common/ios26_dialog.dart';
import '../../common/video_player/player_controller.dart';
import '../playback/playback_resume_card_service.dart';
import '../playback/playback_resume_navigation.dart';
import '../playback/video_resume_card_source.dart';
import '../../modules/shortplay/controllers/shortplay_player_route_controller.dart';
import '../../routes/app_pages.dart';
import 'shortplay_library_service.dart';
import 'shortplay_platform_policy.dart';
import 'shortplay_resume_card_service.dart';

/// 将系统入口接回已有路由，不让系统卡片持有播放器。
abstract final class ShortplayResumeNavigation {
  static const _permissionDecisionKey = 'shortplay_resume_permission_v1';

  static Future<void> register() async {
    if (!ShortplayResumeCardService.supported ||
        Get.isRegistered<ShortplayResumeCardService>()) {
      return;
    }
    // 短剧能力关闭时不注册续播卡片，避免向共享容器写入短剧数据。
    if (!app.capabilityAllows(AppCapability.shortplay)) return;
    final bridge = MethodChannelShortplayResumeCard();
    final library = Get.find<ShortplayLibraryService>();
    final core = Get.put(
      PlaybackResumeCardService(
        bridge: bridge,
        store: StorageResumeCardIndexStore(app.storage),
        sources: [
          ShortplayResumeCardService.source(library),
          VideoResumeCardSource.source(app.historyService),
        ],
        onNotice: (value) => SmartDialog.showToast(value),
        navigate: (target, isCurrent) async {
          final shortplay = target.kind == 'shortplay';
          if (shortplay && !ShortplayPlatformPolicy.isEnabled()) {
            SmartDialog.showToast('当前版本暂未开放新短剧入口');
            return;
          }
          if (Get.isRegistered<ShortplayPlayerRouteController>()) {
            await Get.find<ShortplayPlayerRouteController>()
                .closeForResumeNavigation();
          }
          if (Get.isRegistered<PlayerController>()) {
            await Get.find<PlayerController>().closeForResumeNavigation();
          }
          if (!isCurrent()) return;
          final route = shortplay
              ? Routes.SHORTPLAY_PLAYER
              : Routes.VIDEO_DETAIL;
          final arguments = shortplay
              ? ShortplayResumeCardService.request(target)
              : VideoResumeCardSource.movie(target);
          if (!await PlaybackResumeNavigation.leaveCurrentPlayer(
            playerRoutes: {Routes.SHORTPLAY_PLAYER, Routes.VIDEO_DETAIL},
            fallbackRoute: Routes.ROOT,
            isCurrent: isCurrent,
          )) {
            return;
          }
          final pushed = Get.toNamed<void>(route, arguments: arguments);
          unawaited(
            pushed?.catchError((Object _) {
              SmartDialog.showToast('继续观看打开失败，请从观看记录重试');
            }),
          );
        },
        requestPermission: () async {
          if (defaultTargetPlatform == TargetPlatform.android &&
              !await bridge.available()) {
            final decision = app.storage.read(_permissionDecisionKey);
            if (decision == false) return false;
            if (decision != true) {
              if (WidgetsBinding.instance.lifecycleState != null &&
                  WidgetsBinding.instance.lifecycleState !=
                      AppLifecycleState.resumed) {
                return false;
              }
              final context = Get.context;
              if (context == null || !context.mounted) return false;
              final confirmed = await showIOS26ConfirmDialog(
                context: context,
                title: '开启继续观看通知',
                content: '允许通知后，影视或短剧在普通后台暂停时会显示片名、观看进度和继续播放入口，点击即可返回观看。',
                confirmText: '继续',
                cancelText: '暂不开启',
              );
              await app.storage.write(_permissionDecisionKey, confirmed);
              if (!confirmed) return false;
            }
          }
          return bridge.requestPermission();
        },
      ),
      permanent: true,
    );
    Get.put<MethodChannelShortplayResumeCard>(bridge, permanent: true);
    final cards = Get.put(
      ShortplayResumeCardService(
        library: library,
        bridge: bridge,
        sharedCore: core,
        navigate: (_, __) async {},
      ),
      permanent: true,
    );
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      await bridge.queryExternalPlayback();
    } else {
      bridge.externalPlayback.value = false;
    }
    await cards.initialize();
  }

  static void routeReady(String? route) {
    if ((route == Routes.LOGIN || route == Routes.APP_LOCK) &&
        Get.isRegistered<ShortplayResumeCardService>()) {
      Get.find<ShortplayResumeCardService>().setNavigationReady(false);
      return;
    }
    if ((route != Routes.ROOT &&
            route != Routes.SHORTPLAY_PLAYER &&
            route != Routes.VIDEO_DETAIL) ||
        !Get.isRegistered<ShortplayResumeCardService>()) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (Get.currentRoute == route &&
          Get.isRegistered<ShortplayResumeCardService>()) {
        Get.find<ShortplayResumeCardService>().setNavigationReady();
      }
    });
  }
}
