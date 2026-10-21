# 第 8 步：完整缓存管理

本步补齐多集/整剧、并发为 1 的下载队列、分组批量管理和真实容量检查。首页旧短剧保持独立；未进入第 9 步预热。

## 使用方式

播放页右上角播放设置 → 离线缓存 → 选择集数。保留正在播放的视频表面并等比例缩小；面板默认选中当前集，可切换真实清晰度、按每 30 集分组选择、多选或选整剧。相同清晰度的已完成/已排队任务不会重复加入；损坏任务需在缓存页确认重新缓存。面板持有打开时的目录/档位元数据，自动下一集不改变当前选择，也不额外保存临时播放地址或密钥。

短剧首页顶部缓存入口进入管理页：

- 按剧分组，显示集数、清晰度、真实字节进度、已用空间和设备可用空间。
- 全部、进行中、已完成、已暂停、异常筛选；管理模式支持选中当前筛选可见项，再批量暂停、继续/重试或删除。
- 每剧菜单支持暂停、继续/重试、删除整剧；删除确认覆盖该剧的全部清晰度。全局提供暂停全部、继续全部。
- 下载失败不会阻塞后续集；空间不足或空间查询失败暂停队列并保留现有进度。清理失败保留原生流所有权，重试关闭成功后才能开启下一任务。
- 仅 App 前台下载；切后台暂停，回前台继续，用户手动暂停优先。重启后恢复任务记录为暂停，点击继续全部恢复。
- 播放器加载/缓冲时优先当前播放，安全暂停下载；恢复稳定后继续队列。退出播放页不取消前台下载。
- 已完成文件通过校验才可离线播放。文件缺失、源变化或部分文件损坏时提示需重新缓存；修复需明确确认，不静默丢弃旧字节。删除前先停止对应本地播放器；停止失败则保留文件并显示错误。

## 持久化与原生改动

原目录 `shortplay_cache_v1` 和文件身份不变。清单升级到 v2，同剧目录共享一份；同一部剧目录变化时合并真实集 ID，保留既有缓存的可达性。迁移 v1 前保留 `manifest.v1.bak`，不删除原文件。字节校验、断点续传和完成原子提交延续第 7 步，记录不含临时 URL/密钥。

iOS 使用应用所在文件系统的可用空间，Android 使用应用目录对应的 `StatFs.getAvailableBytes()`；读取失败不伪造容量。预留 16 MiB，打开流获取真实文件大小后再检查剩余需求，写入时定期复核。这里只检查当前集，后续集到执行时再检查空间。

插件增加磁盘访问用途说明 `ios/Resources/PrivacyInfo.xcprivacy` 并由 podspec resource bundle 打包；未增加运行时权限或修改签名。`pod install` 只更新本地插件 checksum 及生成的 Copy Pods Resources 阶段，依赖版本保持不变。

