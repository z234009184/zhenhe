## Context

普通影视播放器由 `lib/app/common/video_player/player_controller.dart` 持有唯一的 `VideoPlayerController`，`lib/app/common/video_player/player_widget.dart` 负责视频表面、控制栏和全屏锁屏按钮。应用允许用户在系统自带、FVP 和 MediaKit 三种 `video_player` 后端间切换；当前默认后端 FVP 已通过扩展提供当前渲染帧的 RGBA `snapshot()`，另外两种后端没有经现有封装暴露等价取帧接口。

项目已经依赖 `gal`、`path_provider` 和 FVP，iOS 相册用途说明及 Android 存储配置也已存在。本变更必须避免重建或切换播放器、不得暂停播放，并要在切源、销毁和重复点击时保持状态一致。

## Goals / Non-Goals

**Goals:**

- 在普通影视播放器全屏左侧提供与锁屏按钮一致的截图入口。
- 使用 FVP 当前渲染帧生成不含 Flutter 控制层和弹幕的 PNG，最长边不超过 1920 像素。
- 在 iOS、Android 保存到系统相册，在 macOS、Windows、Linux 保存到下载目录。
- 将取帧、编码和保存隔离为可注入测试的播放器内部服务。
- 对权限、并发、切源、销毁、画中画和不支持后端给出确定结果。

**Non-Goals:**

- 不为系统自带或 MediaKit 后端改造原生播放器、复制解码链路或自动切换后端。
- 不截取 Flutter 控制栏、弹幕、画中画窗口、投屏接收端、短剧或直播播放器。
- 不新增依赖、网络接口、Supabase schema、持久化 key 或平台权限。

## Decisions

### 使用 FVP 原生帧而非屏幕像素

`PlayerScreenshotService` 通过可替换的帧获取器调用当前 `VideoPlayerController.snapshot(width:, height:)`。目标尺寸按视频方向等比缩放，最长边限制为 1920，随后把 RGBA8888 数据编码为 PNG。这样不会截入控制栏或弹幕，也不依赖外部纹理能否被 Flutter `RepaintBoundary` 捕获。

备选的屏幕截图会受到 Texture/PlatformView 合成、屏幕分辨率和控制层可见性的影响；从媒体 URL 重新解码会重复网络请求且难以复用鉴权头，均不采用。

### 不支持后端保持当前播放不变

服务根据 `AppConstants.playerTypeFVP` 判断能力。系统自带和 MediaKit 返回 `unsupportedBackend`，由 `PlayerController` 提示用户在设置中切换 FVP，不在截图动作中重建或切换播放器。

### 控制器拥有异步动作状态

`PlayerController` 持有一次截图任务的进行中标记和请求代次，开始时保存当前播放器引用。重复点击直接忽略；异步完成后只有控制器未销毁且播放器仍为同一实例时才更新按钮状态和显示结果。切源或销毁导致的异常由服务转换为失败结果，不向旧页面回写状态。

### 平台保存策略

iOS、Android 使用 `Gal.hasAccess/requestAccess/putImageBytes` 保存到系统相册，文件名为 `Danbo_Screenshot_<时间戳>`。macOS、Windows、Linux 不调用 Gal 或申请照片权限，统一通过 `path_provider` 获取下载目录，创建 `Danbo/Screenshots` 并写入带 `.png` 后缀的文件。保存层以接口注入，测试不访问真实相册或用户目录。

### 全屏左侧纵向控制组

现有单独锁屏按钮改为左侧居中的纵向控制组：截图在上、锁屏在下，均复用 42×34 液态玻璃按钮。控制组只在全屏且侧边控制可见时渲染；锁定后隐藏截图，只留下解锁按钮。截图进行时按钮禁用并显示小型进度指示，避免重复触发。

## Risks / Trade-offs

- [FVP 返回的 RGBA 大小或方向与声明尺寸不符] → 显式传入目标宽高并校验 `width * height * 4`，不匹配时失败且不写相册。
- [高分辨率截图造成内存峰值] → 将最长边限制为 1920，编码完成后立即释放 `ui.Image`、codec 和 buffer。
- [移动端权限被永久拒绝] → 不循环申请；iOS、Android 提示需要相册权限，且保持播放状态不变。
- [桌面下载目录不可用或不可写] → 返回保存失败，不回退到照片图库，并保持播放器可用。
- [切源或页面退出时旧任务返回] → 校验播放器实例、请求代次和控制器销毁标记，避免旧结果更新当前 UI。
- [非 FVP 用户看到入口但不能使用] → 保留入口并给出明确切换指引，避免功能静默消失；不以截图功能为由改变其播放器偏好。
- [Windows/Linux 当前 Mac 无法真机构建] → 依赖对应 GitHub workflow 验证编译，并保留目标平台人工保存验收项。

## Migration Plan

这是无数据迁移的增量 UI 能力。发布后现有播放设置和历史数据保持不变；回滚时删除截图服务、控制器动作和截图按钮即可，不需要清理存储或平台配置。

## Open Questions

无。纯净视频帧、FVP 首版支持、移动端相册与桌面端下载目录策略均已由用户确定。
