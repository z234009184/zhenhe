import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../../../app_session.dart';
import '../../../services/vip_service.dart';

enum MediaSegment { music, reading }

class MediaHomeController extends GetxController {
  MediaHomeController({
    bool Function()? isVip,
    bool Function()? showVipEntry,
    VoidCallback? onRequireVip,
  }) : _isVip = isVip ?? (() => app.isVipUser.value),
       _showVipEntry =
           showVipEntry ??
           (() =>
               Get.isRegistered<VipService>() &&
               Get.find<VipService>().showVipProtectedFeatureEntry),
       _onRequireVip =
           onRequireVip ??
           (() => Get.find<VipService>().requireVip(feature: '音乐')) {
    segment = (showMusic ? MediaSegment.music : MediaSegment.reading).obs;
  }

  final bool Function() _isVip;
  final bool Function() _showVipEntry;
  final VoidCallback _onRequireVip;

  late final Rx<MediaSegment> segment;

  bool get showMusic => _showVipEntry() || isVip;
  bool get isVip => _isVip();

  void select(MediaSegment value) {
    if (value == MediaSegment.music && !showMusic) return;
    segment.value = value;
  }

  void requireVip() => _onRequireVip();
}
