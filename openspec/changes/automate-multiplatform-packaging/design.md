# Design

## Context

动机见 proposal.md。现有 scripts/build-danbo.sh 是 Bash 串行构建；两个 GitHub workflow 已响应 v* 标签并上传固定命名 artifact。本地 master 上游为 origin/master，远程默认 main 不可作为推送依据。Linux 最近失败属于 WPE 依赖缺失，不纳入适配修复。

## Goals / Non-Goals

实现批准方案的版本、快照、恢复和收集闭环；不执行本轮正式发布、不修改工程签名/最低系统版本、不修复 Linux 适配。

## Decisions

- Bash 入口定位项目，调用 Python 3 标准库编排。相比 Bash 拼 JSON，Python 更适合状态原子写入、结构化 GitHub 返回值和隔离测试，无第三方 Python 依赖。
- 当前日期固定；pubspec 主版本不硬编码；旧次数文件不再使用。当天已有 8 位构建号沿用。
- git 临时索引从 HEAD 初始化，仅加入显式业务路径，提交后仅同步这些路径到用户索引；缓存暂存状态不被发布。预检未跟踪业务文件、冲突、上游和分叉；构建前后核对发布输入，发现业务变化终止推送。
- 先准备依赖并提交快照，再本地顺序构建；本地全部成功才原子推送当前分支及 SHA 标签。失败不回滚用户文件、提交或历史标签。
- 状态在输出目录 .build-state 下，以完整日期/版本/SHA/工具链摘要隔离，产物包含 SHA256。先生成并验证临时文件，再原子替换。文件锁采用内核锁，退出自动释放。
- 使用 gh 精确查询 push 事件的 workflow/tag/SHA；保存 run ID 与 attempt。重试失败任务一次/每次脚本执行；仅补下载成功任务，过期产物可重跑原 run；无匹配任务时有界等待，不盲目 dispatch 默认分支。
- Linux 在 Windows 完成后查询一次，不等待、不自动重跑；失败作为警告。所有 Apple 构建串行；去掉 clean，保留代理和 Android SDK 同步。
- Flutter 3.44.9 的 `--no-pub` 同时跳过 Release 插件注册生成，因此各构建命令保留默认插件准备流程；提交前对 Android/macOS/iOS 执行 Release config-only。输入摘要排除 `local.properties` 中 Flutter 生成的模式/版本字段与 Apple Generated.xcconfig，继续校验 SDK、自定义属性、签名输入和 Git 源文件。

## Risks / Trade-offs

- [同版本内容更新] → 提交和不可变标签区分，终端与清单标识批次；用户已选择一天一个版本。
- [构建自动修改工程] → 不静默提交构建后的业务变化，提示再次执行形成新快照，避免远程/本地不一致。
- [跨平台环境] → 本轮用临时仓库和命令替身验证控制流，正式发布及自签名真机安装另外验收。
- [敏感构建输入] → 只保存摘要、不记录内容，既有工具输出不落盘；不新增凭据或修改认证。

## Migration Plan

更新入口与文档，保留旧包与次数文件；新状态不采信无记录旧包。回滚仅恢复本次脚本/工作流改动，不删除用户文件或远程标签。
