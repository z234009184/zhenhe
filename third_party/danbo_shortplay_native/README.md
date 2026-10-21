# Danbo 独立短剧原生桥

第 2 步接入 Android `probe()` / `sign(String payload)`，第 3 步补 iOS 自检，第 5 步增加 Android 单集播放，第 6 步接入 iOS 单集播放；下面各阶段记录保留当时范围。

> **2026-10-20 更新**：短剧数据源已改为红果直连，中转签名不再使用。`libweeou_sign.so`、`WeeouSign.xcframework`、原生 `sign` 方法与 `signAvailable` 能力字段已全部删除；`probe()` 只检查解密库。本文中涉及签名库的历史记录仅作回溯，不代表当前包内容。短剧入口也不再依赖 `SHORTPLAY_VALIDATION`。

## 原文件与限制

来源：<https://github.com/z234009184/shortplay/tree/f2c242e2ef9f2663c0a3d6ed0ad498ef7c867de1>，原路径 `android/app/src/main/jniLibs/arm64-v8a/`。未修改两份二进制。

| 文件 | SHA-256 | ELF LOAD 对齐 |
| --- | --- | --- |
| libshortplay_crypto.so | `47528db2bb24d3de7f85530a89750949c082767a9887958d2692f585a34694c4` | `0x1000`（4 KB） |

仅有 ARM64 文件。插件不更改宿主 ABI 过滤；非 ARM64/32 位进程返回不可用。现阶段主动阻止非 4 KB 页设备加载该解密库，不能声称其支持 16 KB。PELM00 实测 `arm64-v8a`、4096 字节页面。

核心源码不在上游仓库。上游 `ios/Frameworks/ShortplayCrypto.podspec` 的许可声明为 `s.license = { :type => 'Proprietary' }`。仓库说明不能代替核心库授权；本阶段是用户设备开发验证，不代表可对外分发。

## ABI 与资源

中转签名已移除：不再链接 `libweeou_sign.so` / `WeeouSign.xcframework`，也不再暴露 `sign` 方法或 `signAvailable` 字段。

`probe()` 验证解密库加载及以下 JNI 导出存在：

- `Java_com_example_shortplay_CryptoNative_nativeInit`
- `Java_com_example_shortplay_CryptoNative_nativePlayerStreamOpen`
- `Java_com_example_shortplay_CryptoNative_nativePlayerStreamRead`
- `Java_com_example_shortplay_CryptoNative_nativePlayerStreamSeek`
- `Java_com_example_shortplay_CryptoNative_nativePlayerStreamSize`
- `Java_com_example_shortplay_CryptoNative_nativePlayerStreamClose`

JNI 兼容包名来源已确认；本步不调用这些解密方法，也不创建占位 HttpBridge。第 5 步实际实现流时须保留 `com.example.shortplay.CryptoNative` / `HttpBridge` 兼容名称、方法签名及 keep 规则。本步自有 JNI 类 `com.danbo.shortplay.NativeBridge` 已有 consumer keep 规则。

库句柄按进程持有，不因切 Tab 卸载；这避免悬空函数指针，不等同于播放器或解密流泄漏。当前没有播放器、纹理、网络请求、解密流。自检切走会使结果失效并等待当前原生调用完成，重复检查串行。此步未引入 OkHttp/Media3，不更改全局播放器后端、代理或 TLS 策略。

## 验证

在插件目录执行 `fvm flutter test`；宿主执行 `fvm flutter test test/app/modules/shortplay/shortplay_validation_tab_test.dart`。真实库调用需 Android 真机验证；Channel 模拟测试不证明二进制可加载或解密可用。

Android 打包会正常剥离解密库非运行必需符号，APK 内该库 SHA-256 为 `b87ed8e50c36edef9913a90bb36c4a25104afe6abae658a8ea1365aa384dd82e`；已验证对原文件执行 NDK `llvm-strip --strip-unneeded` 得到完全相同的结果，LOAD 对齐仍为 4 KB。仓库原文件未变化。

## 第 3 步 iOS

通过插件 CocoaPods 回退引用原始 `ShortplayCrypto.xcframework`，宿主保留 SPM。正常注册仅建立后台串行 MethodChannel，不调用解密、HTTP 初始化或创建播放器。静态库代码随应用链接，不能把“未调用初始化”描述为 Android 式的运行时不加载文件。

`probe` 使用强引用加 `dladdr` 检查七个流接口的地址，不调用解密函数。精确符号引用自动保留所需对象；不添加全局 `-all_load`、`-force_load` 或关闭 stripping。

单一 XCFramework 含 ARM64 真机/模拟器，未提供 x86_64。真机解密库 minOS=13.0；模拟器 14.0。当前宿主实际 iOS 最低版本为15.0，未调整。iOS 的16 KB页面不套用 Android ELF 对齐限制。

原始二进制与固定上游 commit 完全一致：

| 文件 | SHA-256 |
| --- | --- |
| `ShortplayCrypto.xcframework/ios-arm64/libshortplay_crypto.a` | `020485c2327392841f3968dceff1c1e639c12d817344e08cbb63d61cced94666` |
| `ShortplayCrypto.xcframework/ios-arm64-simulator/libshortplay_crypto.a` | `98a19e5037ba820dde93eea672135a495c4f3e8ec4e700838a4360c6ee2c3773` |

