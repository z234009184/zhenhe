# Tasks

## 1. 注册接口与网页状态逻辑

- [x] 1.1 记录 `website/` 现有文件哈希与 `git status --short`，核对当前 Supabase Auth HTTP 请求契约；将安全的端点、字段与响应状态写入 `website/README.md`，不记录任何凭据，确认与本提案只读核查无漂移。
- [x] 1.2 先补邀请码解析与表单校验测试，再实现可独立测试的网页逻辑模块；使用 `node --test` 覆盖大小写、空白、缺失、非法及冲突参数、邮箱、密码长度和确认密码。
- [x] 1.3 先补请求与状态测试，再接入匿名邀请码校验、signup metadata、会话内存管理和钱包关联核对；以可注入 fetch 测试确认只向本项目端点请求，注册请求携带当前 code，未引用服务端密钥。
- [x] 1.4 实现并验证注册成功、未绑定、核对失败重试、等待邮箱验证、重复账号、429、提交超时、重复点击、校验乱序和页面离开分支；测试证明核对重试不会再次注册，成功和异常路径不泄露凭据。

## 2. 网页表单与安装引导

- [x] 2.1 新增 `website/dist/invite/index.html`、样式及 UI 绑定，复用官网品牌与图标；完成邮箱/密码/确认密码、邀请状态、已有账号指引和隐私入口，验证 JS 语法及所有本地资源路径。
- [x] 2.2 接入注册状态与固定官网下载按钮，实现 noindex、referrer 限制、错误可访问性和无 JS 提示；测试证明任意 URL 参数不能控制下载目标，不使用 localStorage 或 sessionStorage 存储密码与会话。
- [x] 2.3 浏览器检查 320/390/768/1440 宽度、键盘、加载和错误状态，以及成功后 `/#download` 导航；保留不含账号/密码的验收截图，在 README 记录实际浏览器与证据边界。

## 3. 客户端邀请入口

- [x] 3.1 先增加邀请链接纯逻辑测试，再在 `AppConstants` 集中官网地址并实现链接生成；以 `fvm flutter test` 验证合法码、空码、异常字符与 URL 编码，确认不引入 Flutter Web 或原生依赖。
- [x] 3.2 更新 `InviteController` / `InviteView`：增加复制链接、调整分享文本及规则说明、保留复制邀请码；扩展 `test/app/modules/invite/invite_view_test.dart` 验证剪贴板、分享参数、退出/切号、失败反馈与窄屏布局。
- [x] 3.3 验证 `CapabilityService` 门禁不变，运行邀请页、`register_invite_code_test.dart` 与相关 capability 测试；用 `expectStyleClean` 或现有样式检查确认新增 UI 只用 Zh 组件和令牌。
- [ ] 3.4 对本次 Dart 文件执行 `fvm dart format --output=none --set-exit-if-changed`、`fvm dart analyze`，运行 `fvm flutter build macos --debug` 及本机分享/复制检查；分别记录构建和交互结果，Windows/Linux 与移动真机缺失时标注未验证。

- [x] 3.5 将“我的 → 分享好友”在邀请能力开启时复用邀请页，保留关闭能力时的原分享行为；用路由测试与模拟器检查两入口生成相同链接。

## 4. 部署准备与端到端验收

- [x] 4.1 扩展 `website/deploy/publish.sh` 的显式打包清单及新增文件权限，保留完整备份，准备邀请路径静态降级页；执行 `sh -n` 和本地打包清单检查，更新 README 的发布/回滚步骤。
- [x] 4.2 在实现已可验收时明确专用测试账号的精确目标和必要授权；执行真实网页注册，经 MCP 按测试 ID 核对 `auth.users`、`profiles`、`invite_bindings`，确认 inviter_id 与链接对应，默认保留账号、不做充值或自动删除。
- [x] 4.3 使用测试账号验证邀请方记录、被邀请方现有 App 登录、默认资料与钱包可读；如果网页基础资料暴露现有兼容性缺陷，先补复现测试再最小修复，记录真实证据，不以 mock 替代端到端结果。
- [x] 4.4 运行相关 Node / Flutter 测试及跨模块 analyzer；依赖已具备时执行 `fvm flutter test --no-pub --reporter compact`，对本次新增诊断或失败完成归因与修复；iOS 模拟器只用已有 iOS 27.0，其他平台缺失证据明确列出。
- [x] 4.5 部署到现有 `zhenhe-server` 官网目录，验证 HTTPS 直接访问与刷新、产物哈希、接口预检、浏览器注册关联和下载跳转；记录备份位置，失败时按明确文件清单回滚，保留已发邀请链接的降级指引。
- [x] 4.6 完成 `git diff --check`、`git status --short` 及目标 diff 审阅，确认原有官网文件未被意外覆盖、无调试代码/凭据/隐私进入产物；交付部署地址、修改文件、各层验证结果与未验收项，不把客户端源码改动等同于安装包已发布。


## 最终验收补充

- 3.4 的格式、分析与 macOS 构建均通过；真实复制/分享交互在 iOS 27.0 专用模拟器完成。为保留用户当前 Mac 登录状态，macOS 本机交互未验收，因此该混合任务仍保留未勾选。
- Node 18 项通过；Flutter 全量 1315 项通过、1 项跳过；全仓 analyzer 0 error、252 项历史 info/warning。
- 网页已部署，真实数据库绑定与两个账号的 iOS 登录、邀请列表已验证。客户端正式安装包发布不在本提案范围。
- 收尾第二次退出时发现既有个人资料头部加载动画重复 key 断言；已在 website/README.md 记录，未将退出稳定性标记为通过。
