enum VipAdminActionGroup {
  all('all', '全部'),
  extend('extend', '增加时长'),
  reduce('reduce', '扣减时长'),
  cancel('cancel', '取消 VIP');

  const VipAdminActionGroup(this.rpcValue, this.label);

  final String rpcValue;
  final String label;
}

enum VipAdminActionKind { extend, reduce, cancel, unknown }

class VipAdminLogEntry {
  const VipAdminLogEntry({
    required this.id,
    required this.adminUserId,
    required this.targetUserId,
    required this.targetEmail,
    required this.action,
    required this.createdAt,
    this.oldExpireAt,
    this.newExpireAt,
  });

  factory VipAdminLogEntry.fromJson(Map<String, dynamic> json) {
    return VipAdminLogEntry(
      id: json['id']?.toString() ?? '',
      adminUserId: json['admin_user_id']?.toString() ?? '',
      targetUserId: json['target_user_id']?.toString() ?? '',
      targetEmail: json['target_email']?.toString() ?? '',
      action: json['action']?.toString() ?? '',
      oldExpireAt: _parseDateTime(json['old_expire_at']),
      newExpireAt: _parseDateTime(json['new_expire_at']),
      createdAt:
          _parseDateTime(json['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  final String id;
  final String adminUserId;
  final String targetUserId;
  final String targetEmail;
  final String action;
  final DateTime? oldExpireAt;
  final DateTime? newExpireAt;
  final DateTime createdAt;

  VipAdminActionKind get kind {
    if (action.startsWith('extend_')) return VipAdminActionKind.extend;
    if (action.startsWith('reduce_')) return VipAdminActionKind.reduce;
    if (action == 'cancel_vip') return VipAdminActionKind.cancel;
    return VipAdminActionKind.unknown;
  }

  String get actionLabel => switch (action) {
    'extend_7_days' => '增加 7 天',
    'extend_1_month' => '增加 1 个月',
    'extend_3_months' => '增加 3 个月',
    'extend_6_months' => '增加 6 个月',
    'extend_1_year' => '增加 1 年',
    'reduce_7_days' => '扣减 7 天',
    'reduce_1_month' => '扣减 1 个月',
    'reduce_3_months' => '扣减 3 个月',
    'reduce_6_months' => '扣减 6 个月',
    'reduce_1_year' => '扣减 1 年',
    'cancel_vip' => '取消 VIP',
    _ => '未知操作',
  };

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString())?.toLocal();
  }
}

class VipAdminLogSummary {
  const VipAdminLogSummary({
    this.totalCount = 0,
    this.extendCount = 0,
    this.lastExtendAt,
  });

  factory VipAdminLogSummary.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const VipAdminLogSummary();
    return VipAdminLogSummary(
      totalCount: _parseInt(json['total_count']),
      extendCount: _parseInt(json['extend_count']),
      lastExtendAt: VipAdminLogEntry._parseDateTime(json['last_extend_at']),
    );
  }

  final int totalCount;
  final int extendCount;
  final DateTime? lastExtendAt;

  static int _parseInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }
}

class VipAdminLogPage {
  const VipAdminLogPage({
    required this.items,
    required this.hasMore,
    required this.summary,
  });

  factory VipAdminLogPage.fromJson(dynamic response) {
    if (response is! Map) {
      return const VipAdminLogPage(
        items: <VipAdminLogEntry>[],
        hasMore: false,
        summary: VipAdminLogSummary(),
      );
    }

    final map = Map<String, dynamic>.from(response);
    final rawItems = map['items'];
    return VipAdminLogPage(
      items: rawItems is List
          ? rawItems
                .whereType<Map>()
                .map(
                  (item) => VipAdminLogEntry.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList(growable: false)
          : const <VipAdminLogEntry>[],
      hasMore: map['has_more'] == true,
      summary: VipAdminLogSummary.fromJson(
        map['summary'] is Map
            ? Map<String, dynamic>.from(map['summary'] as Map)
            : null,
      ),
    );
  }

  final List<VipAdminLogEntry> items;
  final bool hasMore;
  final VipAdminLogSummary summary;
}
