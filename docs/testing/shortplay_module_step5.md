# 短剧模块第 5 步：倍速、清晰度和定时关闭

状态：实现与自动验证完成后交付 iPhone 17；人工通过前不进入第 6 步。第 4 步已收到用户通过反馈。

## 功能与入口

右上角“播放菜单”改为播放设置：竖屏底部面板、横屏右侧面板，内容可滚动。根据用户截图改用柔和的主题底色、无边框分段选项和浅层圆角；不新增无功能的缓存/弹幕入口。

设置与选集共用页面内布局动画，展开时视频等比缩到剩余区域，继续播放；不使用遮挡画面的独立模态弹窗，不重建原生播放器或 Texture。点击画面、关闭按钮、返回，或下滑竖屏拖动柄可收起。自定义定时键盘弹出后按完整屏幕判断方向，并为缩小的视频保留空间；大字体和窄屏选项自然换行。

- 倍速：0.5、0.75、1、1.25、1.5、2；模块内保存选择，后续剧集和重新进入沿用。暂停时设置保持暂停。
- 播放画面长按临时 2 倍，显示提示；松手/取消/切集/后台恢复原倍速，不改变暂停意图。长按不触发单击暂停。
- 清晰度仅展示本集真实可播放编码提供的档位；默认继续优先 720p。切换经原串行队列，保留位置与暂停状态；失败且清理已完成时尝试用仅存内存的原播放参数恢复。回退失败仍保留重新播放和返回入口。
- 定时：15、30、60 分钟、自定义 1–180 分钟、本集结束；使用现有 PlaybackSleepTimer。截止时间跨集保留，按真实时间计算。到期停止并释放资源，留在页面显示“定时已结束 / 继续播放”，不自动下一集；手动继续或选集可重新播放。
- 回前台先处理已到期的停止，再恢复播放器前台资格，不短暂恢复声音。退出释放定时器，迟到回执失效。

## 修改范围

- `lib/app/modules/shortplay/controllers/shortplay_playback_settings_controller.dart`：设置编排、临时倍速、复用定时器及失效版本。
- `shortplay_player_route_controller.dart`：设置所有者、自动连播门禁、前台恢复、切集前置等待的停止代次保护。
- `shortplay_validation_controller.dart`：真实档位重解析、保位置/暂停的串行切换与原档位回退。
- `shortplay_playback_controller.dart`：真实速度、下一会话目标速度、有界串行原生写入和内存 source。
- `views/shortplay_settings_panel.dart`、`shortplay_player_view.dart`、`shortplay_gesture_layer.dart`：设置面板、到期继续入口及长按提示；`models/shortplay_player_layout.dart`：设置面板高度与键盘情况下的方向判定。
- `lib/app/services/shortplay/shortplay_api_client.dart`、`shortplay_library_service.dart`、`lib/app/data/shortplay/shortplay_models.dart`：档位解析、模块倍速独立存储键、仅内存的档位信息。
- `third_party/danbo_shortplay_native/lib/src/native_playback.dart`、`ios/Classes/SPNativePlayback.mm`、`android/src/main/java/com/danbo/shortplay/NativePlaybackSession.java`：setSpeed 通道，AVPlayer/Media3 实现；不更新预编译解密或签名库。
- 对应 API、设置、生命周期、长按和主题 Widget 测试；原切集/播放器测试仅补新桥接口。新增原生通道与生产 AVPlayer 回归。

首页旧短剧、全局播放器偏好、Supabase、依赖、签名与 Bundle ID 没有本步修改；继续保护原工作区。

## 真实接口与原生证据

脱敏证据 `shortplay_module_step5_api.json`：真实目录 96 集中的一集提供 360p、480p、540p、720p、1080p，均为 bytevc1；逐档 `/algorithm/spade` 返回合法 32 位十六进制 key。只保存档位、编码和校验布尔值，未保存 ID、地址、密钥、签名或响应体。原生签名使用参考仓库已有库做只读接口核验，不把桌面库加入产品。

`third_party/danbo_shortplay_native/test/ios/run_paused_session_test.py` 在 Mac 宿主运行生产 AVPlayer、资源加载与 Texture 生命周期；只替代 Flutter、iOS 刷新时钟和外部 C 读取边界。验证暂停修改 1.5/2 倍仍暂停、play 恢复保存速度、非法速度拒绝、释放后资源统计归零。它不代表 iPhone 声画、解密播放或真实帧率验收。

