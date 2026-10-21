# 第10/11步合并交付与新短剧体验优化

2026-10-15。用户已验收第9步，授权第10/11步连续实施，并追加新短剧首页、美观与加载/退出体验优化，回来后统一真机验收。**代码与自动检查完成，人工验收尚未完成。** 首页旧短剧独立保留。

## 本轮实现

- 当前播放＋下一集静音暂停预备，最多两个原生会话；创建中与清理中的会话也占名额，释放失败不绕过创建第三个。预备不获得媒体控制/常亮权。
- iOS AVPlayer、Android ExoPlayer增加静音设置；Dart多个会话共享一个原生事件流，按请求与代次过滤。先停止并释放旧会话，再把预备会话交给当前页面，沿用纹理与首帧，不再次创建播放器。
- 下一集数据预热成功后串行准备播放器；Wi-Fi默认、移动网络开关保持。后台、网络策略禁止、缓冲、退出及内存告警释放预备；预备不成功仍走正常加载。只有当前播放器可播放声音。
- 上下滑动露出下一集已准备好的真实首帧；未准备完成仍用原海报过渡，允许正常滑动。取消滑动不切换声音。
- 下一集命中预备时仍优先本地缓存。交接失败的普通加载保留最新暂停意图；原第9步最近两集来源复用保留，返回上一集不强制重复解析，但不承诺与已预备下一集同样快。
- 修复本地第N集→在线预备第N+1集后旧缓存绑定未解除，删除第N集缓存会误停当前播放的问题。
- 首页保留五分类与真实字段，调整导航间距、分类下划线和列表层次：轻量海报列表、清晰底面、小排名角标、简介与集数主次分明。八主题、明暗模式和大字体兼容，未增加假评分/假完结状态。
- 初始加载显示淡海报与小加载指示，缓冲保留现有画面。去掉“正在准备画面／正在停止播放”等内部阶段文字；返回等待反馈移到返回按钮。仍等待资源安全释放后退页，失败保留重试返回，未冒险提前销毁纹理。

## 主要文件

- `lib/app/modules/shortplay/controllers/shortplay_prepared_slot.dart`：单预备槽与清理占位。
- `shortplay_playback_controller.dart`、`shortplay_validation_controller.dart`、`shortplay_player_route_controller.dart`：静音准备、交接、竞态及缓存绑定。
- `lib/app/services/shortplay/shortplay_prewarm_service.dart`：数据预热完成后交由路由准备播放器。
- `lib/app/modules/shortplay/views/shortplay_episode_pager.dart`、`shortplay_player_view.dart`：预备首帧过渡与加载/退出反馈。
- `shortplay_catalog_view.dart`、`shortplay_series_tile.dart`：目录布局、主题与列表细节。
- `third_party/danbo_shortplay_native/`：共享事件通道、两端静音与会话容量，未更换原始加密/签名二进制。
- 新增预备控制器、预备槽、双播放器路由、相邻首帧及全链路测试；扩展原生通道/容量测试。

