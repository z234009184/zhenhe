# 完整短剧模块：第 1 步验收记录

日期：2026-10-14。对应 OpenSpec：`complete-mobile-shortplay-module`。
本步只交付正式目录和独立播放路由，等待 iPhone 17 人工通过后才开始第 2 步。旧验证计划未执行的压力测试不补记为通过。

## 交付内容

- 底栏新短剧显示首页、推荐、新剧、热播、飙升，采用海报与真实元数据的纵向列表；推荐、热播、飙升支持全部／男频／女频。
- 分类状态分别保存筛选、分页、滚动位置；刷新、分页、失败重试、空态、图片占位及主题颜色已接入。
- 点剧直接推入 `/shortplay-player`，自动检查原生库并播放第一集；播放页不显示主底栏。目录不再持有播放器。
- 现有暂停、拖拽、逐集切换、停止和释放能力沿用。退出等待清理，重复返回不会重复清理；加载中退出防止迟到播放，后台期间返回剧集则延迟首播到前台。
- 默认移动端 Debug/Profile 可见新入口，无需手工 `SHORTPLAY_VALIDATION=true`。Release、审核模式及桌面仍隐藏。首页旧短剧代码本步未改。
- 原生自检和资源统计退出日常播放界面；搜索、缓存、记录入口分别随后续功能交付，本步不放无效按钮。完整选集缩放、沉浸播放及手势属于第 2／3 步。

## 主要文件

- `lib/app/data/shortplay/shortplay_models.dart`：目录元数据、分类、筛选与游标模型。
- `lib/app/services/shortplay/shortplay_api_client.dart`、`shortplay_platform_policy.dart`：签名目录接口与调试入口策略。
- `lib/app/modules/shortplay/{bindings,controllers,views}/shortplay_catalog_*`：目录页面与状态。
- `lib/app/modules/shortplay/bindings/shortplay_player_binding.dart`、`controllers/shortplay_player_route_controller.dart`、`views/shortplay_player_view.dart`：独立播放页及资源所有权。
- `lib/app/modules/shortplay/views/shortplay_native_surface.dart`：允许日常播放隐藏诊断区。
- `lib/app/modules/root/{bindings/root_binding.dart,controllers/root_controller.dart}`、`lib/app/routes/app_{pages,routes}.dart`：导航集成。
- 对应 API、目录状态、目录 Widget、播放路由和返回 Widget 测试及 Root 回归测试。

## 真实接口核对

参考代码固定为 `z234009184/shortplay@e5f5cc52b1001ad2ae3ea307c8b0e5a23be07f02`。
`/nove/home` 及 `/nove/rank` 的五分类、三类榜单各三种筛选，每组首两页，共 22 次请求全部 code=0。
保存脱敏计数于 `shortplay_module_step1_api.json`：仅分类、数量、游标、是否含会话，不保存请求签名、临时播放地址或密钥。

分页使用返回的 `next_offset/session_id`，不能以当前条目数推算 offset；样本存在 9 项对应 offset=10。
核对字段含剧名、封面、简介、集数、分类和推荐热度文案；缺失字段不补造评分或完结状态。
本机取样使用参考项目公开 macOS 签名库在临时目录调用，未替换 App 内已验收的 iOS/Android 库，不能替代真机新目录请求验收。

## 自动验证

- 20 个本次修改 Dart 文件执行 `fvm dart format --output=none --set-exit-if-changed ...`：0 变化。
- `fvm dart analyze` 覆盖短剧模型／服务／模块、Root 修改及相关测试：无诊断；新增返回 Widget 测试单独分析亦无诊断。
- 六个目录/API/路由/Widget/Root 目标测试文件：31 项通过。
- `fvm flutter test --no-pub --reporter expanded`：690 项通过、1 项跳过；之后新增的返回 Widget 测试另行通过（亦纳入上面 31 项）。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，697 条现有 info/warning；本步目标代码无诊断。
- `fvm flutter build ios --debug --no-codesign --no-pub`：成功。之后的前后台修复由真机签名构建重新编译。
- `fvm flutter build apk --debug --no-pub`：成功。Android 本步未安装或人工验收。
- `openspec validate complete-mobile-shortplay-module --strict`、`git diff --check`：通过。
- 代码审查发现并修复：刷新失败重试误追加下一页、剧集返回前退后台导致迟到首播；均先由回归测试复现，再修复通过。
- 全量首轮包含两项刻意新增的红色回归及一次历史服务 tearDown 异常，修复后重跑全量得到上述通过结果。

## 真机交付

`fvm flutter run --debug --no-pub -d <iPhone17>`（没有额外 dart-define）完成签名构建、覆盖安装、启动与文件同步，调试服务已连接。未卸载应用、未修改签名配置。只证明当前构建已运行，功能验收以下面用户反馈为准。

本步构建前后对 70 个受保护文件进行哈希核对，无变化，包括原有短剧代码、依赖清单、Apple 工程／锁文件、VS Code 配置及原有 Gradle 缓存。工作区既有未提交修改继续保留。

两项审查问题修复后已再次只读复核，无新增重要问题。

## iPhone 17 人工清单（待用户反馈）

1. 底栏进入新短剧，确认五分类顺序，推荐／热播／飙升的三种筛选可用。
2. 每类下拉刷新、滑到底分页；断网加载失败后恢复网络点重试。已加载列表刷新失败的重试应重新取首页。
3. 列表滚动后切分类再回来；点剧直接播放，不出现介绍中转页或底栏；返回应保留分类、筛选和位置。
4. 两部剧分别播放、暂停、拖拽、上一集／下一集；连续进出播放页，无残留声音。
5. 加载时返回、播放时返回、快速重复返回；加载中退到后台再回来，不能在后台开始播放或卡死。
6. 日间／夜间切换、不同主题、长剧名与图片失败占位；主底栏和首页原有旧短剧保持可用。

真机播放、流畅度、原生资源释放及视觉效果仍需人工确认。iPhone 11 Pro 与 Android 完整人工验收留在后续；macOS/Windows/Linux 本轮不新增新短剧入口，也未作构建验收。

## 第 1 步 UI 微调（2026-10-14）

按用户反馈缩小全部／男频／女频筛选标签：12 号文字、紧凑胶囊、去除描边与勾选图标；选中态使用淡主题色，保留触摸空间。新增 `views/shortplay_loading_indicator.dart`，在目录、播放准备和原生视频缓冲处复用 20 像素轻量指示；视频上使用浅色，其他区域跟随主题，系统减少动态效果时停止动画。

修改 `shortplay_catalog_view.dart`、`shortplay_player_view.dart`、`shortplay_native_surface.dart` 及新增加载组件。4 文件格式检查 0 变化，目标 analyze 无诊断，目录／返回／验证页 Widget 回归 9 项通过，最终标签密度调整后深浅主题目录 2 项再次通过，`git diff --check` 通过。iPhone 17 签名构建、覆盖安装、启动和调试同步成功；Android 本次未重新构建／实测，其他平台未测。样式观感等待用户真机反馈；本次没有进入第 2 步。