参考原生 API：[Apple AVPlayer](https://developer.apple.com/documentation/avfoundation/avplayer) 和 [Android Media3 Player](https://developer.android.com/reference/androidx/media3/common/Player)。iOS 使用保存的 rate 和音调算法，保持最低 iOS 13；Android 使用现有 Media3 的 setPlaybackSpeed，不增加依赖。

## 竞态回归

- API 测试验证支持编码过滤、档位去重、默认 720p、指定档位仅取对应 key、缺少档位失败，不提供虚构档位。
- 清晰度暂停切换保留位置；解析失败回退；迟到档位请求不能覆盖新剧集。
- 定时截止时间跨集保留；本集结束只消费当前完成事件，阻止自动连播；后台到期不先出声。
- 独立审查发现三项，均补红灯再修复：后台到期后手动继续没有前台资格、到期后等待临时倍速恢复的旧切集复活、旧会话倍速回执导致下一集速度与设置不一致。
- 修复将停止代次扩展到父类切集队列之前的等待；定时停止不等待倍速回执；用户目标速度立即用于新会话，旧回执不能丢掉目标。
- 全量测试还捕获定位后完成事件失效的竞态：定时消费 await 后必须再次检查当前 completedEpisodeId，不能按旧完成 ID 自动切集。
- Widget 测试覆盖 320pt 竖屏、740×350 横屏、字体 1.4、明暗、滚动设置与长按松手；外部异步边界与 Widget 微任务分别冲刷，无生产固定等待补丁。

## 最终验证

最新格式、分析、全套测试、平台构建与安装结果在完成后补记。测试修复过程中的失败均已记录，不以旧一轮绿灯替代最终结果。

Android 本步做桥接口/构建回归，人工验收按总计划留到收尾；iPhone 11 Pro 延后，桌面不加入口、本步不做桌面构建。Profile 声画流畅度和内存仍需后续设备验收。

## iPhone 17 人工测试清单

1. 右上角打开播放设置，竖屏视频等比缩到上方、横屏缩到左侧，面板不盖住视频且播放不中断；点击画面/关闭/返回均能收起，恢复全屏。设置→选集仍正确缩放；明暗配色、长剧名、大字体和自定义定时键盘没有遮挡，长内容可滚动。
2. 六档倍速各播放一次，检查声画与音调；暂停后改速度仍暂停，继续使用新速度。切集、返回重新进入和重启后仍保留模块选择。
3. 播放中长按出现“2 倍速播放”，松手回原速度；反复按/松、切集、进后台测试。暂停时长按不恢复播放，也不会误翻页/暂停。
4. 在播放与暂停状态各切两次清晰度，位置和暂停状态保留；弱网或断网切档失败后原档位可恢复或有重试入口，返回始终有效。
5. 定时选“本集结束”：到片尾停止、没有自动下一集和残音；点“继续播放”真正恢复播放。
6. 自定义 0/181 提示范围，1 分钟可开启；跨集后截止时间不重置，到期停止并释放。暂停也按真实时间到期。
7. 设 1 分钟后退后台，超过 1 分钟回来无短暂声音；手动继续正常。临近到期时切集、切清晰度、长按及退出不重新播放；退出后新页面不继承旧定时。
8. 保持前几步搜索→播放→续播、上下翻页/自动下一集、定位拖拽、选集缩放和旧入口正常。

本步人工通过后才进入第 6 步真实弹幕。

## 最终检查补记

- 本步 20 个 Dart 文件格式检查：0 变化；短剧模块、数据/服务及对应测试、原生桥 Dart 分析无诊断。
- 全仓 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，350 个既有 info/warning，无新增诊断。
- `fvm flutter test --no-pub --reporter compact`：最终 771 通过、1 项既有跳过、0 失败。
- 原生 Dart 通道/签名回归 11 通过；生产 AVPlayer 会话倍速/暂停/释放回归通过。
- 最终 Android Debug 构建成功（34.8 秒）；检查 APK 内核确含最后一条完成事件有效性校验。
- iOS 现有签名 Debug 构建成功（最终详细构建 29.1 秒）；使用 `build/ios/Debug-iphoneos/Runner.app`，签名验证通过，内核完整包含最终 Route 源码。构建打印的 `build/ios/iphoneos/Runner.app` 为旧镜像，本步没有清缓存或改平台工程，安装实际最新 Debug 产物。
- iPhone 17 最新包覆盖安装成功；首次启动被设备锁定拒绝，等待用户解锁后重试。安装没有卸载应用或清用户数据。
- OpenSpec 严格验证、`git diff --check` 通过；本步前的受保护文件哈希无变化，保留旧短剧及用户原修改。

以上只证明自动逻辑、构建和安装；声画、主题观感、真实清晰度切换、后台/锁屏及“继续播放”以 iPhone 17 人工清单为准。

启动补记：用户已解锁。直接 devicectl 启动被 FlutterEngine 拒绝，控制台确认 iOS 14+ 真机 Debug 包需要 Flutter tooling/Xcode 运行。最终 Debug App 打成临时 IPA，经 fvm flutter run --use-application-binary 启动；已确认 Danbo 进程和 Dart 启动日志，无线调试服务发现较慢不作为播放验收证据。

## 播放设置视觉修订

- Widget 先复现设置遮挡视频，随后覆盖竖屏/横屏的视频比例、面板不重叠、Texture Element 不变、没有额外原生播放调用和关闭恢复；增加自定义定时键盘避让回归。
- 纯布局回归固定键盘弹出后的竖屏方向；设置面板测试使用实际 ThemeManager 明暗状态，避免只切局部 ThemeData。
- 临时测试使用本机字体检查 393pt 竖屏与 844pt 横屏的明暗布局，未向产品添加字体/依赖。测试 Texture 不提供真实画面，此证据只用于排版；iPhone 视频观感需人工复测。
- 本次六文件最终格式检查 0 变化，模块及测试分析无诊断；全套 774 通过、1 项既有跳过。最后补充点击视频收起后的对应三文件测试 11 通过。
- iOS Debug 构建成功（37.6 秒）、Android Debug 构建成功（36.0 秒）；逐文件核对两端内核含本次最终布局与设置源码，iOS App 签名验证通过。只使用实际最新 Debug App 制作临时 IPA，已发起 Flutter tooling 安装启动；设备在此期间锁屏，等待用户解锁后核对实际运行。
- 用户解锁后重新运行同一已验证 IPA；已核对安装目录对应的 Danbo 进程正在运行，并收到 Dart 启动日志，确认新版启动。无线调试发现仍可能较慢，不把调试连接状态或启动证据记为人工播放通过；第 5 步仍等待用户复测。
