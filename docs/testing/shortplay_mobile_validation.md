# 移动端独立短剧验证记录

> **2026-10-20 更新（当前行为以此为准）**：短剧数据源已改为红果直连，`api.weeou.com` 中转、`libweeou_sign.so`、`WeeouSign.xcframework`、原生 `sign` 方法与 `signAvailable` 字段均已删除；`probe()` 只检查解密库。短剧入口也不再依赖 `SHORTPLAY_VALIDATION`，Android/iOS 的 debug/profile/release 默认显示。下文各步骤是当时的历史记录，其中的开关与签名库描述不再适用。

## 第 1 步：独立 Tab 与首页旧短剧共存

- 日期：2026-10-13。
- 状态：实现、自动检查和测试版本安装完成；用户后续明确授权进入第 2 步，完整人工脚本未全部逐项确认。
- 构建：当前工作区 Debug，`SHORTPLAY_VALIDATION=true`。未修改应用版本，未提交或发布。
- 范围：只增加移动端独立导航和阶段说明；没有接入 shortplay 原生库、接口、目录或播放器。
- 首页原短剧分类、旧独立路由、Controller 和历史逻辑未修改。受保护文件在交付前按本步开始时 SHA-256 核对。
- 新 Tab 只在 Android/iOS、非审核、非 Release 且显式开启验证开关时出现；其他构建保留原导航。

### 本步文件

- 导航：`lib/app/modules/root/{bindings/root_binding.dart,controllers/root_controller.dart,views/root_view.dart,models/root_tab_destination.dart}`。
- 共享导航组件：`lib/app/common/liquid_glass_bottom_nav_bar.dart`、`lib/app/design/glass/app_glass_side_navigation_rail.dart`。
- 独立模块：`lib/app/modules/shortplay/{bindings/shortplay_validation_binding.dart,controllers/shortplay_validation_controller.dart,views/shortplay_validation_view.dart}`。
- 平台策略：`lib/app/services/shortplay/shortplay_platform_policy.dart`。
- 测试：root 下的 Controller/导航测试、shortplay 平台策略测试，以及音乐/电视测试替身的导航参数适配。

### 自动检查

| 检查 | 结果 |
| --- | --- |
| 导航测试先失败再实现 | 原实现找不到新增“短剧”入口，符合预期失败 |
| `fvm dart format --output=none --set-exit-if-changed <本步 Dart 文件>` | 通过 |
| `fvm dart analyze <本步 Dart 文件及测试>` | No issues found |
| `fvm flutter test --no-pub --dart-define=SHORTPLAY_VALIDATION=true test/app/modules/root test/app/services/shortplay` | 23 项通过，包含运行平台/开关、审核模式、手机/宽屏、我的索引、连续切 Tab、返回行为 |
| `fvm flutter test --no-pub --reporter compact` | 629 项通过，1 项原有跳过，0 失败；包含首页分类、旧短剧退出、音乐和电视回归 |
| `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` | 退出 0，0 ERROR；350 条 warning/info，本步文件单独分析无诊断 |
| `git diff --check` | 通过 |

测试中的页面替身用于隔离网络/全局服务；不能代替真机旧短剧播放和退出验收。

### 构建与设备

| 平台/设备 | 命令与实际结果 |
| --- | --- |
| Android PELM00，Android 12/API 31 | `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true` 成功。初次覆盖安装因签名不同失败；用户明确同意后，仅对该 Debug APK 使用项目已有 release 签名重新签署，`adb install -r` 成功并启动。未卸载、未清除数据、未修改工程签名配置 |
| iPhone 17，iOS 27.0 | `fvm flutter run -d <iPhone17> --debug --dart-define=SHORTPLAY_VALIDATION=true --no-resident` 构建、使用既有签名安装和启动成功，退出 0。本步直接验证签名构建，未另外重复无签名构建 |
| Mac，macOS 27.0/ARM64 | `fvm flutter build macos --debug --dart-define=SHORTPLAY_VALIDATION=true` 成功并启动。实际 UI 检查：根导航只有首页/电视/我的；首页纪录片后的短剧按钮仍在，可进入推荐/剧场/追剧独立页，再返回首页 |
| iPhone 11 Pro | 能被 Flutter 发现；本步未安装，按计划第 3 步开始补原生库设备验收 |
| Windows/Linux | 只有平台策略自动测试，没有本机环境，未构建或运行 |

Flutter/CocoaPods 构建曾自动改写 iOS 工程的格式/兼容字段；交付前恢复至本步开始时的精确 SHA-256，保留用户原有工程改动。没有新增依赖或修改原生库。

Android 已签测试包：`/tmp/danbo-shortplay-step1-signed.apk`；普通 Debug 产物：`build/app/outputs/flutter-apk/app-debug.apk`。两者代码相同，仅前者使用本次获授权的签名以便覆盖手机现有安装。

### 用户人工测试清单（待反馈）

在 PELM00 和 iPhone 17 各执行一遍：

1. 打开 Danbo，底栏依次是“首页、电视、短剧、我的”。
2. 点击底栏“短剧”，看到“短剧播放验证 / 原生库尚未接入”，此步没有播放是预期行为。
3. 返回首页，点击纪录片后的原“短剧”分类：仍进入原独立页面，原推荐/剧场/追剧可用。播放并返回，检查原有退出体验。
4. 首页 → 电视 → 新短剧 → 我的 → 首页切换 10 轮，包含快速连续点击；标签与内容对应，不串页，“我的”正常显示。
5. Android 新短剧 Tab 按系统返回键，回到首页。iPhone 用底栏切回首页。
6. 如设备支持横屏，检查宽屏导航；窄屏和 820dp 宽屏已有布局测试，但尚不能替代平板真机验收。
7. Mac 检查没有新增 Tab、首页旧入口仍在，并抽查旧短剧进入和返回。

