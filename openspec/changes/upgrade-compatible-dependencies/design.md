## Context

项目使用 Flutter 3.44.9 / Dart 3.12.2，`ios/Podfile` 固定 iOS 13，`android/app/build.gradle.kts` 使用 Flutter 默认的 `compileSdk 36` 与 `targetSdk 36`，Android Gradle Plugin 为 8.9.1。`pub outdated` 显示部分直接依赖已有新版本，但部分主版本会要求 iOS 14、`compileSdk 37` 或 AGP 8.12.1。

网络调用由 `lib/app/utils/network/http_manager.dart` 等管理；FVP 与 `video_player` 由 `lib/app_session.dart`、`lib/app/common/video_player/player_controller.dart` 管理；分享、权限和下载分别分布在业务 Controller/Service 中。升级必须保持这些状态所有者和资源释放顺序不变。

## Goals / Non-Goals

**Goals:**

- 将每个直接依赖升级到现有 SDK、iOS 13、Android 构建配置可解析的最高稳定版本。
- 将锁文件中的可升级传递依赖同步到兼容版本。
- 通过静态检查、重点单测和平台构建识别升级引入的编译或 API 问题。

**Non-Goals:**

- 不将 iOS 最低版本提升至 14，不修改 Android `compileSdk`/`targetSdk`、AGP、Gradle、Kotlin、签名或发布配置。
- 不引入新功能、修改 Supabase schema、持久化格式、播放器状态模型或用户可见交互。
- 不为了追求最新版本使用临时 `dependency_overrides` 绕开依赖约束。

## Decisions

### 以 `flutter pub upgrade` 的兼容解析结果为版本上限

保留不兼容主版本的现有约束，并保持用户明确指定的 `dlna_dart: 0.1.0` 固定版本，然后执行常规 `fvm flutter pub upgrade`。这会更新其余可在约束内解析的依赖和 lockfile，而不会将 `file_picker` 升至要求 iOS 14 的 12.x，也不会将 `permission_handler`、`share_plus`、`package_info_plus` 或 `wakelock_plus` 推至会改变 Android 构建要求的版本。

备选方案是使用 `--major-versions`。不采用它，因为解析结果明确要求平台基线变更，与本次范围冲突。

### 直接依赖采用精确版本

将 `pubspec.yaml` 的直接第三方依赖写为当前 `pubspec.lock` 的精确版本，包含原先为版本范围、`any` 或空版本的声明。Flutter SDK 依赖保持 `sdk: flutter`。这避免不同机器在重新解析时获取同一兼容范围内的不同版本；后续升级必须显式修改版本并验证。

### 只处理实际出现的弃用或编译问题

先完成依赖解析与分析，再仅修改受影响调用点。重点检查 `Share.share`、文件选择、权限、设备信息、Dio 拦截器和播放器调用；不预先重构稳定调用链。若 `Share.share` 在兼容版本下仍可用，则保留，避免将业务行为变更混入升级维护。

### 按风险验证

先验证 YAML、格式、静态分析和相关单测；再验证 Android Debug、iOS 无签名 Debug 和 macOS Debug（依赖环境可用时）。播放器、分享、权限和文件夹选择仍需真机/桌面手工验收，因为构建与单测不能证明原生弹窗和媒体生命周期正确。

## Risks / Trade-offs

- [最新功能未全部获得] → 保持不兼容主版本在当前兼容上限，并在后续平台基线升级中单独评估。
- [FVP/video_player 行为回归] → 保持现有播放器状态所有权、取消和释放顺序，执行相关单测与真机播放回归。
- [传递依赖升级造成原生构建失败] → 不修改平台基线；将失败精确归因到插件和平台，再决定是否回退单个直接依赖。
- [下载、权限或分享的运行时回归] → 覆盖现有单测并列出设备验收项，保留现有权限声明和用户交互。

## Migration Plan

1. 修改直接依赖约束并运行常规升级，生成新的 lockfile 与插件注册文件（如工具确实生成）。
2. 修复升级产生的最小编译/API 问题并完成静态、单测、构建验证。
3. 发布前在 Android、iOS、macOS 验收播放、分享、权限和目录选择。
4. 若出现平台回归，回退导致问题的直接依赖约束与 lockfile，不回退用户现有未提交修改。

## Open Questions

- 无；iOS 13 和当前 Android 构建基线由本次用户决策固定。