视觉布局参考用户提供截图及固定版本 [shortplay](https://github.com/z234009184/shortplay/tree/e5f5cc52b1001ad2ae3ea307c8b0e5a23be07f02)，已核对 `lib/pages/home_page.dart` 的分类/列表思路，按 Danbo 已批准布局适配，没有照搬其底栏和固定白色主题。

## 自动验证

- 目标18个Dart文件 `fvm dart format --output=none --set-exit-if-changed ...`：0改动。
- `fvm dart analyze lib/app/modules/shortplay lib/app/services/shortplay test/app/modules/shortplay third_party/danbo_shortplay_native/lib`：No issues found。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，350项既有提示。最终新增审查修复经目标检查无诊断。
- `fvm flutter test --no-pub --concurrency=2 --reporter compact --exclude-tags visual`：876通过，1原有跳过；其中1项为本轮临时视觉截图测试，检查后移除，保留的仓库用例875项。截图只用测试数据与本机字体检查排版，不是接口/真机验收。
- 插件目录 `fvm flutter test --no-pub`：16通过。
- Android `JAVA_HOME=$(/usr/libexec/java_home -v 17) ./gradlew :danbo_shortplay_native:testDebugUnitTest --console=plain`：5项通过。
- iOS `run_paused_session_test.py` 与 `run_local_session_test.py`：生产会话与真实本地H264首帧、暂停、缓冲恢复、资源回收测试通过；增加第二会话静音暂停及第三会话拒绝覆盖。网络/Flutter纹理时钟由测试替代，不能视为iPhone真网体验证据。
- 聚合回归：搜索→播放→切集→缓存→重建服务→本地续播/拖拽/切集→删除；真实目录/文件/记录服务连接，网络与原生读取用测试替代。
- 预备失败回退暂停意图、缓存解绑误停均先失败后修复。独立终审1项Important已修复，无Critical/Minor。全仓回归曾发现暂停UI遗漏响应式订阅，已修复并通过全部选集手势用例及最终全仓测试。
- 首页八主题×明暗、320宽2倍字体、搜索/记录列表、播放器选集横竖屏与缩放回归通过。明暗目录本机渲染截图已检查，最终真机观感待用户确认。
- `git diff --check`通过；不提交/推送、不clean、不重置用户原有混合改动。

## 构建与安装

- iOS最终 `fvm flutter build ios --profile --no-pub` 通过（Xcode 60.5秒）；`codesign --verify --deep --strict`通过。首次SPM网络解析失败，使用已有Package.resolved解析成功后构建，未删除缓存/锁文件或升级依赖。
- iPhone17：Profile包覆盖安装并启动成功，PID17119，进程路径与本轮安装路径一致。未代表已完成实际播放/性能验收。
- Android最终 `fvm flutter build apk --debug --no-pub` 通过（Gradle28.2秒）；沿用历史授权，仅对测试APK临时使用现有release签名，工程签名配置未改。PELM00覆盖安装成功，启动进程PID13362；设备通知/锁屏层在上方，未做人工交互验收。
- iPhone11 Pro：设备已连接，但系统返回未近期解锁，安装未完成。用户回来后再补，不重复打扰。
- 最终Android临时签名包 `/tmp/danbo-shortplay-step10-11.apk`；iOS包 `build/ios/iphoneos/Runner.app`。
- macOS/Windows/Linux未增加入口，未在本轮构建或人工测试。正式Release默认入口按原计划继续等待移动端最终人工验收。

## 回来后统一人工清单

优先iPhone17 Profile；然后Android；最后iPhone11 Pro解锁安装同版补验。

1. 首页五分类、筛选、刷新分页；返回保持滚动位置，浅色/深色主题；顶部搜索、缓存、播放记录可正常进入。
2. 未缓存剧集冷启动；Wi-Fi稳定播放几秒后上下滑下一集，再返回上一集；连续快速滑动、反向取消滑动、选集跳转，只有最终目标播放、只有一个声音。对比预备前后首帧耗时，本轮未伪造真机数字。
3. 暂停后等候、切集、清晰度切换、失败重试；确认不会无故自动播放或卡在暂停。弱网时可重试、可退出。
4. 选集/更多弹层视频缩小不重建；竖屏进度和选集保留，横屏单击控制层显隐；长按2倍速、清晰度、定时关闭、弹幕同步。
5. 搜索→播放→关闭页面→历史续播；重启后恢复；删除记录后迟到回调不恢复已删除内容。
6. 缓存两集→飞行模式从缓存页进入、切集拖拽；普通入口播放缓存集也走本地。后台暂停下载/回前台继续、重启恢复、取消、删除、异常重试。
7. 已缓存第N集切到预备在线第N+1集后删除旧缓存，当前播放继续；删除正在播放的本地集先停止。
8. 连续切集后返回，反复进入退出、前后台/锁屏；无残音、无旧画面回写。iPhone11 Pro重点看内存与预备降级；Profile首帧与内存需要设备实测，Debug卡顿不当最终性能结论。
9. 首页旧短剧仍独立正常；移动端新tab可见，桌面不新增入口。最终确认后再开启正式Release默认入口。

## 实施裁决

沿用当前混合工作区与本轮前快照作审查基线，未创建丢失未提交依赖的新工作树；用户明确合并10/11并追加UI优化，跳过中间人工门禁，最终人工门禁仍保留。保留Release门禁的代价是正式包入口需要最后一次确认后启用；当前Debug/Profile可完整测试。没有延期的Minor代码审查项。

最终包一致性：Android签名包中9个本轮业务Dart源码逐字与最终工作区核对一致。OpenSpec strict验证通过。最终执行记录保留在 `.superpowers/sdd/shortplay-step10-11/progress.md`；尚未提交代码，不清理用户工作区。
