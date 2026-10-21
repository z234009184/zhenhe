# UI 流畅度与无效刷新检查记录

日期：2026-09-25。范围：页面、共享 UI、播放器状态通知、页面数据解析与下载文件访问。

本次按路由和功能模块扫描了定时器、监听生命周期、响应式刷新、长列表构建、排序/解析以及同步文件访问，并针对能由代码和测试确定的问题修复。没有逐页进行真机 Profile，也没有实测 FPS、掉帧率或耗电比例；不能据此宣称所有页面已无卡顿。

## 已修复

| 范围 | 原有开销 | 本次处理及行为保证 |
| --- | --- | --- |
| 直播页面中的点播进度 | 每 500ms 调用无范围 `update()`，视频画面与进度一起重建；控制栏隐藏后仍定时唤醒 | 删除重复进度定时器，可见进度条直接监听播放器值；视频画面不随进度重建，隐藏控制栏时移除进度订阅。保留频道切换、播放、拖动和原有媒体退出流程 |
| 音乐系统通知 | 把高频 UI 位置流的每次采样都广播给系统媒体通知 | 改为实际播放事件、播放状态和速度变化时同步；UI 进度流保持原样，跳转、缓冲和锁屏控制继续更新 |
| 歌词高亮 | 每次位置变化从歌词末尾向前扫描 | 改为二分定位，保持提前 50ms、重复时间取最后一行及前后跳转的语义 |
| 离线音乐页面 | 下载进度变化重新排序全部已下载记录，并提前创建整份列表的 Widget | 活动下载、已下载和目录分开观察；已下载列表使用 Sliver 按需创建，进度变化不触发已下载排序 |
| 音乐下载恢复 | 同步 `existsSync/listSync/stat` 阻塞 UI；逐首写 RxMap 反复通知页面 | 改为异步检查、目录流和文件元信息读取，先收集再一次发布；派生缓存也批量更新。旧记录、旧容器路径迁移及孤立 MP3 恢复继续保留 |
| 音乐文件操作 | 同步创建、删除和部分存在性检查 | 改为对应异步文件 API。写操作等待缓存恢复，避免异步恢复覆盖新记录；默认目录不可访问时保留已验证的自选目录记录；旧路径恢复异常时不以部分扫描结果覆盖原缓存 |
| 影视详情、影人、短评、剧照、演职员 | 页面 HTML 在 UI isolate 解析；详情重复解析整份 DOM 三次，照片/演员页重复两次 | 通过 `compute` 只传 HTML 与 ID 到后台 isolate，返回原模型；同一次解析复用 DOM。保留缓存、重试、空态、验证页和失败语义，释放客户端后丢弃迟到解析结果 |
| 搜索/多源主源选择 | 排序比较器反复拆分同一个源的全部剧集，再次统计时又解析 | 同一次主源选择内每个源只解析一次；不跨次缓存，源内容变化仍立即生效；不更改 8 路搜索工作池或排序优先级 |
| 影视下载页 | 一次构建内重复分组和排序 | 统计区复用本次列表已计算的分组数 |
| M3U8 下载恢复 | 同步枚举整个切片目录再创建临时列表 | 异步目录流直接统计，保留原 `.ts` 后缀计数规则 |
| 密码锁页面 | 错误动画的 GetX Worker 未释放，页面退出后还可驱动已销毁动画 | 保存并释放 Worker，回归测试覆盖退出后的错误事件 |
| 首页分类、更多影片页面 | 空 `onClose()` 跳过 ScrollMixin 清理，滚动控制器未释放 | 调用父类清理并释放页面自有滚动控制器 |

