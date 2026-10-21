## Why

当前 VIP 权益已经包含专属影视源、多源搜索和自动换源基础能力，但用户的核心痛点仍然是「不知道哪个源更稳」「播放失败后还要自己反复换源」。第一阶段应优先把 VIP 体验从“解锁更多入口”升级为“更省心地播放成功”。

## What Changes

- **ADDED** VIP 智能选源：根据源优先级、响应速度、剧集完整度和历史失败状态，为 VIP 用户优先展示更可靠的播放源。
- **ADDED** VIP 播放失败自动换源体验：当当前源多次加载失败或播放错误时，自动避开失败源并切到下一个可用源，尽量保留当前集数和播放进度。
- **MODIFIED** 多源质量标识：在详情页播放源区域明确展示推荐、响应快、失败过、已自动避开等状态，让用户理解系统选择。
- **ADDED** 免费用户边界：免费用户保留现有手动多源选择和基础失败重试，不启用 VIP 专属智能选源策略。

## Impact

- Affected specs: `vip-membership`
- Affected code: `lib/app/modules/video_detail/controllers/multi_source_controller.dart`、`lib/app/common/video_player/player_controller.dart`、`lib/app/modules/video_detail/views/video_detail_view.dart`、相关单元测试
- Product impact: 提升 VIP 用户播放成功率和省心感，减少手动试源成本
- Non-goals: 本阶段不做跨设备同步、追剧提醒、批量下载、支付流程调整、服务端资源健康检测后台
