## ADDED Requirements

### Requirement: 统一投屏入口
系统 SHALL 保留播放器现有唯一投屏入口，并在一个投屏弹窗中展示当前平台支持的投屏方式，不得在播放器上增加独立 AirPlay 按钮。

#### Scenario: iOS 打开投屏弹窗
- **WHEN** iOS 用户点击播放器的“投屏”按钮
- **THEN** 弹窗同时提供 AirPlay 系统入口和其他 DLNA 设备区域

#### Scenario: Android 打开投屏弹窗
- **WHEN** Android 用户点击播放器的“投屏”按钮
- **THEN** 弹窗显示 DLNA 设备且不显示 AirPlay 入口

### Requirement: 平台 Provider 编排
系统 SHALL 在 Android 上顺序使用原生 jUPnP Provider 和 Dart DLNA Provider，在 iOS 上使用 AirPlay 与 Dart DLNA，在桌面端只使用 Dart DLNA；两个 DLNA 发现引擎 MUST NOT 同时运行。

#### Scenario: Android 首选发现成功
- **WHEN** 原生 Provider 正常发现设备
- **THEN** 系统不得启动 Dart DLNA 发现并由原生 Provider 管理该设备会话

#### Scenario: Android 首选发现失败
- **WHEN** 原生 Provider 初始化失败或在发现窗口内没有设备
- **THEN** 系统完整释放原生 Provider 后启动 Dart DLNA 发现

#### Scenario: 媒体源错误
- **WHEN** 投送失败被分类为 URL、MIME 或接收端解码错误
- **THEN** 系统不得仅通过更换 DLNA Provider 重试

### Requirement: 设备身份与会话所有权
系统 SHALL 优先使用 UDN 对设备去重，并确保一个活动投屏会话只由一个 Provider 控制。

#### Scenario: 两个 Provider 发现同一电视
- **WHEN** 不同发现阶段返回相同 UDN 的设备
- **THEN** 弹窗只显示一个设备且保留当前有效 Provider 的控制信息

### Requirement: 真实起播确认
系统 SHALL 在 SetAVTransportURI 与 Play 后最多等待 15 秒，只有接收端进入 PLAYING 或普通视频进度增长时才判定成功。

#### Scenario: 接收端真实播放
- **WHEN** 接收端在超时前进入 PLAYING
- **THEN** 系统提示成功并暂停本地播放器

#### Scenario: 命令成功但电视未播放
- **WHEN** SOAP 调用返回成功但接收端未进入播放状态
- **THEN** 系统判定本次直连失败并保持或恢复本地播放

### Requirement: 普通影视与直播
系统 SHALL 支持普通影视和直播投屏，并按媒体类型处理进度。

#### Scenario: 停止普通影视投屏
- **WHEN** 普通影视投屏会话结束且取得有效远端位置
- **THEN** 系统将位置交还现有播放进度所有者

#### Scenario: 投送直播
- **WHEN** 用户投送直播媒体
- **THEN** 系统不得对直播执行 Seek，并以 PLAYING 状态确认成功

### Requirement: AirPlay 复用系统播放器
系统 SHALL 使用系统路由选择器和现有 AVFoundation 播放器实现 AirPlay，不得创建第二个业务播放器。

#### Scenario: 标准播放器使用 AirPlay
- **WHEN** 当前后端为 AVFoundation 且用户点击弹窗中的 AirPlay 控件
- **THEN** 系统显示 Apple 路由选择器并保持 Danbo 投屏弹窗状态

#### Scenario: 非标准播放器使用 AirPlay
- **WHEN** 当前后端为 FVP 或 MediaKit
- **THEN** 系统先要求用户确认切换，保存 URL、剧集和进度，通过现有全局流程切换到标准播放器后再提供系统路由控件

#### Scenario: 用户取消系统路由选择
- **WHEN** Apple 路由选择器关闭但没有建立外部播放
- **THEN** 系统不得提示投屏成功或错误地结束本地播放

### Requirement: 生命周期与竞态安全
系统 SHALL 使旧发现、旧投送和旧状态轮询在新会话或页面销毁后失效，并对称释放订阅、Provider、平台锁和代理。

#### Scenario: 快速重复打开投屏
- **WHEN** 用户在上一轮发现未结束时重新发起投屏
- **THEN** 上一轮异步结果不得覆盖当前设备列表或会话状态

#### Scenario: 页面销毁
- **WHEN** 播放页面或投屏弹窗关闭
- **THEN** 系统停止发现和轮询并释放不再需要的平台资源
