## MODIFIED Requirements

### Requirement: VIP 专属影视源
系统 SHALL 为 VIP 用户提供 4K/蓝光高品质专属影视源，并在客户端为 VIP 用户优先选择更可靠的播放源。

#### Scenario: 免费用户搜索影视
- **WHEN** 免费用户搜索或浏览影视内容
- **THEN** 系统 MUST 仅返回 flag 0-100 的普通影视源，不包含 vipOnly 标记的源
- **AND** 系统 MUST 保留手动多源选择体验，不启用 VIP 智能选源排序

#### Scenario: VIP 用户搜索影视
- **WHEN** VIP 用户搜索或浏览影视内容
- **THEN** 系统 MUST 返回所有源，包含 vipOnly=true 的 4K/蓝光专属源
- **AND** 系统 MUST 根据源优先级、响应速度、剧集完整度和当前会话失败状态优先展示更可靠的源

#### Scenario: 播放器画质标识
- **WHEN** VIP 用户播放 VIP 专属源的视频
- **THEN** 系统 MUST 在播放器内显示「4K」或「蓝光」画质标识

#### Scenario: VIP 播放失败自动换源
- **WHEN** VIP 用户播放当前源时连续发生加载失败或播放错误
- **AND** 存在其他可用候选源
- **THEN** 系统 MUST 标记当前源为失败源
- **AND** 系统 MUST 自动切换到下一个推荐候选源
- **AND** 系统 MUST 尽量保留当前剧集和播放进度

#### Scenario: 自动换源无候选源
- **WHEN** VIP 用户播放失败且没有其他可用候选源
- **THEN** 系统 MUST 回退到现有播放错误状态
- **AND** 系统 MUST 允许用户手动重试或手动切换播放源

#### Scenario: 多源质量反馈
- **WHEN** 用户在影视详情页查看播放源列表
- **THEN** 系统 SHOULD 显示当前源、推荐、响应快、响应慢、失败过、已自动避开等源质量标签
- **AND** 标签 MUST 基于当前会话可观测状态生成，避免承诺源一定可播放
