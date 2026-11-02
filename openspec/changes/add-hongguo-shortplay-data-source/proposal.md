# 短剧模块改用红果直连数据源

## Why

短剧模块的全部数据（目录、搜索、弹幕、播放解析、分享识别）当前依赖第三方中转 `api.weeou.com`，并需要原生 `X-Dusa` 签名库才能取数；中转稳定性不受控，内容量也不足。实测确认红果官方 App 接口可直连，目录、详情、播放取流、密钥解码都能在纯 Dart 侧完成，因此可以在不改变播放链路的前提下替换数据源，去掉单点故障并扩大内容池。

## What Changes

- 新增红果直连数据源，覆盖目录/推荐、详情分集、播放解析（含本地密钥解码）、弹幕、分享识别。
- **BREAKING** 移除短剧模块对 `api.weeou.com` 的运行时依赖：现有 `ShortplayApiClient` 的目录、搜索、弹幕、媒体、分享实现全部由新数据源替代；不再调用 `/algorithm/sign` 与 `/algorithm/spade`。
- 分类栏语义调整：由「首页 / 推荐 / 新剧 / 热播 / 飙升 + 男频/女频」调整为「推荐 / 真人剧 / 漫剧 / AI剧」，不再显示男频/女频筛选；搜索历史、续播卡、缓存页等入口保持不变。
- 搜索改为红果站点搜索，单页返回（约 10 条），取消「加载更多」翻页。
- 分享识别改为在本地解析分享文本中的剧集标识，并通过详情接口校验后进入播放。
- 播放、预热、下载、缓存、历史、续播链路保持不变，继续产出相同的 `ShortplayMediaSource`。
- 删除 `libweeou_sign.so`、`WeeouSign.xcframework`、原生 `sign` 方法与 `signAvailable` 能力字段，缩短原生桥并去除无用二进制。

## Capabilities

### New Capabilities

- `shortplay/data-source`: 短剧模块的数据来源契约，包括目录与推荐、详情分集、搜索、播放解析与清晰度、弹幕、分享识别，以及分类语义和失败降级行为。

### Modified Capabilities

（无。项目当前没有已归档的主 spec，本变更只引入新 capability。）

## Impact

- 代码：`lib/app/services/shortplay/`（新增数据源与签名实现，替换客户端）、`lib/app/modules/shortplay/controllers/`（构造点收敛）、`lib/app/data/shortplay/shortplay_models.dart`（分类枚举）、`test/app/services/shortplay/` 与 `test/app/modules/shortplay/`（对应测试）。
- 网络：新增对 `api5-normal-sinfonlineb.fqnovel.com`（目录/详情/播放/弹幕）与 `hongguoduanju.com`（搜索）的直连；停止调用 `api.weeou.com`。
- 安全与签名：新增 `X-Gorgon`、`X-Argus`、`X-Ladon` 的纯 Dart 计算与设备标识持久化，不再依赖 `X-Dusa` 原生签名。
- 用户数据：剧集与分集 ID 体系不变（已实测同一 ID 可被两边解析），历史、缓存、续播卡继续有效；清晰度字符串继续使用 `360p / 480p / 540p / 720p / 1080p`。
- 平台：仍只有 Android / iOS 提供原生播放与预热，其他平台维持目录与搜索；无原生工程改动、无依赖升级、无 Supabase schema 变更。
- 风险：红果接口属于非公开协议，签名常量与站点结构可能变化；实现需要集中封装、明确的中文错误提示，并保留后续更新入口。

## 2026-10-21 调整：官网 SSR 目录 + 新版 App 签名取流

原方案依赖的 `landpage` / `video_detail` / `video_model` 在任意签名、设备号与请求头组合下均返回 HTTP 200 空包，已确认源站对旧版 App 接口整体拒绝。本变更因此调整为两段式：

- **目录、分集、搜索、分享**：改走官网 SSR（`hongguoduanju.com`），无签名。分类页读取 `_ROUTER_DATA`，分集页读取 `"vid_list"`，搜索沿用 `searchList`；分享通过 `/player/{sid}` 校验。
- **播放取流**：移植新版 App 签名（`multi_video_model/v1` + `fallback_api`），本地完成 `X-Gorgon` / `X-Helios` / `X-Medusa` / `X-Argus` / `X-Ladon` 与 `key_seed`/`spade_a` 解码，返回 1080p HEVC CENC 片源。锁定集（超出官网免费预览范围）同样可解析。
- **弹幕**：新版取流暂不提供匹配的评论接口，`fetchDanmaku` 明确抛「弹幕暂不可用」，播放器与桌面端隐藏弹幕开关；用户历史偏好保留。
- **旧实现**：设备注册、换号与旧版签名不再参与请求，相关文件与测试在验证后删除；`HongguoTransport` 的目录/详情/媒体调用全部退出生产路径。

新增文件：`hongguo_web_api.dart`、`hongguo_signed_media.dart`、`hongguo_media_codec.dart`、`shortplay_features.dart`；移植代码保留 GPL-3.0-only 来源与许可说明。`ShortplayMediaSource`、预热、缓存、历史与续播契约不变。

## 2026-11-01 播放协议兼容修复

对照上游，播放使用匿名设备注册与进程内身份，支持直接片源模型和旧 fallback；目录、历史与播放器接口不变，不采集真实设备身份、Cookie 或 Token。
