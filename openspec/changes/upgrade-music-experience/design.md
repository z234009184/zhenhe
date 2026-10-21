## Context

音乐模式当前由 `RootController.isMusicMode` 切换，`MusicPlayerBinding` 延迟注册服务，`MusicPlayerController` 同时持有搜索、榜单、播放队列、歌词和页面状态。`MusicHomeView` 通过 `playlistType` 字符串在榜单、搜索结果、收藏和历史间切换，队列位于弹窗中，`MusicSearchView` 与首页内搜索又存在重复 UI。播放、锁屏和后台能力分别由 `MusicPlayerController`、`MusicAudioService` 和 `MusicAudioHandler` 承担；持久化由 `MusicStorageService` 与 `MusicDownloadService` 管理。

本次改造覆盖 `lib/app/modules/music_player/` 的完整体验，但必须保留 `RootController` 的 VIP 门禁、模式持久化、延迟初始化与退出停止播放语义，并兼容现有收藏、历史、歌单和下载记录。

## Goals / Non-Goals

**Goals:**

- 建立“发现 + 资料库”双入口的响应式音乐壳层，统一手机、平板和桌面信息架构。
- 让搜索、榜单、收藏、历史、歌单、队列、歌词和下载通过一致的歌曲组件与操作菜单协作。
- 浏览页跟随应用主题，播放器固定沉浸深色；专辑色为氛围增强，支持高对比度、文字缩放和减少动态效果。
- 将浏览状态与播放状态解耦，修复搜索自动播放和异步结果覆盖问题。
- 保持播放器、后台媒体、持久化协议及平台工程不变。

**Non-Goals:**

- 不增加推荐算法、云歌单、评论、Supabase schema 或新接口。
- 不把音乐入口放到影视首页，不改变 VIP 权限模型。
- 不更换 `just_audio`/`audio_service`，不升级依赖或改变下载文件格式。

## Decisions

### 1. 音乐模式使用响应式壳层

`MusicHomeView` 作为壳层：小于 700pt 使用发现/资料库底部胶囊导航，700pt 及以上使用左侧导航栏与宽屏内容区。迷你播放器固定在内容与导航之间；全屏播放器继续作为音乐壳层内覆盖层，避免改动全局路由和媒体生命周期。

备选方案是继续使用单一长列表，但会让资料库和下载继续隐藏在弹窗中，无法改善桌面信息密度，因此不采用。

### 2. 浏览状态与播放状态分离

新增 `MusicBrowseController`，持有 `MusicDestination`、榜单加载/错误、搜索输入/历史展示、搜索结果和请求 generation。`MusicPlayerController` 只负责当前曲目、播放队列、播放来源、进度、歌词、播放模式和全屏状态。`MusicStorageService` 仍是收藏、历史和歌单唯一可写真源。

搜索每次递增 generation；Future 返回时仅允许当前 generation 更新 UI。用户点击歌曲后才将结果复制到播放队列并播放。控制器保存并在 `onClose()` 释放 Worker、文本/焦点/滚动控制器和定时器。

### 3. 类型化导航和集合来源

新增 `MusicDestination { discover, library }` 与 `MusicCollectionKind { searchResults, favorites, history, playlist, queue }`。播放方法接收类型化来源；旧字符串入口在迁移期间仅保留兼容包装，完成页面迁移后不再作为 UI 状态真源。

### 4. 统一歌曲组件和操作菜单

榜单、搜索、收藏、历史、歌单、队列和下载复用统一封面、元数据、来源标识、播放状态与菜单组件。菜单动作直接调用现有 Storage/Download Service；移动端使用底部弹层，桌面端使用菜单/对话框，但动作集合保持一致。

### 5. 专辑氛围色只作为装饰

