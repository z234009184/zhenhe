## Why

项目的直接依赖有多个可用更新，但其中部分最新主版本会抬高 iOS 或 Android 构建基线。需要在保持 iOS 13、当前 Android 构建基线和既有用户行为的前提下，升级到每个依赖的最高兼容版本，获得已发布的稳定性和安全性修复。

## What Changes

- 更新 `pubspec.yaml` 与 `pubspec.lock` 中可在既有平台基线内解析的第三方包、插件及开发依赖；用户明确固定版本的依赖除外。
- 将所有直接第三方依赖声明为与当前 lockfile 一致的精确版本，确保依赖解析可复现。
- 对受升级影响的调用点做最小兼容调整，移除已弃用 API 的使用。
- **不升级** 会要求 iOS 14、Android `compileSdk 37` 或更高 Android Gradle Plugin 的依赖主版本。
- 验证依赖解析、静态检查、重点单元测试与可在本机执行的受影响平台构建。

## Capabilities

### New Capabilities

- `compatible-dependency-maintenance`: 在既定 Flutter、iOS 与 Android 构建基线内维护第三方依赖，并防止不兼容版本进入发布构建。

### Modified Capabilities

- 无。

## Impact

- 影响 `pubspec.yaml`、`pubspec.lock` 及可能的 `analysis_options.yaml`。
- 可能影响网络请求、播放器、分享、权限、设备信息、下载和平台插件注册；不修改 Supabase schema、持久化格式、签名、包名、最低系统版本或发布渠道。
- 播放器与原生插件需要在 Android、iOS、macOS 等受影响平台分别验证；Windows/Linux 由现有 CI 工作流继续覆盖。
