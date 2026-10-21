## ADDED Requirements

### Requirement: 登录用户追剧
系统 SHALL 允许登录用户追剧和取消追剧，并以稳定内容键防止重复记录。

#### Scenario: 追剧成功
- **WHEN** 登录用户在推荐或完整播放页点击追剧
- **THEN** 系统写入本人 `short_drama_follows` 记录并立即更新所有短剧页面状态

#### Scenario: 游客点击追剧
- **WHEN** 未登录用户点击追剧
- **THEN** 系统显示登录引导且不得创建本地或云端追剧记录

### Requirement: 追剧数据隔离
系统 MUST 通过 RLS 保证用户只能查询、写入和删除自己的追剧记录。

#### Scenario: 查询追剧页
- **WHEN** 登录用户打开追剧页
- **THEN** 只返回 `auth.uid()` 对应的记录

### Requirement: 源变更后的追剧恢复
系统 SHALL 使用 source code、CMS ID 和内容键刷新追剧详情，并兼容旧源失效。

#### Scenario: 原源仍可用
- **WHEN** 追剧记录的源仍启用且 ID 可查询
- **THEN** 系统刷新海报、集数和详情快照并保持观看进度

#### Scenario: 原源已停用
- **WHEN** 原源不可用但主源存在同名短剧
- **THEN** 系统更新运行时来源并继续打开对应集数；找不到时显示内容暂不可用

### Requirement: 追剧与观看历史联动
系统 SHALL 在追剧页区分可继续观看和已看完内容，且沿用现有历史进度。

#### Scenario: 继续观看
- **WHEN** 追剧内容存在未完成历史
- **THEN** 追剧页展示当前集与进度并从该位置续播
