## Context

项目当前通过 `GetStorage` 在本地保存 `MovieDetailEntity` 快照，普通视频与短剧分别在不同控制器中写入历史记录。系统已接入 Supabase 认证，可复用同一账号体系做云同步。

## Goals / Non-Goals

- Goals:
  - 支持同账号多端同步观看记录与续播进度
  - 保留本地缓存能力，保证离线可用与页面秒开
  - 尽量少改现有页面层结构，优先引入统一仓库层收敛逻辑
- Non-Goals:
  - 不实现实时双向推送
  - 不引入复杂播放会话分析
  - 不改动现有收藏、多源搜索等无关模块

## Decisions

- Decision: 使用 Supabase 新增 `watch_progress` 表承载账号级观看记录
  - Why: 项目已使用 Supabase 认证与数据库，接入成本最低
- Decision: 客户端保留本地缓存，并按用户命名空间存储
  - Why: 既支持游客模式，也避免多账号串历史
- Decision: 通过 `contentKey` 而不是单纯 `vodId` 作为记录唯一标识
  - Why: `vodId` 仅在源内稳定，无法可靠支撑多源/多端同步
- Decision: 冲突合并采用“最近观看时间优先”
  - Why: 简单稳定，满足第一阶段需求

## Risks / Trade-offs

- 影视资源跨源标识不统一，`contentKey` 仍可能存在极少数误判
  - Mitigation: 优先使用豆瓣 ID，其次使用规范化片名+年份，最后退化到源地址+资源 ID
- 页面中仍然大量依赖 `MovieDetailEntity`
  - Mitigation: 服务端保留 `snapshot` 字段，减少对现有页面的侵入
- 网络波动可能导致云端写入失败
  - Mitigation: 先写本地，再异步上报远端，失败不阻塞播放

## Migration Plan

1. 在 Supabase 中创建 `watch_progress` 表及 RLS
2. 客户端新增记录仓库与模型
3. 逐步替换普通视频、短剧、历史页调用入口
4. 在登录后触发本地与远端历史合并
5. 更新隐私与设置文案

## Open Questions

- 是否需要在设置里增加“仅本地记录 / 账号云同步”独立开关
- 是否需要支持手动清理远端历史但保留本地历史的高级操作
