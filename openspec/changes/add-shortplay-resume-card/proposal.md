# 短剧后台继续观看卡片

## Why

新 shortplay 模块退到后台后缺少系统级续播入口。用户希望复刻参考图中的封面、剧名、观看集数和“继续播放”卡片，并已明确选择“后台暂停，点击卡片打开 App 继续播放”。

## What Changes

- iOS 使用实时活动展示锁屏续播卡片，Android 使用安静的通知卡片；点击正文或“继续播放”进入新短剧当前集并恢复进度。
- 保留后台暂停；热启动复用仍有效的播放会话，进程被系统回收后通过本地记录恢复。任何系统按钮都不能在后台直接播放声音。
- 同时仅保留最近一次有效短剧卡片；回到前台、离开播放页面、账号变化、关闭/清除历史或媒体所有权切换时清理，避免旧卡片复活播放器。
- 处理权限拒绝、封面失败、记录过期、重复点击、冷启动初始化和路由尚未就绪等情况。
- 本轮仅覆盖新 `shortplay` 模块的 Android/iOS；首页旧短剧、普通影视和桌面不扩展卡片能力。不新增后台持续播放、远程推送或 Supabase 数据。

## Capabilities

### New Capabilities

- `shortplay-resume-card`：移动端后台续播卡片、内容同步、系统点击恢复、权限兼容和生命周期清理。

### Modified Capabilities

无已发布主规范（当前 `openspec list --specs` 为空）。接续 `complete-mobile-shortplay-module` 的后台暂停和本地续播能力，不变更其他活动变更的完成状态、正式入口门禁或验收记录。

## Impact

- 播放器：接入 `ShortplayPlayerRouteController` 和 `ShortplayPlaybackController` 的后台/前台流程；继续复用媒体协调，防止卡片和现有系统媒体通知重复或后台播放。
- 共享服务/存储：新增独立续播卡片服务及原生桥；复用 `ShortplayLibraryService`、`ShortplayPlaybackRecord` 和 `ShortplayPlayerRequest`，增加独立版本化的一条卡片索引，不更改旧记录格式、不清空用户数据。
- 路由/启动：接入 `Routes.SHORTPLAY_PLAYER`、对应 Binding、`AppSession` 初始化与 Navigator 就绪后的单次待处理恢复请求。
- iOS 平台工程：新增 Widget Extension、ActivityKit/WidgetKit/SwiftUI 展示、`NSSupportsLiveActivities`、受控 URL scheme；封面共享涉及 App Group 与相应 entitlements/签名能力。保留主 App Bundle ID、最低系统版本和现有签名身份，扩展使用独立派生标识。以上能力配置须在批准提案后实施。
- Android 平台工程：新增通知频道、通知点击 Intent、`POST_NOTIFICATIONS` 声明和 Android 13+ 前台运行时申请；无需新增前台服务或常驻后台任务。
- 依赖：优先原生系统 API 与已有 Flutter MethodChannel，不新增通知/实时活动第三方包，不升级 Flutter、播放器或音频依赖。
- 验证：新增纯逻辑、通道与生命周期测试，两端构建和实际锁屏/通知点击验收；iOS 模拟器仅使用已安装 iOS 27.0。签名/App Group 和真机行为须单独验证，不以无签名构建代替。