用户反馈（2026-10-13）：VS Code 重新运行 iPhone 后底栏只有三项。核查发现 VS Code 启动配置及当前 iOS 生成配置都没有 `SHORTPLAY_VALIDATION=true`。已在 `.vscode/launch.json` 增加“danbo（移动端短剧验证）”Debug 配置，并给已有 iPhone 17 专用配置补上验证参数。普通 Flutter/发布配置仍不开启新 Tab。

复测方式：先停止当前调试，再选“danbo（移动端短剧验证）”并选择 iPhone，重新启动；编译参数变化不能只依靠热重载。本次只修复启动配置，未改页面或平台策略。

后续反馈（2026-10-13）：Android 首页旧短剧使用 FVP 时出现 `media open error`；用户切换为系统播放器后确认正常。未修改旧解析流程或播放器代码。用户明确要求“这个先这样吧，我们接着进行下一步吧，优先做好新短剧”，因此按用户指示暂缓 FVP 排查并进入第 2 步。此授权不等于所有第 1 步人工脚本均已逐项执行，也不代表 FVP 问题已修复。

本步不证明新短剧播放、切集、解密、预加载或原生资源释放正常；这些按后续步骤分别实施和验收。

## 第 2 步：Android 原生库接入与自检

- 状态：实现、自动验证及 Android 覆盖安装完成，PELM00 修复版人工自检通过；用户已确认 5 次进退及重复自检通过，并授权进入第 3 步。
- 新增 `third_party/danbo_shortplay_native/`，仅声明 Android 平台。插件注册不加载库，点击新 Tab 的“检查原生库”后才在后台线程加载。
- 两库原文件来自已固定上游 commit；SHA-256、JNI 导出、C 签名 ABI、调用方缓冲区和许可限制见插件 README。
- 自检真实检查两库加载和符号；用固定无敏感内容的 UTF-8 字符串调用真实签名函数，不调用接口、不创建播放器。解密库本步只检查加载/符号，没有做解密成功的声明。
- UI 显示库状态、签名调用是否成功、ABI、页面大小；不显示签名或密钥。正在检查时按钮禁用，切走使结果失效并等待当前调用完成，重新进入可重试。
- PELM00 实测 ARM64、4096 字节页面。解密库 LOAD 对齐 4 KB；16 KB 设备主动返回不可用，待有兼容二进制再验证。
- iOS 尚未接入，保持阶段说明；Mac/Windows/Linux不增加新 Tab。此插件无 OkHttp/Media3 依赖，宿主 OkHttp 前后均解析为 3.8.0，未做全局升级或回退。

人工脚本：PELM00 → 底栏新“短剧” → “检查原生库”，预期两库加载和签名调用均通过；新 Tab 与首页间进退 5 次，检查不崩溃、可重复自检。首页旧短剧继续使用用户选择的系统播放器。iOS 原生库接入须等本步明确通过并允许继续。

第 2 步自动验证与安装记录（2026-10-13）：

- `fvm dart format --output=none --set-exit-if-changed`：目标 9 个 Dart 文件无变化、无配置警告。
- 目标 `fvm dart analyze` 无诊断；全仓 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 为 350 条既有 warning/info、0 ERROR。
- 插件 `fvm flutter test --no-pub --reporter compact`：5 项通过；带 `SHORTPLAY_VALIDATION=true` 的导航、自检及平台门禁测试：28 项通过。
- 宿主全量 `fvm flutter test --no-pub --reporter compact`：最终 634 项通过、1 项跳过。首次执行既有扫码凭据测试出现 path_provider 异步 MissingPluginException；单独重跑 3 项及全量重跑均通过，未修改该业务或测试。
- `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true`：成功。沿用用户授权临时使用现有 release 签名，`adb install -r` 成功，保留用户数据；未修改工程签名配置。
- 真机启动后、点击自检前检查进程映射，两个上游库及本地桥均未加载。关闭验证开关的禁止调用由测试覆盖，本轮未另装普通构建进行实机对照。
- `git diff --check`、OpenSpec strict 校验通过；首页、旧短剧、AppSession、Android 签名配置及 iOS 工程与本步开始快照一致。
- 本步未重新构建或实测 iOS、macOS、Windows、Linux；插件仅声明 Android。16 KB Android 设备未验证且当前主动禁用。
- 待人工确认：连续 5 次进退及重复自检；真实签名自检已由用户确认通过。自动测试和安装成功不能代替此项验收。

第 2 步人工反馈修复（2026-10-13）：用户反馈签名调用未通过。PELM00 独立原生探针确认同一固定输入返回 41、签名文本有界长度为 40。桥接层误将末尾 NUL 作为签名字符检查，导致误拒绝；现改为校验有界终止文本及两种长度约定，保留无终止符、空值、超长和非法字符拒绝。旧逻辑回归断言失败，新原生回归通过，同机真实签名库调用校验通过。用户随后确认“已允许安装，自检通过”；5 次进退仍待确认。

