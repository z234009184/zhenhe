import 'dart:async';

import 'package:zhenhe/app/services/vip_service.dart';
import 'package:zhenhe/app_session.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    app = AppSession();
  });

  tearDown(Get.reset);

  test('注册在首帧前可同步取得 VIP 服务', () async {
    final registration = VipService.register(foregroundActive: false);

    expect(Get.isRegistered<VipService>(), isTrue);
    expect(await registration, same(Get.find<VipService>()));
  });

  test('搜索强校验每次都调用服务端且同步有效 VIP 状态', () async {
    var requestCount = 0;
    final service = VipService(
      searchAccessLoader: () async {
        requestCount++;
        return <Map<String, dynamic>>[
          <String, dynamic>{
            'is_vip': true,
            'vip_expire_at': '2027-01-01T00:00:00Z',
          },
        ];
      },
    );

    final first = await service.validateForSearch();
    final second = await service.validateForSearch();

    expect(requestCount, 2);
    expect(first.state, VipAccessState.vip);
    expect(second.state, VipAccessState.vip);
    expect(app.isVipUser.value, isTrue);
  });

  test('服务端判定普通用户时覆盖被篡改的本地 VIP 状态', () async {
    app.isVipUser.value = true;
    final service = VipService(
      searchAccessLoader: () async => <Map<String, dynamic>>[
        <String, dynamic>{'is_vip': false, 'vip_expire_at': null},
      ],
    );

    final decision = await service.validateForSearch();

    expect(decision.state, VipAccessState.free);
    expect(app.isVipUser.value, isFalse);
  });

  test('搜索校验超时只降级本次授权，不覆盖最近成功的 VIP 展示状态', () async {
    app.isVipUser.value = true;
    final pending = Completer<dynamic>();
    final service = VipService(
      searchAccessLoader: () => pending.future,
      searchValidationTimeout: const Duration(milliseconds: 10),
    );

    final decision = await service.validateForSearch();

    expect(decision.state, VipAccessState.unavailable);
    expect(app.isVipUser.value, isTrue);
  });

  test('快速连续校验时旧请求结果不会覆盖新状态', () async {
    final firstResponse = Completer<dynamic>();
    final secondResponse = Completer<dynamic>();
    var requestCount = 0;
    final service = VipService(
      searchAccessLoader: () {
        requestCount++;
        return requestCount == 1 ? firstResponse.future : secondResponse.future;
      },
    );

    final first = service.validateForSearch();
    final second = service.validateForSearch();
    secondResponse.complete(<Map<String, dynamic>>[
      <String, dynamic>{'is_vip': false, 'vip_expire_at': null},
    ]);
    expect((await second).state, VipAccessState.free);

    firstResponse.complete(<Map<String, dynamic>>[
      <String, dynamic>{
        'is_vip': true,
        'vip_expire_at': '2027-01-01T00:00:00Z',
      },
    ]);
    expect((await first).state, VipAccessState.vip);
    expect(app.isVipUser.value, isFalse);
  });

  test('VIP 对外开关默认隐藏，成功读取后才向非会员开放', () async {
    final service = VipService(
      publicAccessLoader: () async => <String, dynamic>{
        'vip_public_enabled': true,
      },
    );

    expect(service.publicAccessState.value, VipPublicAccessState.unavailable);
    expect(service.showVipPromotion, isFalse);

    await service.refreshVipPublicAccess(force: true);

    expect(service.publicAccessState.value, VipPublicAccessState.enabled);
    expect(service.showVipPromotion, isTrue);
    expect(service.showVipCenterEntry, isTrue);
    expect(service.showVipProtectedFeatureEntry, isTrue);
    expect(service.shouldPromptForVip, isTrue);
  });

  test('VIP 对外关闭不影响已有会员的权益入口', () async {
    app.isVipUser.value = true;
    final service = VipService(
      publicAccessLoader: () async => <String, dynamic>{
        'vip_public_enabled': false,
      },
    );

    await service.refreshVipPublicAccess(force: true);

    expect(service.publicAccessState.value, VipPublicAccessState.hidden);
    expect(service.showVipPromotion, isFalse);
    expect(service.showVipCenterEntry, isFalse);
    expect(service.showVipProtectedFeatureEntry, isTrue);
    expect(service.canUseVipFeature, isTrue);
    expect(service.shouldPromptForVip, isFalse);
  });

  test('VIP 对外开关查询失败时继续对非会员隐藏', () async {
    final service = VipService(
      publicAccessLoader: () async => throw StateError('network unavailable'),
    );

    await service.refreshVipPublicAccess(force: true);

    expect(service.publicAccessState.value, VipPublicAccessState.unavailable);
    expect(service.showVipPromotion, isFalse);
    expect(service.showVipCenterEntry, isFalse);
    expect(service.showVipProtectedFeatureEntry, isFalse);
    expect(service.shouldPromptForVip, isFalse);
  });
}