系统通知更新方式依据 [audio_service 官方说明](https://pub.dev/packages/audio_service#broadcasting-state-changes)：连续进度由接收方按速度和时间推算，无需逐帧广播。实际使用的依赖 API 已核对本地锁定版本。

## 回归证据

- 10,000 行歌词定位最多读取 15 个条目；验证与旧线性查找的边界结果一致。
- 60 次连续音乐位置采样不会重复发布系统通知；实际播放事件、播放状态和速度仍同步，释放后不再响应。
- 直播进度变化时视频 Widget 实例保持不变；隐藏控制栏时进度监听 Widget 被移除，重新显示读取最新位置。
- 500 首离线音乐首次只创建少量可见/预取条目，下载进度变化不会增加已下载列表排序次数；记录增删、目录修改仍即时可见。
- 80 条音乐记录批量恢复只发布一次非空完整集合，保留缺失文件过滤与下载时间排序。
- 多源选择时 40 个源各解析一次剧集，下一次选择重新读取修改后的数据。
- 后台 HTML 解析与原同步解析的影片、影人、演员、剧照、短评结果一致；覆盖无效页、验证页及异步解析期间释放客户端。
- 密码动画 Worker、首页分类与更多页面滚动控制器退出后释放。

## 验证命令与结果

- `fvm dart format --output=none --set-exit-if-changed <本次 30 个 Dart 文件>`：通过。
- `fvm dart analyze <本次 30 个 Dart 文件>`：0 ERROR；密码页保留 2 条原有诊断（未使用方法、导入前缀命名）。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，存在 342 条项目/第三方历史级别诊断。
- `fvm flutter test --no-pub --reporter compact`：359 项全部通过。
- `fvm flutter build apk --debug --no-pub`：通过。
- `fvm flutter build macos --debug --no-pub`：最终代码增量复核通过。
- `fvm flutter build ios --debug --no-codesign --no-pub`：通过。
- `git diff --check`：通过。

全量测试中另修正 `power_aware_lottie_test.dart` 的测试配置：该用例要求 4 秒停止，现显式传入 4 秒；应用组件默认 10 秒时长没有改变。

## 扫描后未进一步改动的范围

- 根导航、液态玻璃、普通视频/短剧播放器、投屏与 PiP：工作区已有导航与媒体退出修改，本次保留；未用简单降帧、删除动画或延迟交互代替性能修复。
- 首页推荐/筛选、历史、收藏、统计、个人中心、认证、会员、设置、工具及 WebView：检查了构建/定时器/监听模式，未对缺少复现证据的路径扩大修改。可能的数据量、插件或设备相关开销仍需 Profile 验证。
- 音乐播放入口的单文件同步存在性检查、视频下载的高频进度传播以及较大数据集的其他排序，仍可在真实负载 Profile 后进一步评估；本次不宣称已消除所有同步工作或所有重复刷新。

## 仍需真实环境验证

- Android/iOS 真机的锁屏进度、跳转、播放暂停、后台音乐，以及直播点播控制栏的持续播放/拖动体验。
- 实际网络返回的大 HTML、较大离线音乐库和大量下载切片下的帧时间及功耗。
- Windows/Linux 无本机构建和运行环境；须由对应 CI 与设备验证。
- 原有 AGP、部分插件 SPM 回退提示保持原样，没有升级依赖、改变平台最低版本或修改发布/签名配置。iOS 构建工具自动产生的工程格式和 CocoaPods 版本标记差异已逐项核对并撤回。

## 本次文件

生产代码 19 个文件，测试 11 个文件，另加本检查记录。开始前已保存文件基线；原有根页面、短剧、玻璃、认证、依赖及平台工程修改保持。直播 Controller 在既有修改之上仅删除进度定时器。

### 生产代码

- `lib/app/data/merged_movie_entity.dart`
- `lib/app/modules/app_lock/views/app_lock_view.dart`
- `lib/app/modules/download_page/views/download_page_view.dart`
- `lib/app/modules/home/controllers/home_category_controller.dart`
- `lib/app/modules/home_more/controllers/home_more_controller.dart`
- `lib/app/modules/live/controllers/live_controller.dart`
- `lib/app/modules/live/views/live_view.dart`
- `lib/app/modules/music_player/models/lyric_model.dart`
- `lib/app/modules/music_player/services/audio_handler.dart`
- `lib/app/modules/music_player/services/music_download_service.dart`
- `lib/app/modules/music_player/views/music_download_view.dart`
- `lib/app/services/douban_background_parser.dart`
- `lib/app/services/douban_celebrity_service.dart`
- `lib/app/services/douban_html_parser.dart`
- `lib/app/services/douban_movie_service.dart`
- `lib/app/services/douban_page_client.dart`
- `lib/app/services/douban_photo_service.dart`
- `lib/app/services/douban_review_service.dart`
- `lib/app/utils/downloader/m3u8_downloader.dart`

### 测试

- `test/app/common/power_aware_lottie_test.dart`
- `test/app/data/merged_movie_entity_test.dart`
- `test/app/modules/app_lock/views/app_lock_view_test.dart`
- `test/app/modules/home/home_scroll_lifecycle_test.dart`
- `test/app/modules/live/views/live_view_test.dart`
- `test/app/modules/music_player/models/lyric_model_test.dart`
- `test/app/modules/music_player/services/audio_handler_test.dart`
- `test/app/modules/music_player/services/music_download_service_test.dart`
- `test/app/modules/music_player/views/music_download_view_test.dart`
- `test/app/services/douban_background_parser_test.dart`
- `test/app/services/douban_page_client_test.dart`