修复验证命令：`c++ -std=c++17 third_party/danbo_shortplay_native/test/native/sign_result_test.cpp -o /tmp/danbo-sign-result-test && /tmp/danbo-sign-result-test` 通过；`fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true` 通过。改动仅原生返回值校验及对应测试/说明，未修改 Dart、首页或旧短剧。

修复版标准覆盖安装 `adb install --no-incremental -r` 返回 Success；用户已确认页面自检通过。本次仅更新验收记录，不修改代码、不进入 iOS 步骤。

## 第 3 步：iOS 原生库与自检（2026-10-13）

- 用户已确认第 2 步连续切换 5 次、再次自检通过，并明确授权本步；第 4 步尚未授权。
- 新增插件 `ios/Classes/DanboShortplayNativePlugin.{h,mm}`、`ios/danbo_shortplay_native.podspec`、两套原始 `ios/Frameworks/*.xcframework`；补 iOS 平台声明，依赖产物由 pub get / pod install 生成。
- 宿主仅放开已有验证 Controller 的 iOS 自检门禁，页面按平台显示标题及准确的兼容性说明。保留后台串行调用、退出等待、generation 失效和无敏感签名输出。
- 原生桥引用实际流符号和签名函数，probe 不打开流；注册不执行算法。静态链接不同于 Android 动态加载，入口关闭时不调用新库功能。
- 两套原始 archive 的 SHA-256、平台、minOS 已核对并记入插件 README。当前实际宿主最低 iOS 为 15.0，未调整；未修改 Bundle ID、签名、AppDelegate 或全局链接参数。
- 上游两套 XCFramework 使用同名 Headers 目录，CocoaPods 复制会覆盖头目录，插件局部搜索路径显式指向原始头文件；未修改生成的 Pods 文件。
- iOS 新入口测试接入前失败、接入后通过。带验证开关的导航/平台/自检测试 29 项通过；插件协议测试 7 项通过；目标静态检查无诊断，全仓 350 条既有 warning/info、0 ERROR。
- 签名库读取时间和随机数据；当前协议测试覆盖相同 UTF-8 参数及安全错误映射，不声称两次生产调用签名逐字一致。跨端固定时间/熵的黑盒输出等价性未验证，实际接口验签留第 4 步真实接口确认。
- 待完成并记录：无签名构建、现有签名真机启动；人工脚本为 iPhone 17 自检与 5 次进退后再次自检、iPhone 11 Pro 一次自检、PELM00 一次回归。未完成的设备验收不得标成通过。

第 3 步构建检查：无签名 iOS Debug 构建成功（`fvm flutter build ios --debug --no-codesign --dart-define=SHORTPLAY_VALIDATION=true`）；产物 `Runner.debug.dylib` 中七个解密流符号及 `weeou_sign` 均实际存在，解密符号为局部符号，probe 通过强引用地址检查不依赖动态导出。全量宿主测试 635 项通过、1 项跳过。此时签名真机启动仍在执行，不能将无签名构建标为设备通过。

第 3 步设备进度：

- iPhone 17：现有签名构建成功，`codesign --verify --deep --strict` 通过；安装启动流程已输出 Dart/GetX 应用运行日志。Flutter 无线 VM Service 发现超过75秒，不能据此推断页面自检成功；用户页面验收待确认。
- iPhone 11 Pro：使用同一已签名产物启动，CoreDevice 返回10003 / RemotePairing 1016“设备仍锁定、近期未解锁”，等待用户解锁后核验，未记为启动或自检通过。
- Android：同版 Debug 构建及临时现有 release 签名成功，`adb install --no-incremental -r` 返回 Success，待本步一次人工回归自检。
- 本步未运行模拟器，也未构建/运行 macOS、Windows、Linux；未安装任何模拟器运行时。实际解密播放不在本步范围。

第 3 步启动复核：用户反馈 iPhone 17 尚未打开应用，并要求重试；iPhone 11 Pro 按用户要求延期验收。本机确认此前 Flutter 两次启动最终均因找不到 VM Service 失败；iPhone 17 经 devicectl 直接启动后 PID 很快消失，因此先前应用日志不构成稳定启动证据。正在使用现有签名构建显式验证开关的 Profile 包（非 Release），避开 Debug 调试连接依赖，未更改业务代码或签名。

第 3 步启动重试与人工结果（2026-10-13）：

- `fvm flutter build ios --profile --dart-define=SHORTPLAY_VALIDATION=true` 成功；现有签名 `codesign --verify --deep --strict` 通过。Profile 属于已批准的非 Release 验证构建，不依赖 Debug JIT 调试连接；不将本次成功归因于已确证的单一 Debug 崩溃原因。
- `devicectl device install app` 覆盖安装成功，随后启动成功；10秒后同一 PID 仍存活。用户进一步明确反馈“已运行起来了，我点击检查原生库，所有都通过了”，确认 iPhone 17 页面和两库/签名自检通过。
- 未修改业务代码、Bundle ID、签名配置、最低版本或 Scheme；工程文件与本步开始快照一致，`git diff --check` 通过。
- 剩余人工项：iPhone 17 连续5次切换后再次自检；本步新版 Android 一次回归自检。iPhone 11 Pro 已按用户指示延期，不记为通过。尚未进入第4步。

## 第 4 步：真实目录、剧集与解析（2026-10-13）

