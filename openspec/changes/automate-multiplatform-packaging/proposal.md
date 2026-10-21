# Proposal

## Why

现有脚本重试会增加版本号，Android 只有分包，缺少可自签名 iOS 包，远程构建需要手动提交、打标签和下载。用户已批准一键发布方案，需要同日稳定版本、可恢复阶段和统一产物目录。

## What Changes

- 同日固定构建号，通用 APK、两种架构 DMG、无签名 IPA ZIP。
- 自动提交已跟踪业务修改，过滤缓存，按当前分支推送不可变标签。
- 精确关联 Windows/Linux Actions，Windows 必需、Linux 尽力收集且不阻断。
- 增加构建状态、校验、互斥、只读预演和隔离回归测试。

## Capabilities

### New Capabilities
- `release-packaging`: 跨平台发布快照、构建恢复及远程产物收集。

### Modified Capabilities
无。

## Impact

修改 scripts 打包入口和文档，新增 Python 标准库编排与测试，必要时调整工作流产物校验。保留现有平台签名与依赖；不影响播放器、业务持久化和 Supabase，不上传官网、不创建 GitHub Release，不修复 Linux 平台适配。正式构建、推送和设备验收独立于本次隔离测试。
