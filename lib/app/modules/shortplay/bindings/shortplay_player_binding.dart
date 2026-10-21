import 'package:flutter/foundation.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import 'package:get/get.dart';
import 'package:danbo_shortplay_native/danbo_shortplay_native.dart';
import '../../../data/shortplay/shortplay_models.dart';
import '../../../data/shortplay/shortplay_playback_record.dart';
import '../../../services/shortplay/shortplay_library_service.dart';
import '../../../services/shortplay/shortplay_resume_card_service.dart';
import '../../../services/shortplay/shortplay_cache_service.dart';
import '../controllers/shortplay_player_route_controller.dart';

class ShortplayPlayerBinding extends Bindings {
  @override
  void dependencies() {
    final args = Get.arguments;
    Get.lazyPut<ShortplayPlayerRouteController>(
      () => ShortplayPlayerRouteController(
        series: args is ShortplaySeries
            ? args
            : args is ShortplayPlayerRequest
            ? args.series
            : null,
        request: args is ShortplayPlayerRequest ? args : null,
        prewarmNative:
            ShortplayPlatformPolicy.supportsNativePrewarm(
              platform: defaultTargetPlatform,
              isWeb: kIsWeb,
            )
            ? MethodChannelShortplayPrewarm()
            : null,
        cache: Get.isRegistered<ShortplayCacheService>()
            ? Get.find<ShortplayCacheService>()
            : null,
        library: Get.isRegistered<ShortplayLibraryService>()
            ? Get.find<ShortplayLibraryService>()
            : null,
        resumeCards: Get.isRegistered<ShortplayResumeCardService>()
            ? Get.find<ShortplayResumeCardService>()
            : null,
      ),
    );
  }
}