- 用户明确确认 iPhone17 连续切换5次、再次自检通过，Android新版自检通过，并授权本步；iPhone11 Pro仍按用户安排延期，第5步尚未授权。
- 新增 `lib/app/data/shortplay/shortplay_models.dart` 与 `lib/app/services/shortplay/shortplay_api_client.dart`，独立于旧短剧模型/仓库。目录保留长字符串 ID，剧集采用零基索引；临时 source 无 JSON 序列化，字符串隐藏敏感字段。
- `Http.createSensitiveClient()` 复用宿主连接选项及现有全局网络环境，使用独立 adapter，不继承缓存/日志拦截器、Cookie、Authorization 或既有签名头。普通 HTTP 客户端行为不变，未改代理、TLS 或平台权限。
- 请求遵循固定上游 `/nove/home`、`/nove/directory`、`/algorithm/sign`、视频元数据、`/algorithm/spade` 链路；原生签名仅发往精确的 weeou 目标，外部视频请求不携带 X-Dusa；全部禁止自动重定向。响应、签名、地址和 key 不缓存、不记录、不写历史/云端。
- 兼容视频元数据的数组/对象、嵌套/平铺及 Base64 地址格式。仅选择已有支持的 H264/H265/ByteVC1 系列编码；全为不兼容编码时最多补一次旧参数，错误请求不自动循环，用户可重新解析本集。
- 验证页先做原生自检，再点击“加载真实目录”，选择短剧/剧集，显示解析状态、编码及耗时；不创建播放器。目录/剧集/解析各有 generation 和 CancelToken；切走取消且迟到结果不写入页面，重新进入可重试。
- 模型/接口/控制器/界面测试均观察 RED→GREEN；相关功能及 Root 回归47项通过，目标静态分析无诊断。
- 真实只读接口探针使用 PELM00原生签名库：目录6部，所选剧27集，视频元数据5档，ByteVC1候选及32位十六进制解密参数可用。只记录阶段/数量，所有真实签名、地址、spade及key仅存进程内；这不代替两端应用的人工解析验收。
- 待记录：Android Debug及iOS Profile构建/安装、全量检查；人工验收为两主设备各选2部剧、每部检查2集，断网失败/联网重试、加载中切走。iPhone11 Pro、16KB Android、桌面真实运行仍未覆盖，不补记为通过。

第 4 步最终自动检查与安装结果：