复用已安装的 `palette_generator_master`，按封面 URL 缓存提取结果，并以 generation 防止旧封面结果回写。浏览页面的文字、按钮与主表面来自 `AppColorScheme`；播放器使用局部深色令牌，不切换全局主题；封面色只用于低透明度渐变、光晕和进度强调，无封面或提取失败时回退到 `AppColors.primary`。减少动态效果时停用旋转、位移和弹性动画，仅保留即时或短淡入。

### 6. 播放与持久化所有权不变

`MusicAudioService` 继续独占 `AudioPlayer`，播放切换沿用加载详情后再交给音频服务的流程；退出音乐模式仍由 `RootController` 停止并清空当前媒体项。`Track`、`Playlist`、下载记录 JSON 和所有既有 GetStorage key 不变，因此无需数据迁移。

### 7. 音源解析跟随 musicsquare 当前实现

网易云使用 qijieya meting 搜索及播放/歌词直链，QQ 使用 tang 搜索并以 `song_mid` 获取详情，酷我继续使用 cenguigui，JOOX 替换已无法返回播放链接的咪咕搜索源。旧咪咕和旧 QQ 收藏/歌单仍可读取，旧 QQ 数字 ID 在播放时按标题和歌手重新匹配 `song_mid`。Android 优先选择 AAC/M4A/MP3 兼容流；`MusicAudioService` 使用播放代次隔离并独占完成事件，系统媒体 Handler 只广播状态，避免一次结束触发两次切歌。

### 8. 沉浸式播放器增量（2026-09-22）

- 手机按封面、两行歌词、歌曲信息、2px 进度和紧凑控制排列；820px 起双栏。封面随可用高度缩小，大字体允许滚动。歌词点击展开替代旧胶囊和横向分页。
- 全屏歌词使用小封面和播放按钮，左对齐逐行高亮；按文本测量每行高度定位，手动浏览仅暂停滚动，3 秒后恢复。换歌重置定位，所有滚动资源对称释放。
- Controller 继续拥有播放器展开、歌词展开、请求加载和错误状态；播放服务仍是音频唯一所有者。搜索快照队列后立即展开，解析失败可重试；异步完成不得重新打开视图。
- 返回先收起歌词，再收起播放器，再关闭搜索。Android 根返回分发与桌面 Esc 复用同一顺序，弹窗先关闭；退出音乐模式仍停止音频。
- 拖动进度只更新本地预览，松手提交一次 seek；新歌曲详情准备期间不显示上一首进度。封面主色取色缓存复用，无封面回退中性深色。
- 不新增外部 API、存储、依赖或平台配置；不提供逐字歌词和截图中的社交功能。

## Risks / Trade-offs

- [封面主色提取造成滚动或切歌卡顿] → 仅对当前播放封面提取、缓存结果、异步 generation 防回写，列表卡片不提取色板。
- [大范围 UI 重构影响播放链路] → 播放服务与持久化服务不重写，先补控制器测试，再逐页面替换展示层。
- [响应式布局在极窄或大字体下溢出] → 使用断点、最大内容宽度、可滚动布局和文字行数限制，并增加窄屏/宽屏/文字缩放 Widget 测试。
- [旧 `playlistType` 调用遗漏] → 全仓搜索调用点，迁移为 enum；测试锁定搜索、收藏、历史、歌单和队列来源。
- [Windows/Linux 当前 Mac 无法实机验证] → 保持平台 API 不变，运行 Dart/Widget 测试和 macOS 构建，Windows/Linux 由现有 CI 验证。

## Migration Plan

1. 先引入类型、浏览控制器和兼容入口，不改持久化格式。
2. 替换音乐壳层、发现/资料库/搜索和统一歌曲组件，再替换迷你/全屏播放器与下载管理。
3. 删除不再使用的重复搜索展示路径与字符串 UI 状态，但保留业务服务。
4. 运行定向测试、静态检查和可构建平台验证；出现回归时可回滚新视图和浏览控制器，现有用户数据无需回滚。

## Open Questions

无。导航默认采用已批准计划中的“发现 + 资料库”。
