import 'package:get/get.dart';

import '../../../services/capability/app_capability.dart';
import '../../../services/capability/capability_service.dart';
import '../../../services/capability/capability_resolver.dart';
import '../../home/bindings/home_binding.dart';
import '../../home/controllers/home_controller.dart';
import '../../live/bindings/live_binding.dart';
import '../../live/controllers/live_controller.dart';
import '../../../services/shortplay/shortplay_platform_policy.dart';
import '../../local_player/bindings/local_player_home_binding.dart';
import '../../media/bindings/media_binding.dart';
import '../../shortplay/bindings/shortplay_catalog_binding.dart';
import '../controllers/root_controller.dart';
import '../models/root_tab_destination.dart';

class RootBinding extends Bindings {
  @override
  void dependencies() {
    final capabilities = Get.isRegistered<CapabilityService>()
        ? Get.find<CapabilityService>()
        : null;
    if (!Get.isRegistered<RootController>()) {
      Get.put(
        RootController(
          tabs: buildRootTabIds(caps: capabilities?.snapshot.value),
          followCapability: true,
        ),
      );
    }
    registerTabDependencies(capabilities?.snapshot.value);
  }

  /// 首次进入与能力刷新共用注册入口；必须在根控制器注册后、页面可见前调用。
  static void registerTabDependencies(CapabilitySnapshot? snapshot) {
    bool allows(AppCapability capability) =>
        snapshot?.allows(capability) ?? true;

    if (allows(AppCapability.shortplay) &&
        ShortplayPlatformPolicy.isEnabled()) {
      ShortplayCatalogBinding().dependencies();
    }
    if (allows(AppCapability.mediaReading) ||
        allows(AppCapability.mediaMusic)) {
      MediaBinding().dependencies();
    }
    if (allows(AppCapability.localPlayer)) {
      LocalPlayerHomeBinding().dependencies();
    }
    if ((snapshot?.allows(AppCapability.moviesHome) ?? true) &&
        !Get.isRegistered<HomeController>()) {
      HomeBinding().dependencies();
    }
    if ((snapshot?.allows(AppCapability.live) ?? true) &&
        !Get.isRegistered<LiveController>()) {
      LiveBinding().dependencies();
    }
  }
}