- 目标 `fvm dart analyze`：无诊断；`fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 顺序复核350条既有warning/info、0 ERROR，与第3步唯一诊断集合一致。并行构建期间首次分析重复报告347条，未新增诊断，重跑恢复正常数量。
- `fvm flutter test --no-pub --reporter compact`：653项通过、1项跳过。带 `SHORTPLAY_VALIDATION=true` 的相关模块/模型/接口/Root测试47项通过。
- `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true`、`fvm flutter build ios --profile --dart-define=SHORTPLAY_VALIDATION=true`：均成功。iOS使用现有开发签名，codesign校验通过。
- Android沿用此前授权临时现有release签名，`adb install --no-incremental -r`成功并启动；iPhone17通过devicectl覆盖安装并启动，随后核对同一PID仍存在。均保留应用数据，未改工程签名。
- 本步开始快照保护的首页、旧短剧、AppSession、Android工程、iOS工程/Scheme/Podfile.lock/pubspec.lock全部未变化；`git diff --check`与OpenSpec strict校验通过。
- 实现新增模型/API/3组测试文件，修改验证Controller/View及HTTP敏感客户端工厂；无业务历史、追剧、Supabase或播放器改动。当前“实现并安装”与“用户验收”分别记录。
- 未实测：iPhone11 Pro（用户延期）、16KB Android、macOS/Windows/Linux；桌面入口门禁由既有测试回归覆盖。实际解密播放留下一步，本步真实解析的两端应用验收仍待用户确认。

第 4 步人工脚本：

1. 两主设备打开新“短剧”，先点“检查原生库”，再点“加载真实目录”。
2. 各选2部剧，每部点2集；均应显示“解析成功”、编码和耗时，不展示播放地址或key。
3. 断网后重新解析应显示中文错误；恢复网络点击“重新解析本集”可再试。
4. 加载目录/剧集/解析中切到首页，再切回，旧请求不能更新已离开的页面；可重新加载和检查。
5. 记录失败设备、阶段和提示；本步验收通过并明确继续后才实施第5步播放。

第 4 步用户最终反馈：Android 与 iPhone17 均完成两部剧各两集解析，断网重试及加载中切换首页正常；用户明确确认通过并授权第5步。iPhone11 Pro仍延期。

## 第 5 步：Android 单集播放（2026-10-13）

- 状态：实现、自动检查、Android 构建及覆盖安装完成；完整人工验收待用户反馈，尚未进入第6步。
- Android 真实单集播放，复用媒体播放协调与常亮服务。可暂停/继续、拖拽、停止并释放；播放中禁用选集，停止后恢复。切到首页/我的等待释放，切回重新解析并创建同集会话，恢复内存中进度及暂停意图；退出应用不持久化新短剧进度。
- 先订阅原生事件并登记 requestId/generation；过期创建/事件不能复活已退出页面，首帧等待默认30秒。清理失败保留资源和停止入口，不能提前显示归零；初始化失败后的清理重试不再次对 closing session 调用 pause。
- 原生使用独立 Media3 session、SurfaceProducer、JNI 解密 DataSource 和 HttpURLConnection；读取/seek/close 同步，取消网络不跨线程释放 C 指针。实际资源计数在验证页可刷新。
- iOS 保留第4步目录/解析，不创建播放器；桌面入口门禁保持。没有接入预加载、自动切集、历史/收藏/云端，也未修改首页旧短剧或全局后端设置。

### 本步文件与验证证据

- 插件：`third_party/danbo_shortplay_native/lib/src/native_playback.dart`、Android `NativePlaybackSession.java/RequestLedger.java/CryptoDataSource.java`、`com/example/shortplay/CryptoNative.java/HttpBridge.java`、插件注册、Media3局部依赖和 consumer keep 规则；iOS原生文件未改。
- 宿主：新增 `shortplay_playback_controller.dart`、`shortplay_native_surface.dart`；修改验证Controller/View及Root销毁时的安全错误处理；新增播放生命周期/停止UI/返回目录失败测试。短检查发现接口title为整剧简介，补`ShortplayEpisode.displayTitle`按索引显示集数，保留原title与解析字段，避免27个长简介把播放入口挤出屏幕；编号回归先失败再通过。
- `fvm dart format --output=none --set-exit-if-changed <本步目标>`：13个文件无变化；目标 `fvm dart analyze` 无诊断。
- `fvm flutter test --no-pub --dart-define=SHORTPLAY_VALIDATION=true test/app/data/shortplay test/app/modules/shortplay test/app/modules/root/controllers/root_controller_test.dart test/app/services/shortplay`：最终56项通过。
- `fvm flutter test --no-pub --reporter compact`：最终宿主663项通过、1项原有跳过；插件完整10项通过。播放统计测试明确拒绝缺失字段伪造零值。
- `./gradlew :danbo_shortplay_native:testDebugUnitTest`：5项通过，0失败/错误；覆盖原生请求登记取消和资源清理失败。JNI/Media3渲染不能由这些纯逻辑测试代替。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：退出0、0 ERROR，350条既有warning/info，诊断集合与第4步完全相同。
- `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true`：成功。Media3前后均解析为1.9.2、OkHttp前后3.8.0，没有全局依赖降级。
- 使用此前用户授权的临时现有release签名，签名校验通过；`adb install --no-incremental -r`返回Success，保留数据并启动。测试包 `/tmp/danbo-step5-android-signed.apk`；未修改版本号、签名配置或包名。
- 首页、旧短剧、AppSession、普通影视播放器、Android签名工程、iOS工程/Scheme及pubspec共25个受保护文件SHA-256与本步开始一致。Root除已有前期导航变化外，本步仅补销毁错误处理。
- 独立审查的清理重试、停止UI恢复、返回目录异步失败三项已修复并有回归测试。Widget测试对StreamSubscription.cancel改为真实事件循环等待，不用固定延时修改产品逻辑。

### PELM00 人工验收清单（待用户确认）

1. 底栏新“短剧” → 检查原生库 → 加载真实目录 → 选择一部剧 → 点击一集解析 → “播放本集”。首帧前有加载遮罩，出画后能听到声音。
2. 两部剧各播放一集至少60秒；每集暂停/继续3次，拖拽到中间及近结尾，声画和进度正常。播放时仅一个播放器，想换集先点“停止播放并释放”。
3. 播放中切首页、切回短剧5次；再切我的、切回短剧5次。离开后无声音，回来能重新创建同集并恢复进度；手动暂停后切回仍暂停。
4. 解析或首次加载中切到首页至少3次，包含快速连续点击；不能出现迟到声音/画面，重新进入可播放。系统返回键从短剧Tab回首页。
5. 播放中后台/锁屏后无声音，回前台只恢复原先正在播放的会话。完整媒体抢占/压力验收留步骤8，不把此短检查替代长期验收。
6. 点击“停止播放并释放”，展开“原生资源统计”，点击刷新；`activePlayers/pendingCreates/openStreams/activeRequests/activeTextures`均为0。Debug日志含“短剧播放释放”安全摘要；如清理失败记录中文提示并重试，不忽略异常。
7. 再从首页原入口进入旧短剧并正常退出，普通影视播放一次，核对未受影响。记录冷启动首帧/正常退出耗时及失败阶段；Debug只输出毫秒和计数。

本步未重新构建/安装iOS或桌面端；共享Dart由全量回归覆盖，iOS播放仍待第6步。iPhone11 Pro按用户要求延期，16KB Android设备暂无兼容二进制且主动禁用。不把编译、Mock或短检查记为完整声画/释放人工通过；用户确认本步通过后才开始第6步。

第5步设备短检查说明：新Tab两库自检和真实目录/剧集加载可用；最终编号修正版重新签署、校验、覆盖安装及冷启动命令均成功。自动化播放检查中前台出现应用下载页面，已停止自动点击；未取得可靠首帧、声画、暂停拖拽或释放归零证据，均保留为用户人工待验收，不把安装成功记为真实播放通过。

另一个观测：在冷启动前的普通影视详情页返回时出现`PlayerController`未注册红屏，发生在新短剧播放器首次创建前。相关旧文件与本步快照一致，本步未扩大到旧播放器排查；因而普通影视真机回归仍须复测，不能标为通过。

## 第 6 步：iOS 单集播放（2026-10-14，待人工验收）

- 用户明确确认第5步通过：Android两部剧播放、暂停/拖拽正常，切Tab无残留声音，停止后统计归零。用户授权本步先测iPhone17，iPhone11 Pro继续延期；不实施步骤7。用户没有另外列举旧普通影视结果或每项循环次数，不补写这些细节。
- 实施选择：沿用现有本地插件的Objective-C++实现AVPlayer/ResourceLoader，复用C头文件与Flutter引擎；详细计划的Swift文件名是实现建议，本步行为协议不变。原生C核心没有interrupt入口，HTTP取消唤醒读取，C指针只由IO队列关闭。
- 保护快照：本步开始的首页/旧短剧、全局播放器/AppSession/Root、Android原生源文件、签名工程、pubspec与iOS配置均已保存哈希，iOS工程另有临时原内容备份。用户原有修改继续保留；没有创建新工作树，因为本变更前五步仍在当前工作区未提交。
- 原生测试先失败后实现：BytePipe取消/有界缓冲/EOF和迟到响应Gate；生产ResourceLoader使用真实URLSession对本地延迟HTTP fixture、替代C/AV加载请求对象验证取消唤醒、无迟到respond、IO线程关C及重复关闭；真实Foundation KVO/纹理lease验证对称和失败重试。Mac单测不是iOS播放证据。
- 共用Dart先复现iOS入口不可播放、扩展observer计数被丢弃以及未知时长seek变0，随后最小修改；保留Android原生实现和原媒体协调。
- 首次无签名Debug构建发现Pods只列旧自检源文件且SPEC仍无新系统framework，链接缺SPNativePlayback；执行pod install重新生成，不手改生成文件，不清理/升级依赖，随后构建成功。本步44个受保护文件中只有Podfile.lock的本地插件checksum变化，其他43个与本步开始一致。

### 实现与审查

- 新增 `SPNativePlayback`、`SPResourceLoader`、`SPHttpTransport`、`SPPlaybackResources`、`SPCancellation`及测试，修改现有iOS插件注册和podspec。保留同一FlutterEngine、既有媒体协调与全局播放器设置，不改算法二进制。
- 共用Controller/View开放iOS“播放本集”；未知时长时保留seek恢复位置，已知时长仍裁剪。统计映射保留iOS额外观察者和加载请求字段，缺少必需字段仍报错。
- 独立审查发现一项ResourceLoader正常完成/取消竞态：已改为在控制队列原子退役请求，C流由IO队列关闭。新增测试先失败后通过，并通过真实HTTP取消后继续加载回归。
- 完整原生AVPlayer会话的create/dispose/超时未直接用原生自动测试覆盖；Dart协议测试、原生KVO/纹理lease与ResourceLoader测试各自验证其范围。黑盒解密、首帧声画、系统后台和实际资源释放仍需设备确认；资源计数归零也不能替代后续长期内存压力验收。

### 自动验证与安装

- 本次7个Dart文件格式检查无变化；目标分析无问题。`fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`退出0、0 ERROR，350条既有warning/info，诊断集合与第5步相同。
- 宿主共用短剧测试54项通过；插件 `fvm flutter test --no-pub` 10项通过。全量 `fvm flutter test --no-pub --reporter compact` 最终665项通过、1项跳过、0失败。
- 首次全量测试与iOS构建并发时，旧多源测试“从搜索页进入详情后会追加后续完成的播放源”出现时间等待断言失败；该文件单独13项通过，构建结束后顺序全量665项通过。没有修改旧模块或其定时测试，不隐去这次初始失败。
- 下列三个原生回归命令最终均通过，产物仅在 `/tmp/`：

```sh
clang++ -std=c++17 -pthread third_party/danbo_shortplay_native/test/ios/cancellation_test.cpp -o /tmp/danbo-step6-cancellation-test && /tmp/danbo-step6-cancellation-test
clang++ -std=c++17 -fobjc-arc -fblocks -framework Foundation third_party/danbo_shortplay_native/ios/Classes/SPPlaybackResources.mm third_party/danbo_shortplay_native/test/ios/playback_resources_test.mm -o /tmp/danbo-step6-playback-resources-test && /tmp/danbo-step6-playback-resources-test
python3 third_party/danbo_shortplay_native/test/ios/run_resource_loader_test.py
```
- `fvm flutter build ios --debug --no-codesign --dart-define=SHORTPLAY_VALIDATION=true` 成功；`fvm flutter build ios --profile --dart-define=SHORTPLAY_VALIDATION=true` 使用已有开发签名成功，`codesign --verify --deep --strict`通过。Profile真机包覆盖安装成功。首次启动因设备锁定失败，用户解锁后重试成功，随后查询仍见PID3782；未自动点击手机播放，不能记为播放通过。
- `fvm flutter build apk --debug --dart-define=SHORTPLAY_VALIDATION=true`成功；按此前授权临时使用现有release签名且校验通过，`adb install --no-incremental -r /tmp/danbo-step6-android-signed.apk`返回Success，保留数据。未修改签名工程、版本或包名；Android本步播放回归待人工确认。
- 本步未构建桌面或模拟器；桌面不新增入口。iPhone11 Pro按用户要求延期；未将其记录为通过。

### iPhone17 人工验收（待反馈）

1. 新“短剧” → 检查原生库 → 加载真实目录 → 选剧/集 → 解析 → “播放本集”。两部剧各播一集至少60秒；记录首帧是否正常、声画/进度是否正常，分别暂停/继续3次，拖拽中间及近结尾。
2. 播放中切首页/我的再回来各5次，离开无声音，回来能重建并恢复位置；手动暂停后切回仍暂停。首次加载中切首页至少3次，包含快速连续点Tab；不能出现迟到声画，重新进入可播放。
3. 播放中后台/锁屏后无声音，回前台只恢复原先正在播放的会话。点“停止播放并释放”，刷新原生资源统计，`activePlayers/pendingCreates/openStreams/activeRequests/activeTextures/activeObservers/activeLoadRequests`均为0；如失败记录提示和发生阶段，再尝试释放。
4. 首页原短剧进入/返回与普通影视播放各回归一次，记录首帧/退出耗时。Android新包也播放、暂停、拖拽与切Tab退出回归一次，确认本次共用Dart改动未影响第5步结果。

用户确认本步通过前不进入步骤7；iPhone11 Pro保留延期验收项。

### 第6步人工反馈修正（2026-10-14）

用户首次反馈选择播放一直解析，切走再回来一直显示“正在切换页面”；重新启动后反馈播放已正常，未能稳定复现首次卡住。随后明确反馈“视频暂停→我的→短剧”出现“原生播放器加载失败，请重试”。这个文案来自AVPlayerItem失败事件，不能直接认定为首帧等待超时。

本次修改保持首页旧短剧、原生算法库与全局媒体协调不变：

- 解析取消与解析Future竞争，切走后无需等待不响应CancelToken的前置签名/解析任务结束；迟到成功/错误仍被接收，但generation/token检查禁止创建播放器。
- 把恢复位置传入start，在创建后、等待首帧前seek，保持暂停意图。原先start完成后才seek，暂停下需定位才能出帧时会形成顺序等待。
- 恢复seek与独立初始化中止信号竞争；停止、原生错误或首帧超时能结束等待，随后由dispose收尾。迟到seek不会重新播放或回写状态。独立审查发现此等待缺口后补失败测试，再修正。
- iOS自定义ResourceLoader按本机Apple SDK要求关闭 `automaticallyWaitsToMinimizeStalling`，与固定上游一致。错误事件只返回NSError数值code/底层code，界面只显示数值，过滤原始参数，不输出URL、key或userInfo。

五个新增Dart回归先失败再修正：解析响应未到时退出；暂停重建恢复42秒且不自动播放；数值错误码不泄露原始参数；seek未确认时退出；seek等待中加载失败立即清理并接收迟到错误。

新增 `test/ios/run_paused_session_test.py`：运行生产SPNativePlayback/ResourceLoader/HTTP类，使用AVAssetWriter生成本地H264视频、真实AVPlayer解码和像素输出；测试替代Flutter边界、Mac不可创建的iOS刷新时钟及黑盒C流，验证暂停首帧、rate保持0和释放计数。旧生产实现也能通过这个清晰视频基线，因此它不证明已复现本次加密流的真机失败。独立普通AVPlayer实验显示preroll能在rate0输出像素，但本次没有据此新增preroll、自动播放或伪造首帧。

原生取消后收尾超时可能保留已取消HTTP owner的条件性风险已记录；没有本次真机进入该分支的证据。现有HTTP取消回归通过，但替代C函数不证明黑盒后台producer收尾。首次失败的底层NSError代码未取得，修正版必须复测实际加密流，不将通用等待修正记为真机播放通过。

复测优先：同一集播到约40秒→暂停→我的→短剧，确认回到原位置且仍暂停，点继续可播；重复5次。另测解析/恢复定位中切首页再返回，停止后7项统计均归零。若仍失败，记录界面“错误代码/底层代码”，按新日志定位；Android共用代码也需回归一次。

#### 清理超时报错复查（2026-10-14）

用户反馈播放中切Tab再回来会卡在解析/建播放器，随后出现“播放失败且清理未完成”，停止等操作也无响应。排查发现 iOS 原生 dispose 截止为30秒，而资源关闭路径可能先等待解密读取最多30秒，再等待HTTP任务关闭最多30秒；外层计时器会在真实清理仍进行时提前失败。已把 dispose 截止调整到75秒，并新增 `test/ios/cleanup_timeout_policy_test.py` 检查外层时限大于两段底层有界等待。测试先按30秒配置失败（30不大于60），调整后通过。

修正版 `fvm flutter build ios --profile --dart-define=SHORTPLAY_VALIDATION=true` 构建成功，签名校验通过。首次用 `devicectl` 覆盖安装两次均被 CoreDeviceService 初始化超时阻止；随后通过 Flutter 识别到已连接的 iPhone17，使用 `fvm flutter run --device-id 00008150-000C1CD00246401C --dart-define=SHORTPLAY_VALIDATION=true` 成功构建、安装并启动 Debug 版，应用控制台已输出初始化完成信息，现待用户现场复测。Mac原生 AVPlayer 和 ResourceLoader 回归在生成本地 MP4 时均因 `AVAssetWriter startWriting` 中止，尚未覆盖播放器清理路径；不记为通过。

用户随后确认本次 iPhone17 修正版测试通过，并明确允许进入步骤7。该反馈仅记为本次“播放中切换Tab后返回”的修正路径通过；iPhone11 Pro仍延期，Android共用代码回归及首页旧短剧返回未在本条反馈中单独确认，继续保留待验收。

本轮最终验证/交付：

- `fvm dart format --output=none --set-exit-if-changed`检查本次4个Dart文件：0变化；`fvm dart analyze`目标Controller/短剧测试：无问题。
- `fvm flutter test --no-pub test/app/modules/shortplay test/app/services/shortplay test/app/modules/root/controllers/root_controller_test.dart`：59项通过；插件 `fvm flutter test --no-pub --reporter compact`：10项通过；宿主全量同命令：670项通过、1项跳过、0失败。最终全量在两端构建结束后执行。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`退出0、0 ERROR、350条既有warning/info；与此前诊断集合相同。
- HTTP取消程序及生产暂停会话程序均通过；后者仍仅为Mac+替代C/Flutter/刷新时钟边界。没有新造首帧事件或自动恢复播放。
- iOS无签名Debug构建验证原生调整成功；最终Dart版本的现有开发签名Profile构建成功，签名校验通过，iPhone17覆盖安装成功。首次启动返回CoreDevice10002，系统明确提示设备锁定；用户解锁后重试成功，随后进程检查确认PID4053仍在运行。实际播放与暂停返回仍待人工复测，没有把安装/启动记为播放通过。
- Android Debug构建成功，使用已授权的临时现有release签名并验证，`adb install --no-incremental -r`返回Success，保留数据；本轮人工回归待用户确认。
- `git diff --check`无问题，OpenSpec严格校验通过。首页旧短剧/全局播放器/AppSession/Root/Android原生源与签名配置等43个受保护文件与第6步开始一致；Podfile.lock仅之前插件checksum变化，本次未另改它。桌面、模拟器及延期11 Pro未重新验证。

