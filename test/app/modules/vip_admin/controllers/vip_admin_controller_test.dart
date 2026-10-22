import 'package:zhenhe/app/modules/vip_admin/controllers/vip_admin_controller.dart';
import 'package:zhenhe/app/modules/vip_admin/models/vip_admin_log_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('VipAdminController.sanitizeEmailInput', () {
    test('提取微信备注里的邮箱', () {
      expect(
        VipAdminController.sanitizeEmailInput('蛋蛋不语邮箱：1984523285@qq.com'),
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

  group('VipAdminLogEntry', () {
    test('映射所有稳定操作类型并对未知类型降级', () {
      const expectedLabels = <String, String>{
        'extend_7_days': '增加 7 天',
        'extend_1_month': '增加 1 个月',
        'extend_3_months': '增加 3 个月',
        'extend_6_months': '增加 6 个月',
        'extend_1_year': '增加 1 年',
        'reduce_7_days': '扣减 7 天',
        'reduce_1_month': '扣减 1 个月',
        'reduce_3_months': '扣减 3 个月',
        'reduce_6_months': '扣减 6 个月',
        'reduce_1_year': '扣减 1 年',
        'cancel_vip': '取消 VIP',
        'future_action': '未知操作',
      };

      for (final entry in expectedLabels.entries) {
        final log = VipAdminLogEntry.fromJson(_logJson(action: entry.key));
        expect(log.actionLabel, entry.value);
      }
    });

    test('解析分页、摘要和空列表响应', () {
      final page = VipAdminLogPage.fromJson({
        'items': [_logJson(action: 'extend_1_month')],
        'has_more': true,
        'summary': {
          'total_count': 3,
          'extend_count': 2,
          'last_extend_at': '2026-07-23T08:00:00Z',
        },
      });

      expect(page.items, hasLength(1));
      expect(page.hasMore, isTrue);
      expect(page.summary.totalCount, 3);
      expect(page.summary.extendCount, 2);
      expect(page.summary.lastExtendAt, isNotNull);

      final emptyPage = VipAdminLogPage.fromJson({
        'items': <dynamic>[],
        'has_more': false,
        'summary': {'total_count': 0, 'extend_count': 0},
      });
      expect(emptyPage.items, isEmpty);
      expect(emptyPage.summary.extendCount, 0);
    });
  });

  group('VipAdminController 操作记录', () {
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

    test('查询用户后按 user_id 加载历史并展示累计开通次数', () async {
      final messages = <String>[];
      final calls = <Map<String, dynamic>>[];
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: messages.add,
        rpcCaller: (functionName, params) async {
          calls.add({'function': functionName, ...params});
          if (functionName == 'admin_get_vip_user_by_email') {
            return [
              {
                'user_id': 'user-1',
                'email': 'demo@example.com',
                'vip_status': false,
              },
            ];
          }
          return {
            'items': [_logJson(action: 'extend_1_month')],
            'has_more': false,
            'summary': {
              'total_count': 2,
              'extend_count': 1,
              'last_extend_at': '2026-07-23T08:00:00Z',
            },
          };
        },
      );
      addTearDown(controller.onClose);
      controller.setEmailInput('备注：demo@example.com');

      await controller.queryUser();

      expect(controller.userInfo.value?['user_id'], 'user-1');
      expect(controller.userHistory, hasLength(1));
      expect(controller.userHistorySummary.value.extendCount, 1);
      expect(calls.last, containsPair('p_target_user_id', 'user-1'));
      expect(messages.last, '查询完成');
    });

    test('全局记录使用稳定游标加载更多且不覆盖已有数据', () async {
      final historyCalls = <Map<String, dynamic>>[];
      var page = 0;
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: (_) {},
        rpcCaller: (functionName, params) async {
          historyCalls.add(params);
          page++;
          return {
            'items': [
              _logJson(
                id: 'log-$page',
                createdAt: page == 1
                    ? '2026-07-23T08:00:00Z'
                    : '2026-07-22T08:00:00Z',
              ),
            ],
            'has_more': page == 1,
            'summary': {'total_count': 2, 'extend_count': 2},
          };
        },
      );
      addTearDown(controller.onClose);

      await controller.refreshGlobalHistory();
      await controller.loadMoreGlobalHistory();

      expect(controller.globalHistory.map((item) => item.id), [
        'log-1',
        'log-2',
      ]);
      expect(historyCalls.first['p_cursor_id'], isNull);
      expect(historyCalls.last['p_cursor_id'], 'log-1');
      expect(historyCalls.last['p_cursor_created_at'], isNotNull);
    });

    test('空日志保留当前用户信息并显示无可追溯记录语义', () async {
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: (_) {},
        rpcCaller: (functionName, params) async {
          if (functionName == 'admin_get_vip_user_by_email') {
            return [
              {
                'user_id': 'legacy-user',
                'email': 'legacy@example.com',
                'vip_status': true,
                'vip_expire_at': '2026-08-23T08:00:00Z',
              },
            ];
          }
          return {
            'items': <dynamic>[],
            'has_more': false,
            'summary': {'total_count': 0, 'extend_count': 0},
          };
        },
      );
      addTearDown(controller.onClose);
      controller.setEmailInput('legacy@example.com');

      await controller.queryUser();

      expect(controller.userInfo.value?['vip_status'], isTrue);
      expect(controller.userHistory, isEmpty);
      expect(controller.userHistorySummary.value.extendCount, 0);
      expect(controller.userHistoryError.value, isNull);
    });

    test('VIP 操作成功但记录刷新失败时保留用户结果并给出独立提示', () async {
      final messages = <String>[];
      final controller = VipAdminController(
        allowedAdminOverride: true,
        messagePresenter: messages.add,
        rpcCaller: (functionName, params) async {
          if (functionName == 'admin_extend_vip_7_days_by_email') {
            return [
              {
                'user_id': 'user-1',
                'email': 'demo@example.com',
                'vip_status': true,
                'vip_expire_at': '2026-08-01T08:00:00Z',
              },
            ];
          }
          throw StateError('network unavailable');
        },
      );
      addTearDown(controller.onClose);
      controller.setEmailInput('demo@example.com');

      await controller.extendVip7Days();

      expect(controller.userInfo.value?['vip_status'], isTrue);
      expect(messages.last, '已续费 7 天，记录刷新失败，可稍后重试');
      expect(controller.userHistoryError.value, isNotNull);
      expect(controller.globalHistoryError.value, isNotNull);
    });
  });
}

Map<String, dynamic> _logJson({
  String id = 'log-1',
  String action = 'extend_7_days',
  String createdAt = '2026-07-23T08:00:00Z',
}) {
  return {
    'id': id,
    'admin_user_id': 'admin-1',
    'target_user_id': 'user-1',
    'target_email': 'demo@example.com',
    'action': action,
    'old_expire_at': '2026-07-20T08:00:00Z',
    'new_expire_at': '2026-07-27T08:00:00Z',
    'created_at': createdAt,
  };
}
