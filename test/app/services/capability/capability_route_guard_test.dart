import 'package:flutter_test/flutter_test.dart';
import 'package:zhenhe/app/services/capability/app_capability.dart';
import 'package:zhenhe/app/services/capability/capability_route_guard.dart';
import 'package:zhenhe/app/services/capability/capability_service.dart';
import 'package:zhenhe/app/services/capability/capability_resolver.dart';
import 'package:get/get.dart';

void main() {
  setUp(() {
    Get.testMode = true;
  });

  tearDown(Get.reset);

  group('路由能力映射', () {
    test('精确路由与前缀路由都能映射到能力', () {
      expect(
        CapabilityRoutes.capabilityForRoute('/local-player'),
        AppCapability.localPlayer,
      );
      expect(
        CapabilityRoutes.capabilityForRoute('/live-detail'),
        AppCapability.live,
      );
      expect(
        CapabilityRoutes.capabilityForRoute('/shortplay/player'),
        AppCapability.shortplay,
      );
      expect(
        CapabilityRoutes.capabilityForRoute('/reading/reader'),
        AppCapability.mediaReading,
      );
      expect(
        CapabilityRoutes.capabilityForRoute('/video-detail?vodId=1'),
        AppCapability.moviesHome,
      );
    });

    test('未受控路由不阻塞', () {
      for (final route in ['/root', '/login', '/setting', null, '']) {
        expect(
          CapabilityRoutes.capabilityForRoute(route),
          isNull,
          reason: '$route',
        );
      }
    });

    test('能力结果决定是否允许进入', () {
      final service = Get.put(
        CapabilityService(loader: () async => {'capability_preset': 'review'}),
      );
      addTearDown(service.onClose);
      expect(CapabilityRoutes.allows('/local-player', service), isTrue);
      expect(CapabilityRoutes.allows('/shortplay', service), isFalse);
      expect(CapabilityRoutes.allows('/root', service), isTrue);

      service.snapshot.value = resolveCapabilities(
        presetId: 'full',
        overrides: null,
      );
      expect(CapabilityRoutes.allows('/shortplay', service), isTrue);
    });
  });

  group('门禁中间件', () {
    test('关闭能力重定向到指定入口', () {
      Get.put(
        CapabilityService(loader: () async => {'capability_preset': 'review'}),
      );
      final middleware = CapabilityRouteMiddleware(redirectTo: '/root');
      final redirected = middleware.redirect('/shortplay');
      expect(redirected?.name, '/root');
      expect(middleware.redirect('/local-player'), isNull);
      expect(middleware.redirect('/root'), isNull);
    });

    test('未注册服务时不拦截', () {
      final middleware = CapabilityRouteMiddleware(redirectTo: '/root');
      expect(middleware.redirect('/shortplay'), isNull);
    });
  });
}