## 第 7 步：切集一致性与失败重试（2026-10-14，人工通过）

- Controller 新增串行 `selectEpisode(int index)`、上一集、下一集和同集重试。新目标会立即取消正在解析/创建的旧会话，排队任务执行前再次核对 generation；旧播放器释放完成后才创建最新目标，完成事件不会自动连播。
- 选集面板使用 Danbo 的 `AppColors`，播放期间仍可点剧集；首末集按钮有明确禁用态，切集中显示当前目标。播放失败保留当前集并提供“重试播放本集”。本步未加入竖滑、自动连播或任何预加载。
- 新增6项切集测试，先确认缺少接口时失败，再覆盖：1→2→3解析逆序迟到只create第3集、旧进度/完成事件隔离、首末越界、同集只重试一次、切集中close取消全部、播放中选集面板可操作。模拟原生会话的 `maxActivePlayers` 为1。
- 目标格式检查无变化，目标 `fvm dart analyze` 为0诊断。短剧、Root、媒体协调、常亮及首页旧短剧退出相关回归共80项通过；插件Channel测试10项通过；Android `:danbo_shortplay_native:testDebugUnitTest`成功。
- 最终全仓 `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` 退出0，350条既有warning/info、0 ERROR；全量 `fvm flutter test --no-pub --reporter compact` 为676项通过、1项原有手动网络测试跳过、0失败。
- iOS清理超时策略和阻塞取消测试通过。Mac ResourceLoader集成脚本仍在生成本地MP4 fixture时因 `AVAssetWriter startWriting` 中止，失败发生在测试素材生成、尚未进入生产ResourceLoader；与第6步已记录的当前Mac环境限制一致，不能替代iPhone真机切集验收。
- `fvm flutter build apk --debug --no-pub --dart-define=SHORTPLAY_VALIDATION=true` 与 `fvm flutter build ios --debug --no-codesign --no-pub --dart-define=SHORTPLAY_VALIDATION=true` 均成功。iPhone17随后使用现有开发签名Debug构建安装、启动成功，Flutter控制台保持连接。
- Android APK使用此前授权的现有release签名并校验通过。首次误用 `flutter install`，工具先卸载旧包后等待系统安全扫描，导致PELM00本地应用数据被清除；随后使用ADB安装成功并确认 `MainActivity` 在前台。工程签名配置未修改。后续覆盖安装仅使用 `adb install -r`，不能把本次记录为“保留数据”。
- PELM00与iPhone17测试版均已启动。iPhone11 Pro继续按用户要求延期；Windows、Linux、macOS没有新短剧入口，本步未构建或运行这些平台。

