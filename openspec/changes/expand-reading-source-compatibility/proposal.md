# Proposal

## Why

阅读模块当前只有一个已发布站点，书源失效时用户没有可选择的来源。需要在严格、可验证的静态规则边界内扩展站点兼容能力，并逐个验证后发布。

## What Changes

- 扩展静态选择器组合、常见中文编码、字面量请求配置及可取消的搜索间隔；对限流和异常页面明确报错。
- 导入时分别保存经过安全检查的原始定义与 App 执行的适配定义，新增可空 `original_definition` 字段。
- 按 `source_url` 逐个禁用导入、数据库读回复验、通过后启用，目标为云端累计五个不同站点；失败候选不作为可用源。
- 保留旧客户端逐源拒绝不支持定义的行为，不增加 JavaScript、通用 XPath、登录或 WebView 运行时。

## Capabilities

### New Capabilities

- `reading-source-compatibility`: 静态书源兼容、真实站点验收、安全导入和分阶段发布。

### Modified Capabilities

无。现有阅读规范仍由在途的 `add-reading-module` 变更维护。

## Impact

涉及 `lib/app/data/reading/reading_source.dart`、`lib/app/services/reading/`、导入和探测工具、相关测试及 Supabase `public.reading_sources` 的可空字段。可能需要纯 Dart 编码依赖；不改登录、RLS、媒体播放器、阅读 UI 或平台工程。
