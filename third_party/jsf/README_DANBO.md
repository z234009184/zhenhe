# Danbo 的 jsf 固定版本

此目录来自发布的 `jsf` 1.1.0 包，保留原许可证；示例、图片和上游测试不纳入 Danbo 版本控制。Danbo 仅将 iOS 和 macOS 的 `Package.swift` 中 `jsf` library 改为动态链接：上游默认静态链接时，本项目的 macOS Flutter 调试构建虽然成功，但 `JsRuntime` 在实际运行中找不到 `jsf.framework/jsf`。修改后 macOS 构建和集成测试均能加载 QuickJS。

本地路径依赖用于锁定这项平台修复；更新上游版本时须重新比较两个 manifest、重跑平台构建及实际脚本执行。当前产品中的脚本能力仅在 macOS 开放；其他平台须完成运行时限额与取消验证后才能启用依赖脚本的书源。
