import 'package:zhenhe/app/modules/vip_admin/controllers/vip_admin_controller.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VipAdminController.sanitizeEmailInput', () {
    test('提取微信备注里的邮箱', () {
      expect(
        VipAdminController.sanitizeEmailInput('帧盒文音邮箱：1984523285@qq.com'),
        '1984523285@qq.com',
      );
    });

    test('优先提取文本里的完整邮箱', () {
      expect(
        VipAdminController.sanitizeEmailInput('备注: test.user+vip@qq.com 已付款'),
        'test.user+vip@qq.com',
      );
    });

    test('没有完整邮箱时只保留邮箱可用字符', () {
      expect(VipAdminController.sanitizeEmailInput(' 用户：demo@qq '), 'demo@qq');
    });
  });

  group('VipAdminController VIP 对外开关', () {
    test('管理员可加载并更新 VIP 对外开关', () async {
      final messages = <String>[];
      final calls = <Map<String, dynamic>>[];
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: messages.add,
        rpcCaller: (functionName, params) async {
          calls.add({'function': functionName, ...params});
          return {
            'vip_public_enabled': functionName == 'admin_set_vip_public_control'
                ? params['p_enabled']
                : false,
            'vip_public_updated_at': '2026-08-18T08:00:00Z',
            'vip_public_updated_by': 'admin-1',
          };
        },
      );
      addTearDown(controller.onClose);

      await controller.loadVipPublicControl();
      final updated = await controller.setVipPublicEnabled(true);

      expect(controller.vipPublicEnabled.value, isTrue);
      expect(controller.vipPublicUpdatedAt.value, isNotNull);
      expect(updated, isTrue);
      expect(calls.first['function'], 'admin_get_vip_public_control');
      expect(calls.last, {
        'function': 'admin_set_vip_public_control',
        'p_enabled': true,
      });
      expect(messages.last, '已开放 VIP 对外展示');
    });

    test('开关 RPC 失败时保留当前状态', () async {
      final messages = <String>[];
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: messages.add,
        rpcCaller: (_, __) async => throw StateError('network unavailable'),
      );
      addTearDown(controller.onClose);
      controller.vipPublicEnabled.value = true;

      final updated = await controller.setVipPublicEnabled(false);

      expect(updated, isFalse);
      expect(controller.vipPublicEnabled.value, isTrue);
      expect(messages.last, 'VIP 对外开关更新失败，请稍后重试');
    });
  });
}
