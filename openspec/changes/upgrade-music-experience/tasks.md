## 1. 状态与基础组件

- [x] 1.1 新增类型化的音乐目的地和集合来源，拆分浏览与播放状态并接入 Binding
- [x] 1.2 为搜索 generation、取消自动播放、榜单重试和控制器资源释放补充单元测试
- [x] 1.3 建立音乐主题令牌、氛围背景、响应式断点和统一歌曲操作组件

## 2. 音乐壳层与内容页面

- [x] 2.1 重构音乐壳层，实现手机双入口导航、宽屏侧边导航、常驻迷你播放器和状态保持
- [x] 2.2 重做发现页的当前/最近播放区域、四类榜单及加载、空白、错误和重试状态
- [x] 2.3 重做资料库及收藏、历史、自建歌单、下载入口和歌单管理交互
- [x] 2.4 重做搜索页的历史、音源筛选、结果状态及统一歌曲操作，确保用户点击后才播放

## 3. 播放与下载界面

- [x] 3.1 重做迷你播放器，补齐手机手势、宽屏操作、队列入口、焦点和语义
- [x] 3.2 重做全屏播放器，实现专辑氛围、手机封面/歌词切换、宽屏双栏和响应式队列
- [x] 3.3 将下载管理统一到新版视觉，回归移动端导出与桌面目录操作
- [x] 3.4 补齐搜索歌曲级加载/播放反馈、移动播放器横向分页切换和歌词实时自动跟随
- [x] 3.5 同步 musicsquare 当前音源解析，并修复 Android 重复完成回调、并发切歌、音频格式选择及下载扩展名兼容风险

## 4. 验证

- [x] 4.1 补充窄屏、宽屏、主题、文字缩放、减少动态效果、资料库和播放界面 Widget 测试
- [x] 4.2 运行定向格式、静态分析、音乐相关测试和 `git diff --check`，确保 0 ERROR 且不新增诊断
- [x] 4.3 完成 Android Debug、iOS 无签名 Debug 和 macOS Debug 构建，并记录 Windows/Linux CI 验证边界
- [ ] 4.4 在真实模拟器或桌面运行页面完成手机与宽屏视觉和交互验收
- [x] 4.5 为歌曲加载反馈、左右滑动和歌词自动定位补充 Widget 回归测试
- [x] 4.6 补充下载完成后重启恢复、iOS 容器路径变化时的文件重定位及孤立 MP3 恢复测试
- [x] 4.7 补充网易云、QQ、JOOX 解析、旧 QQ 记录兼容和播放器并发/完成事件回归测试

## 5. 沉浸式播放器增量（2026-09-22）

- [x] 5.1 实现局部深色、手机封面与歌词预览、紧凑控制和宽屏双栏
- [x] 5.2 实现全屏歌词、可变行高定位、持续高亮和逐层返回
- [x] 5.3 搜索点击立即展开、快照队列、加载反馈、失败重试与进度预览
- [x] 5.4 补充并运行播放器、搜索、控制器回归测试和静态检查
- [ ] 5.5 完成手机模拟器和 macOS 视觉交互验收，记录设备和其他平台边界

### 本轮验证记录

- 变更文件：`music_full_player_view.dart`、`music_search_view.dart`、`music_home_view.dart`、`music_player_controller.dart`、`music_audio_service.dart`、`root_controller.dart`；新增 `music_player_controls.dart` 与 `music_lyrics_panel.dart`；扩展 `music_visuals.dart` / `music_image_widget.dart` 的播放器局部样式参数。同步本变更 proposal/design/spec/tasks，并补充控制器、音频服务、播放页和音乐首页测试。
- `fvm flutter test --no-pub test/app/modules/music_player`：38 项通过。覆盖即时展开、队列快照、过期请求、重试、逐层返回、外层失焦后的 Esc、弹窗优先、歌词滚动与长行、大字体、进度松手提交。
- 定向 `fvm dart analyze`：修改文件无诊断；`fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 ERROR，保留仓库历史 info/warning。定向格式检查、`git diff --check`、`openspec validate upgrade-music-experience --strict` 通过。
- `fvm flutter build macos --debug --no-pub`：通过。实际应用验证搜索点播立即展开、播放进度更新、封面与歌词预览、全屏歌词、宽屏双栏，以及外层失焦后的 Esc 逐层返回。截图位于忽略的 `build/music-player-wide-macos.png` 和 `build/music-lyrics-macos.png`。
- iOS 常规 `fvm flutter build ios --simulator --debug --no-pub` 被 Xcode 27 的旧 Pods deployment target 检查阻挡。仅对临时验证构建传入 `IPHONEOS_DEPLOYMENT_TARGET=15.0` 后编译成功；iOS 18.5 运行时缺少 `libswiftWebKit.dylib`，iOS 27 启动触发未采用 Scene 生命周期检查。未修改部署目标、签名配置或 Scene 工程；构建工具自动改写的 iOS project 已恢复。
- 手机模拟器视觉验收未通过，5.5 和原 4.4 保持未完成。Android/Windows/Linux 本轮未构建；真实出声、后台、锁屏控制与设备手势仍需用户设备验收。