参考：[Apple 文件系统空间](https://developer.apple.com/documentation/foundation/fileattributekey/systemfreesize)、[Android StatFs](https://developer.android.com/reference/android/os/StatFs)、[Apple API 用途说明](https://developer.apple.com/documentation/technotes/tn3183-adding-required-reason-api-entries-to-your-privacy-manifest)。

## 修改文件

- `lib/app/services/shortplay/shortplay_cache_service.dart`：队列、恢复、批量接口、清单兼容、容量、播放优先和损坏修复。
- `lib/app/modules/shortplay/controllers/shortplay_cache_controller.dart`、`views/shortplay_cache_view.dart`：筛选、分组、批量及整剧管理。
- `views/shortplay_download_panel.dart`、`shortplay_player_view.dart`、`shortplay_settings_panel.dart`：缓存选择面板及入口；`controllers/shortplay_player_route_controller.dart`：播放优先协调。
- 原生插件 `lib/src/native_download.dart`、iOS `SPNativeDownload.mm`、Android `NativeDownload.java`：空间查询通道；podspec、隐私说明及生成工程资源阶段。
- 新增队列、缓存管理、下载面板、面板内嵌和空间通道测试，增强已有缓存损坏/删除测试。

## 自动检查

已通过：全仓测试 **815 项、1 项原有跳过**；原生 Dart 通道 **13 项**；目标源码和新增测试 analyze 无诊断；全仓 analyze **0 ERROR**、保留原有 350 项 info/warning；14 个目标 Dart 文件格式检查无变化；OpenSpec strict、`git diff --check`、原生隐私说明 plist 校验通过。

```text
fvm dart format --output=none --set-exit-if-changed <14个目标Dart文件>
fvm dart analyze lib/app/modules/shortplay lib/app/services/shortplay lib/app/data/shortplay third_party/danbo_shortplay_native/lib <本步测试>
fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings
fvm flutter test --no-pub --reporter compact
fvm flutter test --no-pub third_party/danbo_shortplay_native/test
/usr/bin/python3 third_party/danbo_shortplay_native/test/ios/run_download_stream_test.py
openspec validate complete-mobile-shortplay-module --strict
fvm flutter build ios --profile --no-pub
fvm flutter build apk --debug --no-pub
```

iOS Profile 构建通过（Xcode 65.1 秒），使用原有签名和 Bundle ID；AOT 数据/指令、深度签名、短剧空间用途说明资源已核对。Android 构建和真机安装结果在下方记录。一次独立审查的两项 Important 均以失败测试复现后修复：同剧不同目录导致 v2 重启不可读，以及管理操作阻塞时丢失后台自动恢复目标。Critical/Minor 无；不以自动检查替代真机验收。

原始 C 解密流的本机范围服务测试通过：真实读取、定位恢复，同地址的播放与下载取消隔离。未更改仓库二进制，不宣称桌面产品兼容。

## iPhone 17 人工测试清单

1. 播放一部剧，设置 → 选择集数，选择至少三集加入。确认视频等比缩小且不中断；当前集默认选中，多选、分组、整剧和清晰度切换正确。重复选择同清晰度不会重复入队。
2. 回缓存页，确认每次只有一集在缓存，完成后自动下一集；离开播放页队列仍运行。再给另一部剧加入少量集，检查分组与状态筛选。
3. 单集暂停/继续、暂停全部/继续全部；再用管理模式选中部分集批量暂停或删除。确认未选中的其他任务不受影响。整剧删除只影响目标剧，且有确认。
4. 缓存中断网，恢复网络后对失败项重试；确认已完成集保留，后续集可正常处理，不会重复创建任务。
5. 缓存中切后台再返回，当前集继续；手动暂停后切前后台，仍保持暂停。暂停并关闭 App 后从图标重开，任务与已有字节保留，点击继续全部后完成。
6. 至少缓存两集后开启飞行模式，从缓存页播放、暂停、拖拽、切换已缓存集并退出，核对声画、记录续播和无残留声音。未缓存集应明确提示。
7. 删除已完成缓存后大小更新，条目消失，不能再离线播放。测试删除其他排队项时当前缓存不被取消；已有损坏/文件丢失任务应提供确认重新缓存。
8. 明暗模式、右上角图标、面板底部安全区域与横屏布局保持正常。

空间不足、任意文件损坏、后台管理操作竞态及停止失败保留文件有确定性自动测试；不要求用户通过填满手机或改动沙盒来造故障。当前库没有安全中断正在执行的 C read，弱网下暂停需等待该次读取结束，页面返回仍可用。

Android 本步提供构建及共用逻辑回归，真机仍按整体计划收尾；iPhone 11 Pro 未测；桌面不增加入口。第 8.2 项待用户反馈通过后再进入第 9 步。


## 本次交付结果（2026-10-15）

Android Debug 构建通过（Gradle 35.6 秒）；APK kernel 内核对本次 7 个业务 Dart 文件与最终源码一致。iPhone 17 Profile 包覆盖安装成功、启动成功，PID 16028 在进程清单中持续存在，安装包身份和执行路径核对通过。签名、Bundle ID 和原始原生二进制未修改。

受保护的原有工作区文件仅两处预期变化：`ios/Podfile.lock` 的本地短剧插件校验和，以及 `ios/Runner.xcodeproj/project.pbxproj` 自动生成的资源复制阶段。去除这两项新增差异后，哈希与本步开始一致；其他受保护文件不变。

第 8.1 项完成，第 8.2 项待用户人工验收；第 7 步未逐项反馈的离线/后台人工项目合并到本次清单，没有补记为通过。Android 真机、iPhone 11 Pro 和低空间真机故障未验证，低空间由自动测试覆盖。

## 缓存界面修正（2026-10-15）

缓存页的五个筛选标签，以及播放页缓存选集面板的清晰度标签，补齐主题文字色和中性未选中底色，不再继承不适合白天的 Chip 文字/背景。选中态保留主题主色，无边框。未修改缓存服务和持久化。

全局「全部暂停／继续全部」合并为一个按钮：队列运行时显示全部暂停，暂停后显示继续全部；调用原有服务方法，操作处理中禁用按钮，防止重复提交。批量管理模式的选中项操作保持独立。

新增 `test/app/modules/shortplay/shortplay_cache_ui_theme_test.dart`，先复现三项失败后修复，覆盖八套主题×明暗模式的筛选与档位配色，以及真实缓存服务的暂停/继续切换和处理中禁用。目标 format 与 analyze 无诊断，三项新增回归通过；全仓 818 项通过、1 项原有跳过。iPhone 构建安装结果见后续记录。

本轮 iOS Profile 构建通过（Xcode 74.0 秒），签名检查通过。已覆盖安装并启动 iPhone 17，PID 16146 持续存在且执行路径属于本次安装。Android 本轮为共用 UI 小修，未额外构建或真机复测；两处主题配色及单按钮实际体验仍待用户复测。

## 普通播放优先本地缓存修正（2026-10-15）

原先只有缓存页的 `offlineOnly` 路由读取文件，普通目录和切集直接解析网络。现将普通进入、选集/滑动/自动下一集及清晰度切换统一为本地优先：

- 默认优先已完成且校验有效的 720p 缓存，其他有效已缓存档位也可直接使用；指定清晰度只匹配该档位，没有对应缓存再走真实网络解析。
- 文件丢失/损坏标记「需重新缓存」。默认档位损坏时先找其他有效缓存；没有有效缓存时普通入口转网络。缓存专用入口继续保持严格离线。
- 普通打开已缓存目标时使用已保存的真实目录，不等待目录请求或诊断自检，不把自检结果伪标通过。未缓存集仍由实际接口及原生桥加载检查。
- 显式/续播目标不在旧目录，或当前实际集数已增长时，先更新目录，避免误播首集或重播旧末集。更新失败时，只对能确定的未完成/显式缓存目标使用旧目录；已完成旧末集不假装应重播。
- 本地起播不查询网络档位。仅用户打开设置时按需获取真实可用档位，更新本地来源的选项，保持原播放器和文件；失败不影响本地播放。该请求在切集、换档、后台和退出时取消，迟到结果不能改写新集，不持久化临时地址和密钥。
- 普通页面的本地源也绑定删除前停止；删除进行中的任务不再被新播放选择。质量切换失败恢复本地档位时重新验证并重建绑定，取消后的校验不能创建旧播放器。

修改 `shortplay_player_route_controller.dart`、`shortplay_validation_controller.dart`、`shortplay_cache_service.dart`、`shortplay_player_view.dart`；新增 `controllers/shortplay_cache_first_test.dart`。未改持久化格式、原生接口、签名、依赖或首页旧短剧。

17 项新回归与旧缓存/队列/离线路由共 38 项通过。一次独立只读审查发现目录增长续播问题，4 种组合先失败后修复，未遗留 Critical/Important/Minor。原生声画和性能仍需设备确认。

首次默认并发全仓测试有一条原有 `multi_source_controller_test.dart` 的「从搜索页进入详情后会追加后续完成的播放源」未在固定 30ms 内完成，单独 13 项复测通过；没有修改该无关测试。最终降低并发重跑，结果及本轮安装记录在后续追加。

复测建议：先缓存同剧两集，回普通列表/播放记录进入已缓存集，断网核验仍可播放；滑动到已缓存集继续本地播放、未缓存集联网后解析；打开设置核对网络和本地档位切换及暂停/位置保持；正常播放和暂停时退出/返回均无残音。缓存入口仍可严格离线播放。

最终低并发全仓回归 **835项通过、1项原有跳过**（`fvm flutter test --no-pub --reporter compact --concurrency=2`），最终17项缓存优先回归另跑通过，38相关组合通过；目标analyze无诊断，5个目标Dart文件格式检查无变化，`git diff --check`通过。默认并发中上述时序测试的一次失败按实记录，未修改无关代码或测试。

本轮 iOS Profile 构建通过（Xcode 56.0 秒）、Android Debug 构建通过（Gradle 23.7 秒），签名校验通过，APK核对最终4个业务Dart源码一致。全仓analyze 0ERROR、保留350项原有诊断。iPhone17覆盖安装启动成功，PID 16381 持续存在且属于本次安装，保留缓存和记录。Android真机本轮未测，iPhone实际本地/网络切换仍待人工验收；第9步未开始。
