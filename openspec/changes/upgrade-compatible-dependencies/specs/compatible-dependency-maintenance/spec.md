## ADDED Requirements

### Requirement: 兼容基线内的依赖解析
系统 SHALL 将未被用户明确固定版本的直接第三方依赖解析至现有 Flutter、Dart、iOS 13 和 Android 构建基线支持的最高稳定版本，且不得通过 `dependency_overrides` 强行解析不兼容版本。

#### Scenario: 解析兼容升级
- **WHEN** 在 Flutter 3.44.9 / Dart 3.12.2 环境运行常规依赖升级
- **THEN** `pubspec.lock` SHALL 记录可解析的兼容版本，用户固定版本 SHALL 保持不变，且 `pubspec.yaml` 不要求提高 iOS 或 Android 构建基线

### Requirement: 不兼容主版本的保护
系统 MUST 保持要求 iOS 14、Android `compileSdk 37` 或 AGP 8.12.1 以上的依赖主版本不被引入当前发布构建。

#### Scenario: 发现平台基线冲突
- **WHEN** 依赖最新版本的 SDK 或平台要求高于当前项目基线
- **THEN** 系统 SHALL 保留该依赖的最高兼容版本，并在升级结果中说明限制原因

### Requirement: 直接依赖版本锁定
系统 MUST 将每个直接第三方依赖声明为当前 lockfile 中的精确版本；Flutter SDK 依赖 MUST 保持 SDK 引用。

#### Scenario: 固化已验证的解析结果
- **WHEN** 兼容依赖升级与解析完成
- **THEN** `pubspec.yaml` 中每个直接第三方依赖的版本 SHALL 与 `pubspec.lock` 一致

### Requirement: 升级后行为验证
系统 SHALL 对网络、播放器、下载、分享、权限和文件选择相关调用执行静态检查与针对性测试，并将原生交互留给受影响平台的设备验收。

#### Scenario: 依赖升级完成
- **WHEN** 兼容依赖升级已写入项目
- **THEN** 静态检查与相关单测 SHALL 无本次新增错误，且验收清单 SHALL 覆盖 Android、iOS 和桌面原生交互
