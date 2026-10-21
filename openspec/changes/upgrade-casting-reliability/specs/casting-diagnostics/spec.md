## ADDED Requirements

### Requirement: 脱敏投屏诊断
系统 SHALL 在本地有限环形列表中记录平台、协议、Provider、媒体类别、MIME、直连/代理、阶段耗时、HTTP 状态类别、UPnP 错误码和失败阶段。

#### Scenario: 投屏失败
- **WHEN** 投屏在发现、媒体源、设置地址、播放、接收端、代理或后台阶段失败
- **THEN** 系统生成包含失败阶段但不包含敏感值的诊断记录

### Requirement: 诊断摘要可复制
系统 SHALL 允许用户在投屏弹窗中复制最近一次脱敏诊断摘要。

#### Scenario: 复制失败摘要
- **WHEN** 用户在失败状态点击“复制诊断”
- **THEN** 剪贴板得到可用于排查的中文摘要且不包含完整 URL、Header、Cookie、Token、设备名或完整 IP

### Requirement: 不远程上传
系统 MUST NOT 因本变更新增远程投屏埋点、Supabase 表或业务数据迁移。

#### Scenario: 生成诊断记录
- **WHEN** 任意投屏尝试结束
- **THEN** 诊断只保留在本地进程内且不会触发网络上报
