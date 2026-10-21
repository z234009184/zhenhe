# Design

## Context

用户已批准并要求实施聊天中的完整方案。以当前未提交的红果改动为基线，在当前工作区增量实现，避免独立 checkout 丢失数据源依赖。ShortplayValidationController 创建原生播放器；ShortplayPlaybackController 拥有生命周期与事件过滤；ShortplayPlayerRouteController 拥有选集、历史和弹幕。移动插件仅支持 Android/iOS。

## Goals / Non-Goals

复用在线数据源及播放状态所有者，增加桌面后端和页面。桌面不下载、不调用原生预热/系统卡、不改全局播放器偏好、数据库或存储格式，不升级依赖。

## Decisions

- 桌面使用锁定版本 MediaKit 和配套 libmpv，通过 demuxer-lavf-o 的 decryption_key 解密；先运行真实播放探针。与扩展三套移动原生插件相比避免引入新二进制。
- 内部后端保留事件 requestId/generation 和释放顺序，增加渲染表面、音量、平台探测边界；移动继续包装原有通道，桌面使用 VideoController。桌面单实例，不使用静音预备播放器。
- 浏览使用响应式列表/网格；播放页采用独立桌面布局复用同一 RouteController。右侧 320、断点 960；浏览断点 720、最大 1440；分享和历史限宽。
- 快捷键作用域仅播放页，输入和菜单优先；全屏通过 window_manager 串行切换，记录初始窗口状态并在离开时恢复。
- 首帧与纹理可用分离，渲染表面在等待首帧时也挂载，避免等待渲染造成死锁。取消/退出使旧任务失效，pause -> 移除监听 -> dispose。
- MediaKit 的加载命令完成早于媒体可定位；桌面初始 seek 等待首帧或关闭信号，避免断点续播被忽略。系统窗口全屏事件与进入时读取均更新页面状态，进入前状态单独保存用于恢复。

## Risks / Trade-offs

macOS 真实加密播放探针及正式路由续播探针已通过；音轨与进度证据不能代替人工听音。解码失败不静默切换其他后端。Windows/Linux 需要各自构建和设备证据，macOS 不能替代。旧用户改动与本次共用文件 → 保存开始时基线并最小修改，不自动提交已有改动。

## Migration Plan

无数据迁移。保留移动兼容行为；回滚仅撤销本次新增后端、桌面页面及能力门禁，保留历史数据。验证清单和实际结果写入 docs/testing/shortplay_desktop_validation.md。
