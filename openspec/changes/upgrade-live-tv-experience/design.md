## Context

电视 Tab 由 `RootController.widgets` 持有 `LiveView`，真实播放、分组/频道索引、备用源和全屏状态由 `lib/app/modules/live/controllers/live_controller.dart` 的 `LiveController` 所有。当前 `LiveView` 将视频铺满页面，频道通过 85% 宽侧边抽屉选择，手机没有滑动换台；`LiveChannel` 已保留原始 `M3uItem.attributes`，可直接读取标准 `tvg-logo`。应用的明暗与主题色由 `ThemeManager`/`AppColors` 提供，iOS 26 底部栏已有原生 Liquid Glass 路径。

## Goals / Non-Goals

**Goals:**

- 手机竖屏形成 16:9 播放器、正在播放信息、横向分组和纵向频道浏览的稳定层级。
- 手机横屏/全屏保持沉浸播放，并让上下滑动成为主要换台方式。
- 平板、桌面和 TV 使用播放器与频道目录双栏布局，保留键盘、鼠标和遥控器。
- 媒体画布固定暗色，其他页面表面完整跟随应用明暗和主题色。
- 保持 `LiveController` 为播放与频道状态的唯一可写所有者，并通过测试锁定手势和断点策略。

**Non-Goals:**

- 不增加收藏、最近观看、节目单、搜索、持久化或后端能力。
- 不替换 `video_player`，不修改 M3U/Supabase/DLNA 契约、依赖或平台工程。
- 不增加底部 Tab 的全局横滑切换。

## Decisions

### 使用展示模式区分 Tab 与独立路由

为 `LiveView` 增加 `LiveViewPresentation.tab` 与 `standalone`。Root 显式使用 Tab 模式，`Routes.LIVE` 使用独立模式；只有独立模式显示返回按钮。相比根据 Navigator 栈猜测来源，显式模式更稳定，也能独立测试。

### 将布局与手势规则放入纯逻辑策略

新增 `LiveUiPolicy`，集中提供手机/双栏断点、竖屏判断、拖动阈值与相邻频道位置解析。手机竖屏使用“上播下选”，宽度达到 600dp 后使用双栏；全屏或手机横屏使用沉浸模式。手势累计位移达到 48dp 或主轴速度达到 700px/s 才换台，上滑下一频道、下滑上一频道，不在首尾循环。

相比直接在 Widget 和 Controller 中散落尺寸与方向判断，纯策略更容易覆盖 320/390/600/宽屏以及误触边界。

### Controller 提供语义化选择方法

`LiveController` 增加选择浏览分组、播放指定频道和切换相邻频道的方法，View 不再直接同时写四个索引。相邻频道跨分组移动，但到全局首尾停止；换台后同步浏览分组和频道位置。滑动采用短节流，真实播放器竞态继续依赖现有 `_videoRequestId`，不会创建第二个播放器状态源。

播放器生命周期仍由 `LiveController` 所有：离开电视 Tab 时先 pause，再等待原生事件、dispose 并清空引用；初始化失败继续尝试同频道备用源，全部失败后进入页面内错误状态。

### 频道目录按平台自适应

手机竖屏使用横向分组选择器和填满剩余空间的 `PageView`；每页为单列频道列表，横滑仅切换浏览分组，不自动播放。平板/桌面/TV 使用常驻双栏目录，手机横屏/全屏用媒体浮层打开频道面板。点击选择始终保留，供无障碍、鼠标和不熟悉手势的用户使用。

### 主题表面与媒体表面分离

页面、频道卡、分隔线、空态和错误提示使用 `AppColors`；播放器画布、媒体渐变和控制图标固定使用黑/白以保证视频上的对比度。错误提示使用 `AppColors.error` 的轻量容器而非覆盖视频的高饱和红色浮层。动画使用 200ms 左右并尊重 `MediaQuery.disableAnimations`。

### 复用标准 M3U Logo 元数据

`LiveChannel.logoUrl` 从首个非空的 `tvg-logo` 属性读取，仅接受带 `http`/`https` scheme 的 URI；View 使用现有 `CachedNetworkImageWidget`，失败时显示主题化电视图标或频道首字。该字段为只读派生值，不需要迁移或序列化。

## Risks / Trade-offs

- [横向 `PageView` 与纵向列表存在嵌套手势竞争] → 两者只处理不同主轴，并用固定 Expanded 区域承载，避免播放器区域参与横滑。
- [连续滑动可能在播放器释放期间再次换台] → 350ms 手势节流加现有 request generation，使旧初始化结果自然失效。
- [部分 M3U Logo 不可访问或尺寸异常] → URL 先校验，图片组件限制尺寸并提供无网络回退。
- [双栏断点可能不适合极端窗口] → 断点集中在 `LiveUiPolicy`，用 320、390、600、1024 宽度测试并可单点回滚。
- [大规模 View 重构可能影响全屏与遥控器] → 不移动播放器所有权，保留现有全屏、DLNA、快捷键入口，并为这些路径做回归验证。

## Migration Plan

1. 先加入纯逻辑策略、频道 Logo 派生值与测试。
2. 收敛 Controller 的分组/频道选择接口，保留原方法作为播放底层。
3. 替换 `LiveView` 布局并更新 Root/路由构造参数。
4. 完成目标测试、静态分析和受影响平台构建后交付。

回滚时可整体回退本变更的 Live 模块、Root 构造与路由改动；没有数据迁移、依赖和后端状态需要恢复。

## Open Questions

无。手势、断点、功能范围和主题边界均按已批准方案确定。
