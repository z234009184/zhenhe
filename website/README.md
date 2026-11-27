# 帧盒文音官网

正式地址：https://zhenhewenyin.top/

独立静态官网，不依赖 Flutter Web，不修改客户端或 Supabase。

## 文件

- `dist/index.html`：介绍、六个安装包直链、TestFlight 安装入口、安装问答、搜索引擎元数据。
- `dist/styles.css`：暖黑 / 黄绿色响应式品牌样式。
- `dist/app.js`：影视与音乐展示切换、当前系统提示；不会自动下载，也不会猜测 Mac 芯片。
- `dist/assets/`：现有应用图标与本机客户端实际截图。未包含账号页、阅读历史或凭据。
- `dist/robots.txt`、`dist/sitemap.xml`：搜索引擎入口。
- `deploy/publish.sh`：备份后发布静态文件。
- `deploy/renew_certificate.py`：使用宝塔现有 ACME 配置，仅续期官网证书。
- `qa/`：浏览器验收截图，不上传到站点根目录。

## 预览与更新

在仓库根目录执行：

```sh
python3 -m http.server 4173 --bind 127.0.0.1 --directory website/dist
```

更新下载地址时修改 `dist/index.html` 中的对应链接，同时核对文件大小。修改 JS/CSS 后递增 HTML 中的 `?v=` 版本以避免旧缓存。

发布使用已配置的 `zhenhe-server` SSH 别名：

```sh
sh website/deploy/publish.sh
```

## 服务器位置

- 宝塔站点：`zhenhewenyin.top`，站点 ID 为 `5`。
- 网站根目录：`/www/wwwroot/zhenhewenyin.top`。
- Nginx 配置：`/www/server/panel/vhost/nginx/zhenhewenyin.top.conf`。
- 发布备份：`/www/backup/zhenhe-website/20261111-144436/`；后续发布自动新建时间戳目录。
- 初次建站 / SSL 前备份：`/www/backup/zhenhe-website/20261111-144344/`。
- 证书脚本：`/www/server/scripts/zhenhe-renew-certificate.py`。
- 定时配置：`/etc/cron.d/zhenhe-website-certificate`，每天服务器时间 04:17 检查。
- 续期日志：`/www/wwwlogs/zhenhe-website-certificate.log`。
- 证书到期：2027-02-09；剩余有效期不足 30 天时尝试续期。

回滚时从选定发布备份的 `site.tar.gz` 恢复网站文件；需要回滚配置时使用同目录的 `nginx.conf`，先执行 `/www/server/nginx/sbin/nginx -t`，成功后再执行 `/www/server/nginx/sbin/nginx -s reload`。不要改动其他域名的配置或证书。

## 2026-11-11 验证记录

- `node --check website/dist/app.js`：通过。
- `sh -n website/deploy/publish.sh`、Python AST 解析：通过。
- HTML 本地资源、锚点与六个不同下载地址检查：通过。
- 六个森络盘下载链接 HEAD 检查：均返回 200 与对应文件类型、文件大小。
- 桌面 1440、平板 768、手机 390 与窄屏 320 CSS 像素：无横向溢出；390 手机下载区使用单列。
- 正式站点展示切换、下载区导航、安装问答展开正常；浏览器无 error/warn 日志。
- `curl -I http://zhenhewenyin.top/`：301 跳转到 HTTPS。
- `curl -I https://zhenhewenyin.top/`：200，证书域名验证通过。
- 线上 HTML、CSS、JS、三张图片、robots 与 sitemap 的 SHA256 与本地逐个一致。
- `/www/server/nginx/sbin/nginx -t`：通过；crond 为 active。
- 续期脚本执行：当前证书有效期超过 30 天，正确跳过；未通过重复签发模拟未来续期。
- `git diff --check`：通过。

浏览器尺寸模拟不等于手机真机 / 各操作系统安装验收。此次未重新打包、安装或验证六个客户端；iOS IPA 仍需要用户有效签名和安装工具。下载包由外部森络盘提供，其后续可用性取决于外部服务。

