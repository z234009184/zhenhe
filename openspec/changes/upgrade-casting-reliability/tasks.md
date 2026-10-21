## 1. 依赖与统一模型

- [x] 1.1 精确升级 `dlna_dart 0.1.1`，接入受控 Android-only `media_cast_dlna` 与精简 AirPlay 路由选择器依赖，并核对平台基线和生成文件
- [x] 1.2 新增协议、Provider、设备、媒体请求、会话状态和失败阶段模型及单元测试
- [x] 1.3 定义可取消的 CastProvider 接口和统一的脱敏诊断环形记录

## 2. 统一投屏服务与弹窗

- [x] 2.1 实现应用级 CastService、generation 竞态防护、资源清理和 AppSession 初始化
- [x] 2.2 实现 Dart DLNA Provider 的发现、投送、状态确认与错误分类
- [x] 2.3 将现有 DLNAController 重构为统一投屏弹窗，保留一个播放器入口并接入普通影视和直播
- [x] 2.4 补齐 Provider 编排、设备去重、真实起播、本地暂停/恢复和生命周期单元测试

## 3. Android 原生 DLNA

- [x] 3.1 精简 Android-only `media_cast_dlna`，移除 iOS 声明和非必要权限并补显式 MIME/HLS 支持
- [x] 3.2 实现 Android Provider、原生优先/Dart 顺序降级以及 Provider 切换前的完整释放
- [x] 3.3 验证 Android merged manifest、依赖树、MulticastLock、jUPnP 服务和 R8 配置

## 4. DLNA 媒体代理

- [x] 4.1 实现带随机令牌和目标地址限制的局域网代理会话及 HEAD/GET/Range/206 转发
- [x] 4.2 实现 HLS 主从列表、URI 属性、KEY、MAP、MEDIA、I-FRAME、查询参数、重定向和直播刷新重写
- [x] 4.3 将直接投送、15 秒状态确认、代理启动和单次代理重试接入 CastService
- [x] 4.4 实现 Android 代理活动时的 dataSync 前台服务、停止通知和生命周期联动
- [x] 4.5 补齐渐进式媒体、HLS、安全令牌、网络失败和代理清理测试

## 5. iOS AirPlay

- [x] 5.1 接入只含 AVRoutePickerView 的精简 AirPlay 实现，保持 CocoaPods 和 iOS 13 基线
- [x] 5.2 在投屏弹窗中呈现 AirPlay 卡片，不增加播放器按钮且不把系统面板关闭误判为选中
- [x] 5.3 实现 FVP/MediaKit 到 AVFoundation 的用户确认切换与 URL、剧集、进度恢复测试

## 6. 诊断与验证

- [x] 6.1 在失败态提供中文脱敏诊断摘要和复制操作，并验证不含 URL、Header、Token、设备名或完整 IP
- [x] 6.2 对本次 Dart 文件执行格式、目标分析、相关测试和全量无新增 ERROR 检查
- [x] 6.3 完成 Android Debug、iOS 无签名 Debug、macOS Debug 构建和最终差异检查；Windows/Linux 保留 CI 验证说明
- [ ] 6.4 按小米、海信、TCL、创维、乐播与 Apple AirPlay 设备矩阵执行每组 10 次、15 秒内起播且持续 60 秒的真机验收
