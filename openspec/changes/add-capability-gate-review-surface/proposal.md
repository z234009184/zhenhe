# Proposal

## Why

帧盒文音是从旧项目分支出来的**全新应用**（Bundle ID `com.zhenhe.app`，版本 `1.0.0` + 构建 `1`），第一次以 TestFlight 外部公测进入 Apple 审核流程，没有任何历史用户、历史构建或旧客户端需要兼容。但当前代码仍带着旧项目的形态：影视聚合、直播、短剧、文音（阅读 / 音乐）四个内容面同时暴露；审核判定 `app.isReviewing` 只在「已登录 + 配置拉取成功 + 版本号精确匹配」时生效，而 `fetchConfig()` 挂在 `refreshResources()` 的登录分支之后；应用首启直接停在登录页。

对首次上架来说这三条正好互锁：审核设备看到的第一屏是登录墙，拿不到配置就不会进入审核面，即使进了也没有一份可演示的工具类功能。同时旧项目遗留的「按版本号匹配审核」机制，其匹配失败即失效的形态，是全新应用完全不需要承担的脆弱点。

## What Changes

- 版本基线对齐：`pubspec.yaml` 改为 `1.0.0+1`，iOS / Android / macOS / Windows / Linux 全部由该字段驱动，Windows 安装包默认版本同步为 `1.0.0`；这是本应用第一次发布，不使用旧项目的 `1.0.2+26102001`。
- 新增后台可控的「能力开关」：`config` 新增能力预设与逐项覆盖，并删除旧的按版本号匹配字段；**首次发布默认预设为审核面**。
- 新增 `CapabilityService` 与纯函数解析器，作为能力可见性的唯一真相；`app.isReviewing` 改为由它驱动的镜像状态。
- 根导航由能力集合生成：审核面为「播放器 + 我的」，完整面恢复「影视 / 短剧 / 直播 / 文音 / 我的」。
- 新增全局路由门禁中间件，按能力阻断短剧、直播、阅读、音乐路由，覆盖深链、续播卡片与分享入口。
- 新增审核面「播放器」模块：本机视频、网络链接（含 m3u8）播放、最近播放，复用现有 `PlayerController`，不新增播放内核。
- 审核面允许**游客进入播放器**：首启路由与登录墙按能力判定，账户服务在需要时再要求登录。
- 修正审核面「我的」与「设置」：保留账户、工具、隐私政策、用户协议、关于、支持设备这些合规项（当前逻辑相反）。
- 补齐新应用首次提交的商店要件：应用级隐私清单、ATS 说明与收紧、iOS 扩展中性显示名、App Store Connect 元数据与审核备注清单。
- 通过审核后由后台把预设切回 `full` 恢复完整业务，无需重新提审或重新打包。

## Capabilities

### New Capabilities

- `capability-gate`: 后台能力开关的读取、缓存、解析优先级、能力与预设模型、根导航与路由的可见性门禁，以及首次发布默认审核面的判定与降级策略。
- `local-player`: 审核可见面的本机与网络播放器，包含入口、播放会话复用、最近播放与失败反馈，不依赖第三方片源与豆瓣元数据；游客可用。

### Modified Capabilities

无（`openspec/specs` 当前为空，尚无已归档能力规格；根导航固定五项的旧表述随本变更一并更新到 `capability-gate` 规格中）。

## Impact

- 代码：`pubspec.yaml`、`packaging/windows/setup.iss`、`lib/app_session.dart`、`lib/main.dart`、`lib/app/routes/app_pages.dart`、`lib/app/modules/root/**`、`profile`/`setting`/`tool`/`home`/`live`/`media` 入口页；新增 `lib/app/services/capability/**` 与 `lib/app/modules/local_player/**`。
- iOS 工程：新增 `ios/Runner/PrivacyInfo.xcprivacy`（当前只有 Pods 与第三方框架自带隐私清单，主应用缺失），扩展显示名参数化；`Info.plist` 的 ATS 例外需要收窄或给出说明。
- Supabase：`public.config` 增列（默认值即审核面），沿用现有 `config_read` 匿名可读策略；不新增表、不改 RLS 语义。
- 持久化：新增 GetStorage 缓存键保存最近一次解析结果与时间戳；不迁移、不清空任何用户数据。
- 播放器：不改动 `PlayerController` 内部逻辑，只以 `setDataSource` / `playChange` 复用；仍受同一播放表面与释放顺序约束。
- 发布：首次 TestFlight 上传 `1.0.0 (1)`；通过后切 `full`。不升级依赖、不改最低系统版本、不改签名团队与包名。
- 不做什么：不做内容级鉴权或片源合规审查；不隐藏隐私政策、用户协议、账号注销等合规能力；不改会员与金币逻辑；不改投屏、画中画、下载链路。