## TestFlight 入口补充

2026-11-11：iOS 下载卡片新增 TestFlight 主按钮，保留 IPA 次按钮，并更新安装问答与下载区说明。Apple 邀请页返回 200，标题为帧盒文音；线上 HTML / CSS 与本地一致，浏览器已确认按钮链接正确。`nginx -t`、`node --check`、`sh -n`、`git diff --check` 通过。本次未加入测试或在 iPhone 真机安装。发布备份：`/www/backup/zhenhe-website/20261111-144841/`。

## 网页邀请注册（2026-11-11）

- 入口：`https://zhenhewenyin.top/invite/?code=<6位邀请码>`；无 code 时允许普通注册。
- `dist/invite/index.html`、`invite.css`、`page.js` 负责表单与结果；`registration.js` 负责校验、请求与状态，`public-config.js` 只复用现有客户端的 anon 公开配置。
- 账号仍属于现有帧盒文音 Supabase。网页不保存密码、access token 或 refresh token，不提供注册后补绑，也不调整首充奖励、RLS、认证或能力门禁。
- 请求契约来自 [Supabase Auth OpenAPI](https://github.com/supabase/auth/blob/master/openapi.yaml)：`POST /auth/v1/signup` 发送 `email`、`password`、`data.invite_code`；有会话时响应顶层带 `access_token` 与 `user`，等待验证时可以仅返回用户对象。不能仅凭 user 对象认定注册及邀请已完成。
- 注册前 `POST /rest/v1/rpc/check_invite_code`，body 为 `p_code`，只返回布尔值；注册后用当前会话调用 `get_my_wallet`，初始化基础资料并核对 `has_inviter`。邀请关系仍由 `auth.users` 触发器创建。
- 查询失败只重试核对。注册请求超时不给“注册失败”定论，不自动重发；引导用户到 App 登录。无 session 时提示检查验证邮件或登录，不显示“邀请已关联”。
- 下载入口固定为官网 `/#download`，忽略外部传入的跳转目标。现有六个平台安装包和 TestFlight 入口保持原样。

验证命令：

```sh
node --test website/tests/*.test.mjs
node --check website/dist/invite/page.js
node --check website/dist/invite/registration.js
sh -n website/deploy/publish.sh
```

发布脚本已将 `invite/` 纳入显式打包清单；`tests/`、`qa/`、`deploy/` 不上传至站点根目录。依旧先备份整个站点，再发布静态文件，无需改 nginx、证书或公网端口。页面禁止缓存混用时更新入口 JS 与内部 import 的版本参数。

回滚邀请功能时，先核对本次备份：恢复被本次覆盖的旧文件；将 `deploy/invite-fallback.html` 放到站点的 `invite/index.html`，暂时停止网页注册并保留官网与 App 手工填写邀请码指引。其余新增静态文件可保留，不能递归清空官网目录，不能删除账号或邀请数据。降级页复用 `invite/fallback.js` 与无副作用的解析模块，直接显示规范化邀请码；缺失或冲突值给出提示，不依赖 API 或会话。因此回滚时保留这两个 JS 文件。

当前本地浏览器检查：320 / 390 / 768 / 1440 CSS 像素无横向溢出；无效邀请码和必填字段反馈正常，未观察到控制台 error/warn。具体线上部署与真实账号验收结果见后续交付记录，不能用上述检查替代真实注册或设备登录。


## 邀请闭环部署与验收结果（2026-11-11）

正式入口：<https://zhenhewenyin.top/invite/>。邀请链接格式为 `/invite/?code=<邀请码>`。

本次发布备份为 `/www/backup/zhenhe-website/20261111-154613`。官网原有 HTML、CSS、JS、图片和下载链接与开始时哈希一致；仅扩展发布脚本、说明文档并新增邀请目录。线上主页与邀请页 HTTPS 200，9 个核对文件与本地产物哈希一致，JS/CSS MIME 正确，`nginx -t` 通过。Supabase schema、RLS、认证设置和奖励规则均未修改。

### 已执行的真实闭环

1. 经用户明确批准，通过普通网页注册创建两个专用验收账号；第二个账号通过正式邀请链接注册，网页显示“注册成功，邀请已关联”。密码仅在验收工具内存中使用，不写入代码或文档。
2. Supabase MCP 按测试账号精确核对：邀请人、被邀请人匹配，绑定记录恰好 1 条，资料已创建，金币余额 0，两账号金币流水合计 0。账号按批准默认保留，未充值或删除。
3. 在单独创建的 **iOS 27.0** 模拟器中，两个网页账号均成功登录本次客户端构建；被邀请人默认资料与钱包可读。邀请方显示“已邀请 1 人”，记录显示打码邮箱、注册日期和“未充值”，累计奖励 0。
4. “分享好友”和“邀请好友”均实际进入同一邀请页，展示当前用户自己的邀请码；切换账号后邀请码随钱包切换。复制邀请链接显示成功反馈，系统分享面板能打开；未向任何第三方联系人发送消息。链接具体内容和分享参数同时由自动测试验证。
5. ChatGPT 内置浏览器检查 320 / 390 / 768 / 1440 CSS 像素，无横向溢出；输入校验、正式网页注册、成功后的官网下载区导航已验证。截图见 `qa/invite-registration-success.png`、`qa/invite-mobile-live.png`、`qa/invite-desktop-live.png`、`qa/invite-app-record-live.png`。

### 验证命令与结果

- `node --test website/tests/*.test.mjs`：18 项通过。
- `fvm flutter test --no-pub --reporter compact`：1315 项通过，1 项跳过。
- `fvm dart format --output=none --set-exit-if-changed <本次 9 个 Dart 文件>`：0 文件需格式化。
- `fvm dart analyze <本次业务及测试文件>`：0 error；旧 `external_services_test.dart` 的两个 `http` 传递依赖 info 保持原状，其他目标文件无诊断。
- `fvm flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings`：0 error，252 项现有 warning/info，未新增诊断。
- `fvm flutter build macos --debug --no-pub`：最终源码构建成功。
- iOS：通用 `flutter build ios --simulator` 首次遇到 CocoaPods 模块缺失；改用现有 workspace、明确的 iOS 27.0 模拟器 destination 和独立 DerivedData 后 `xcodebuild ... build` 成功。无签名构建因媒体动态库未签名无法启动；移除命令行 `CODE_SIGNING_ALLOWED=NO`、沿用工程正常模拟器签名后启动并完成上述真实验收。没有修改 iOS 工程、Podfile、依赖、签名配置或安装新运行时。
- `sh -n website/deploy/publish.sh`、`openspec validate add-web-invite-registration --strict`、`git diff --check`：通过。

### 发布边界与发现的问题

网页已正式上线；客户端修改仍是工作区源码与本地调试构建，**未发布新的正式安装包或 TestFlight**。现有官网下载包没有被替换，因此存量客户端的分享文案需要升级到后续包含本次改动的版本才会更新。网页注册的账号已证实可用于 App 登录。

第二次退出测试账号时观察到个人资料头部 `AnimatedSwitcher` 的 `Duplicate keys found`（`loading`）断言，随后出现 `_dependents.isEmpty`。该组件位于 `lib/app/modules/profile/widgets/profile_hero_section.dart`，本次未修改；第一次退出及两次登录成功。本次仅记录这一退出流程缺陷，尚未确定完整触发条件或修复，不把退出稳定性宣称为通过。

未验证 Android、Windows、Linux 构建或真机；macOS 仅完成构建，未退出用户正在使用的真实账号做分享交互。iOS 为模拟器验证，不能代替真机系统分享、安装和商店发布验收。首充奖励未执行资金测试，沿用既有规则。