### 两主设备人工验收（待用户反馈）

1. 新“短剧”完成自检、加载目录并播放第1集；依次点第2集、第3集，确认标题、画面、声音和选中集一致。
2. 快速点击第1→2→3集，重复10轮；每轮最终只播放第3集，无上一集声音、画面或进度跳回来。展开资源统计时，任意时刻 `activePlayers` 不大于1。
3. 点“上一集”回到第2集；再选首集和末集，确认首集“上一集”、末集“下一集”禁用且无越界报错。
4. 切集解析时断网，确认显示中文失败；恢复网络后点“重试播放本集”，只重试当前选中的一集并正常播放。
5. 切集加载中立即切首页或我的，再回短剧；不能有残留声音或迟到旧画面，页面可继续播放。停止后刷新原生统计，Android五项、iOS七项资源计数均为0。
6. 两台设备均完成后反馈具体失败步骤或“第7步通过”；收到明确通过前，OpenSpec 7.3和计划7.4/7.5保持未完成，不进入步骤8。

### 第7步人工验收结果（2026-10-14）

- 用户按上述两主设备脚本测试后明确反馈“测试通过”。据此关闭第7步人工门禁；用户没有逐项复述各轮细节，本记录不额外补写未反馈的操作结果。
- iPhone17连接控制台期间观测到多次首帧耗时为2419、3406、1222、2013、1039、876毫秒；对应释放后七项iOS原生资源计数均归零，退出清理耗时为651、635、73、74、78、390毫秒，未超过本阶段2秒目标。
- Flutter调试会话已正常detach，测试包保留在设备上。步骤8尚未实施；预加载、自动连播与竖滑交互继续保持关闭。