## 第 5 步 Android 单集播放

独立 `danbo/shortplay_playback` MethodChannel 与 events EventChannel，提供 `create/cancelCreate/play/pause/seek/dispose/debugResourceStats`。先登记 requestId/generation，再异步创建；事件均带会话标识，首帧可先于 create Future 返回。返回值必须有有效 playerId/textureId，不把受保护 CDN 地址作为 Media3 的可打印 MediaItem URI。

使用宿主当前实际解析的 Media3 `1.9.2`，没有降级其他播放器；没有引入 OkHttp，宿主仍解析为 `3.8.0`。Media3 和 Flutter SurfaceProducer 在 Android 主线程管理，JNI 解密 read/seek/close 在 DataSource 锁内串行。保留上游 `com.example.shortplay.CryptoNative/HttpBridge` 名称、JNI 静态回调签名和 consumer keep 规则，算法二进制未修改。

HttpURLConnection 仅处理当前会话的精确地址；15 秒连接/读取超时，禁止重定向，要求正确起点的 206 Range 响应，不修改系统代理或 TLS。取消先标记会话并断开网络；C 流由读取线程关闭，不能由 UI/取消线程直接释放正在使用的 C 指针。正常 seek 关闭单个 DataSource 不取消整个会话。

释放顺序为暂停、移除 listener、清除 surface、释放 Media3、后台等待网络/C 流关闭、释放 Texture。清理失败保留会话和纹理计数并允许重试；多个 dispose 合并等待，完成后重复 dispose 幂等。Dart 收到释放成功后才移除 Texture。资源计数取自真实 player/texture/HTTP/C 流对象，不把缺失统计响应当作零。

Android 测试：宿主 android 目录执行 `./gradlew :danbo_shortplay_native:testDebugUnitTest`，插件目录执行 `fvm flutter test --no-pub`。原生测试覆盖请求登记、取消、单所有者、清理失败和重试；Dart 测试覆盖抢先事件、暂停确认、迟到创建释放、首帧超时、后台播放意图与停止后的 UI 恢复。Media3 真正渲染、音频、拖拽和释放仍须在 PELM00 按验收记录人工测试。

此步 iOS 不提供播放 Channel，继续目录/解析验证；不增加桌面入口，不接入预加载、自动连播、历史或收藏。Debug 只输出首帧/退出耗时及资源计数，不输出解密参数或播放地址。

## 第 6 步 iOS 单集播放

`SPNativePlayback` 在现有引擎注册与 Android 相同的播放协议，使用 AVPlayer、AVAssetResourceLoader、AVPlayerItemVideoOutput 和 Flutter Texture。首帧由实际像素缓冲到达确认；所有事件附会话标识，暂停/拖拽等待原生确认。宿主继续负责媒体协调和常亮，插件不抢设全局 AVAudioSession。

`SPResourceLoader` 的控制队列处理请求状态，IO串行队列独占 C 流 open/read/seek/close。`SPHttpTransport` 使用 NSURLSession 和有界缓冲，仅接受当前会话精确地址及正确起点的 206 Range 响应，拒绝重定向，沿用系统代理/TLS。AVAsset只接收不含原始地址的会话URI。取消先使请求失效并唤醒HTTP读取，等待IO退出后关闭C流；正常finish先退役请求，避免迟到的取消破坏继续加载。

释放顺序为暂停、移除KVO/周期进度/通知/displayLink及视频输出、取消Asset加载、关闭HTTP和C流、注销纹理与释放像素缓冲，最后移除会话。重复关闭合并等待；30秒清理超时保留未完成资源及计数，允许重试。五个共用统计字段之外，iOS还返回真实 `activeObservers`、`activeLoadRequests`；全部来自资源所有者，停止后需要人工核对均为0。

原生测试位于 `test/ios/`：`cancellation_test.cpp` 验证阻塞取消/请求退役竞态；`playback_resources_test.mm` 使用真实Foundation KVO及纹理lease；`python3 test/ios/run_resource_loader_test.py` 编译生产HTTP/ResourceLoader，与本地延迟HTTP服务及替代C/AV请求对象验证取消、迟到响应、继续加载和同线程关闭。这些Mac测试不证明黑盒解密或iOS声画正常，也未直接覆盖完整原生AVPlayer会话的创建/清理超时。真机验收步骤见宿主 `docs/testing/shortplay_mobile_validation.md`，iPhone11 Pro暂缓，资源长期稳定性留后续压力测试。

第6步暂停返回修正：恢复位置在创建后、等待首帧前seek，停止/加载失败可中止定位等待；解析取消不等待迟到响应。AVPlayer使用自定义ResourceLoader时关闭自动等待卡顿策略。原生错误只向Dart传递数值错误代码，不传NSError.userInfo。`python3 test/ios/run_paused_session_test.py` 使用生产会话、真实AVPlayer/本地H264视频补暂停画面和正常dispose回归；Flutter、iOS刷新时钟及黑盒C边界由测试适配，因此不代表真实加密流或清理超时验证。此次人工反馈的原生加载失败仍以修正版真机复测为准。
