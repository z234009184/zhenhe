# 完整短剧模块：第 2 步验收记录

日期：2026-10-14。OpenSpec：`complete-mobile-shortplay-module`。
第 1 步及首页 UI 微调已由用户确认通过。本步根据两次真机反馈补齐沉浸播放和跟手翻页；用户已反馈“已测试，目前还可以，可以进行下一步”，第 2 步人工验收通过，开始第 3 步。

## 实现内容

- 视频延伸至顶部导航与状态栏后方；竖版等比铺满裁切，方形、横版和宽屏完整显示。左下为真实剧名和标签，底部为细进度条、选集／当前集／总集数和时间，移除上一集／下一集按钮。
- 竖向 PageView 跟手滚动：当前画面随手指移动，相邻集页面从上下进入；松手吸附，小幅拖动回原页。吸附结束才提交切集；点击视频暂停／继续，暂停图标不截获滑动，进度条与面板独立操作。
- 相邻页使用真实海报及集数预览。本步仍只有一个播放器；数据预热、下一集播放器按第 9／10 步接入，不把海报冒充提前解码的视频。
- 原生 Texture 独立于分页子页保留，按当前会话剧集 ID 跟随原页偏移；释放确认前不把旧画面移到新页，不因离屏而拆掉 Texture。快速翻页沿用既有串行队列，仅最后有效目标创建播放器。
- 加载、缓冲、播放失败及退出清理失败分别呈现。旧会话清理失败时，提示和重试仍在可视目标页；退出清空选集后不跳回第 0 页。退出操作始终有效，清理成功才返回目录。
- 选集面板展示海报、真实剧名／状态／实际集数、可展开滚动简介、30 集分组及当前播放／暂停标识，默认定位当前分组和剧集。只有真实有效且不同的短标题才提供标题列表模式。
- 竖屏底部面板、横向布局侧面板；视频沿动画等比缩到面板外，保留同一 Texture 元素和原生会话，持续播放。展开时隐藏控制层和标签，锁定分页；点击上方视频、关闭或首次返回收起，选择后关闭并切集。
- 短屏、大字号和长简介可滚动，网格保留操作空间。面板跟随 Danbo 明暗主题，导航复用玻璃按钮；视频底面保持黑色。
- 缓存状态在第 7 步真实能力接入；自动连播、音量亮度和主动横屏属于第 3 步，倍速／清晰度／定时与弹幕属于第 5／6 步。

## 真实接口与文件

固定参考提交 `e5f5cc52b1001ad2ae3ea307c8b0e5a23be07f02`，参考播放器与选集实现，不升级原生库或依赖。

两份真实 `/nove/directory` 响应均成功：`book_info` 包含剧名、简介、状态、海报和声明数量；实际列表分别 60、90 集，其中第二份声明 81，界面采用真实可播放数量。已知状态 1／2 显示连载中／已完结，未知值隐藏。取样标题均为序号标题。脱敏证据见 `shortplay_module_step2_api.json`。

`fetchEpisodeDirectory` 消费同一次目录请求；可选资料缺失、结构错误、空标题或不同书 ID 不阻断有效剧集。旧 `fetchEpisodes` 保持兼容，临时播放地址／密钥仍只在内存。

主要文件：

- `lib/app/modules/shortplay/views/shortplay_player_view.dart`、`shortplay_episode_pager.dart`、`shortplay_player_controls.dart`、`shortplay_episode_panel.dart`：播放、分页、控制区和面板。
- `models/shortplay_player_layout.dart`、`shortplay_episode_groups.dart`：比例、面板不重叠布局、分组和标题资格。
- `controllers/shortplay_playback_controller.dart`、`shortplay_validation_controller.dart`：会话表面归属及可选目录元数据；沿用清理／取消／generation。
- `lib/app/data/shortplay/shortplay_models.dart`、`lib/app/services/shortplay/shortplay_api_client.dart`：真实目录资料兼容。
- 对应模型、目录、播放器、面板和返回测试，以及当前 OpenSpec 设计／任务。

## 自动验证

- `fvm dart format --output=none --set-exit-if-changed <16 个本步 Dart 文件>`：0 变化。
- `fvm dart analyze lib/app/modules/shortplay lib/app/data/shortplay lib/app/services/shortplay test/app/modules/shortplay test/app/services/shortplay/shortplay_directory_test.dart`：无诊断。
- `fvm flutter test --no-pub test/app/modules/shortplay test/app/services/shortplay test/app/data/shortplay test/app/modules/root/controllers/root_controller_test.dart`：102 通过。
- `fvm flutter test --no-pub --reporter expanded`：709 通过、1 既有跳过、0 失败。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，350 既有 info／warning，本步目标无诊断。
- `fvm flutter build apk --debug --no-pub`：成功；Android 本步未安装／人工验收。
- iPhone 17 正常 `fvm flutter run --debug --no-pub -d <iPhone17>`：签名构建成功，沿用原签名，无额外验证参数。首次启动因设备锁定未完成；用户解锁后再次正常运行，签名构建 28.4 秒完成，通过设备应用 Bundle ID 与进程路径匹配确认新版 Danbo 在 iPhone 17 启动（PID 6030）。Flutter 随后报告调试服务连接重置；再次读取设备进程仍确认 PID 6030 存活，因此已启动应用但未建立持续调试连接。安装启动不代表功能验收，用户随后反馈本步测试通过。
- Widget 覆盖 390×844、844×390、320×640、320×568、568×320、320×480，1.4／2.0 字号、300 集当前第 276 集、有效标题列表；方形及 4:3／3:2／16:9 不裁切。
- 新回归先确认旧实现拖动时视频不移动，再验证跟手位移、相邻页进入、取消拖动回原页；暂停中心滑动、进度条不切集；原生停止挂起时连续翻两页，旧表面留在旧页，恢复后只创建最后目标。
- 开关面板保持相同 Texture 元素，不调用新的 create／pause／dispose；跨组选择才切集。切集清理失败、退出清理失败、两者连续发生时重试按钮均在可视区域。
- 独立审查发现的失败提示离屏问题已复现并修复，三项独立探针复测通过，无剩余阻塞问题。
- `git diff --check`、OpenSpec 严格校验通过。70 个受保护文件哈希无变化，保留旧短剧、依赖、Apple 配置／锁文件、VS Code 配置及原有 Gradle 修改。

Widget 的 Texture 为空测试表面；上述自动结果不能替代真机画面、流畅度和资源释放验收。iPhone 11 Pro、Android 和桌面功能本次未人工验证；桌面新入口仍关闭，Profile 性能尚未验收。

## iPhone 17 人工清单

1. 从目录进两部剧，确认顶部沉浸画面、左下标题／标签、底部选集和时间；点击暂停／继续与进度拖拽正常。
2. 缓慢上／下拖：画面跟手、相邻页进入；小幅拖后松手回原页；翻过后集数正确。暂停时也可翻页；快速连续翻页最终只有目标集声音和画面。
3. 播放中开选集：视频等比缩小、面板不遮挡且持续播放。面板滚动不切集；关闭／点视频／首次返回恢复尺寸与进度。
4. 当前标识和30集分组定位正确；长简介展开滚动收起，跨组选择首集／末集后关闭播放。暂停开关面板仍暂停。
5. 首末集不能越界。切集／加载中立即返回，返回后无残音、迟到画面；若失败，重试与返回可操作。
6. 退后台／锁屏后回来，重复开关面板及进出播放页。明暗主题、大字号和长剧名无溢出；目录位置与首页旧短剧正常。

第 2 步人工通过后再进入第 3 步。
