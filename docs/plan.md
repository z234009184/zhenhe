# 帧盒文音（zhenhe）Fork 计划

> 本文件是 Claude 规划、Codex 实施、Claude 验收的工作底稿。每次只委派一个任务；完成一个任务就勾选并补充实际结果。

## 0. 背景与目标

- 新项目 **帧盒文音**（英文标识 `zhenhe`）从 danbo 派生：功能与大致逻辑相同，但代码、git 仓库、服务器、Supabase、签名、包名全部独立，与 danbo 不再有任何联系。
- 来源：danbo `master` 提交 `73b9fdeb`「优化短剧」的完整内容（不含已跟踪的 `.gradle/` 缓存）；新仓库为全新历史，首个提交 `d5f659b`，暂无远程。
- 第一阶段目标：**Fork 项目在新后端上完整跑起来**（macOS / iOS 模拟器 / Android Debug 可启动，登录、配置加载、资源源、收藏、短剧可用）。
- 之后再做：UI 风格与布局整体重做（阶段 4）、逻辑优化与新功能（阶段 5，另行讨论）。

已定决策：

| 项 | 值 |
|---|---|
| 目录 | `~/Desktop/zhenhe` |
| Dart 包名 | `zhenhe` |
| 显示名 | 帧盒文音 |
| Android applicationId / namespace | `com.zhenhe.app` |
| iOS / macOS Bundle ID | `com.zhenhe.app`（iOS 多包名变体是否保留待定，见 §6） |
| git | 全新历史，远程稍后关联 |

## 1. ⚠️ 安全红线（新会话开始前必读）

1. 本仓库的 `AGENTS.md` 和 `.codex/config.toml` **仍是从 danbo 复制来的**：其中 Supabase MCP `127.0.0.1:8080` 隧道指向的是 **danbo 旧服务器 38.76.202.248**。在完成任务 T0 之前，**禁止通过该 MCP 或 SSH 对任何数据库执行写操作**，以免误改旧项目。
2. 旧 danbo 数据库在迁移中**只读**：只导出 schema 与数据，不改旧库任何东西。
3. 不把 danbo 的 Android `key.jks`、友盟 Key、iOS 证书、旧 Supabase anon key 带进新项目的最终版本。
4. 密码、service-role key、数据库凭据、私钥不写入仓库、日志或聊天。

## 2. 阶段 1：环境与规则隔离（Claude 亲自做）

- [x] **T0 更新项目规则与 MCP 配置**
  - 结果：SSH 别名 `zhenhe-server`（密钥登录）；Supabase 部署目录 `/www/supabase-project`；宝塔 nginx 把 `supabase.zhenhewenyin.top` 反代到 Kong `127.0.0.1:8000`。Kong `/mcp` 保持默认 403（反代后无法用 IP 白名单区分公网），MCP 改为隧道直连 Studio 容器：`scripts/zhenhe_mcp_tunnel.sh` 建 `127.0.0.1:8081 -> supabase-studio:3000`，端点 `http://127.0.0.1:8081/api/mcp`。`.codex/config.toml`、新增 `.mcp.json` 均为 `supabase_zhenhe`；`~/.codex/config.toml` 增加本目录信任（已备份）。验收：`codex mcp list` 可见 `supabase_zhenhe`；MCP 查询返回 PostgreSQL 17.6，服务器地址 `172.19.0.4` 与新服务器 `supabase-db` 容器一致，public 表 0、auth 用户 0。
  - 遗留：新服务器 5432/6543（Supavisor）与 8000/8443（Kong）直接暴露公网，建议之后在防火墙只放行 80/443 和 SSH（需单独确认）。
  - 需用户提供：新服务器 SSH 地址（并确认 `~/.ssh` 中已配置可用密钥/别名）、新 Supabase 部署目录、对外 API 地址（URL + 端口/域名）、publishable(anon) key。
  - 新隧道使用不同本地端口（建议 `127.0.0.1:8081 -> 新服务器 127.0.0.1:8000`），避免和 danbo 的 8080 混用。
  - 改 `.codex/config.toml`（新端口）、`AGENTS.md`（项目名、服务器、MCP、打包脚本说明）、`.claude/launch.json` 等。
  - 验收：`codex mcp list` 可见新 MCP；通过新 MCP 查询 `select current_database(), version()` 确认连的是新库。

## 3. 阶段 2：Supabase 数据迁移（Claude 亲自做，SQL 风险高，不委派）

客户端当前实际使用的表 / RPC（来自 `lib/` 静态扫描）：

| 类型 | 名称 | 数据性质 | 建议 |
|---|---|---|---|
| 配置 | `config`、`websides`、`data_center` | 运营配置 | 迁 schema + 数据，之后按新品牌改值 |
| 资源 | `resource`、`custom_vod_resource`、`custom_live_resource`、`short_drama_sources`、`reading_sources`、`reading_media_sources`、`contribute` | 资源源/投稿 | 迁 schema；数据按需（见 §6 问题 2） |
| 用户 | `profiles`、`favorite`、`short_drama_follows`、`user_sessions` | 用户数据 | 迁 schema；数据默认**不迁**（见 §6 问题 1） |
| RPC | `get_my_vip_access` | VIP 判定 | 迁函数 |
| 其他 | `vip_refund_requests`、`douban_proxy_cache` 等迁移脚本中的对象 | 待核实 | 盘点后决定 |

- [x] **T1 盘点旧库**（只读）：列出 public schema 全部表、视图、函数、触发器（尤其 `auth.users -> profiles` 触发器）、RLS 策略、索引、序列、Storage bucket、Edge Function、cron 任务；标出客户端未使用的表，与用户确认是否丢弃。
  - 结果见 `docs/migration/t1_old_db_inventory.md`：26 张表、32 个函数、11 个触发器、36 条策略；`auth.users` 上无触发器（`profiles` 由客户端 upsert）；另需迁 `watch_progress`、`douban_cache`（结构）、VIP 管理相关表与 15 个 `admin_*` RPC。
  - ⚠️ 发现旧库 `profiles.password` 明文存储且 anon 可读，新基线不建该列；§5 的 RLS 收紧与丢弃清单待用户确认后进入 T2。
- [x] **T2 导出 schema**：`pg_dump --schema-only --schema=public`（只含需要的对象）+ 对照 `database/migrations/001~011`，整理为新仓库 `database/migrations/000_baseline.sql`（单一基线，可重复执行）。
  - 结果见 `docs/migration/t2_baseline.md`：21 表 / 27 函数 / 10 触发器 / 23 策略 / 新增视图 `profiles_public`；在 PG17 临时容器中连续执行两次通过，结构与旧库逐项一致（仅删 `profiles.password`），RLS 与 VIP 保护用模拟用户验证通过。旧迁移 001–011 归档到 `docs/migration/legacy_migrations/`。
  - T9 追加：消息列表与用户数改用 `profiles_public`；`updateProfileAccount()` 停止写密码。
- [x] **T3 新库建表**：经用户确认后在新库执行基线；校验表/列/RLS/函数数量与旧库一致。
  - 结果（2026-10-21）：以 `postgres` 身份先 `ROLLBACK` 试跑通过，再正式执行 `000_baseline.sql`（commit `cbe21e7` 版本）`exit=0`。新库 21 表 / 27 函数 / 10 触发器 / 23 策略 / 视图 `profiles_public` / cron `clean-douban-cache`；列 227、索引 45 与验证结果逐项一致；全部表启用 RLS，所有者 `postgres`；11 个容器健康。
  - 端到端：经 `https://supabase.zhenhewenyin.top` 用 publishable key 匿名访问——`config`、`resource`、短剧源（含 parser 关联）、`profiles_public`、`douban_cache_get` 返回 200；`profiles`、`favorite`、`reading_sources`、`douban_cache`、写 `custom_live_resource`、`get_my_vip_access`、`admin_*` 均返回 401/42501。登录态在真实库事务内模拟两名用户后回滚（未留下任何用户或数据）：只见本人资料与收藏、冒充他人写入被拒、自设 VIP 被还原、非管理员调 `admin_*` 被拒。
  - 未做：未注册真实测试账号（新库保持零用户），真实登录链路留到 T5 配好 Auth 后、T12 冒烟时验证。
- [x] **T4 迁数据**：只迁确认的表（`pg_dump --data-only -t ...` / `COPY`），校验行数。
  - 结果见 `docs/migration/t4_data.md`：10 张运营表（config、config2、websides、data_center、resource、contribute、短剧源/解析器、阅读源/媒体源）共 57 行导入，逐行内容 md5 与旧库一致，序列同步，公网匿名读取符合 RLS。
  - ⚠️ `config` 的官网、下载链接、**VIP 收款码**，`config2` 直播源，`contribute`，以及 5 个托管在旧服务器 `38.76.202.248:8200–8204` 的 `resource` 仍指向旧项目，上线前需用户提供新值后修改。
  - 决定：`custom_vod_resource`、`custom_live_resource` 为旧用户私有源，新库无对应用户，导入后无人可见，不迁（用户 2026-10-22 确认，新库保留空表）。
- [x] **T5 认证配置**：新库 Auth 设置（邮件 OTP / SMTP、站点 URL、跳转白名单、注册开关）与旧库对齐或按新品牌重设。
  - 客户端认证方式：邮箱+密码注册/登录（`signUp` 兼容自动确认与邮件确认两种返回）、忘记密码走邮箱 6 位验证码（`signInWithOtp(shouldCreateUser: false)` + `verifyOTP(OtpType.email)`）、`updateUser` 改密码；未用手机号、OAuth、匿名登录。
  - 已完成（2026-10-22，用户确认方案）：`/www/supabase-project/.env` 备份为 `.env.bak-20261022112335` 后修改 `API_EXTERNAL_URL=https://supabase.zhenhewenyin.top/auth/v1`（该 compose 版本的新约定，JWT issuer 同步）、`SUPABASE_PUBLIC_URL`/`SITE_URL=https://supabase.zhenhewenyin.top`（官网上线后改 SITE_URL）、`ENABLE_EMAIL_AUTOCONFIRM=true`（与旧项目一致）、`ENABLE_PHONE_SIGNUP=false`、`SMTP_SENDER_NAME=帧盒文音`；仅重建 auth/studio/storage/functions，11 个容器健康，`/auth/v1/settings` 显示 email 开、phone 关、mailer_autoconfirm 开。邮件模板与旧项目一样用 GoTrue 默认模板。
  - SMTP（2026-10-22）：用户自行在 `.env` 填写 QQ 邮箱 `smtp.qq.com:587`（凭据未经聊天）。在服务器用 Python `smtplib` STARTTLS 登录后直接退出（不发信）返回 `235 Authentication successful`；curl `-X NOOP` 方式会误报 `Login denied`，以后验证用 smtplib。随后仅重建 auth，容器健康、SMTP 配置已加载、日志无错误。
  - 未验证：真实发信与收信（需要一个账号触发验证码邮件），与注册/登录一起在 T12 冒烟验证；验证通过后勾选 T5。
- 验收：用 publishable key 以匿名和测试账号身份分别跑一遍客户端用到的查询（读 config/resource、写 favorite、调 `get_my_vip_access`），RLS 行为与旧库一致。

## 4. 阶段 3：客户端改名并切换后端（委派 Codex）

每个任务开始前 Claude 先写好验收脚本/测试并提交；Codex 不得改 `tests/`、`test/` 中已有验收用例和 `docs/`。

- [x] **T6 验收脚本**（Claude）：`scripts/check_fork_identity.sh`，检查：
  - 除允许名单（`docs/`、`openspec/` 历史、`third_party` 内部插件名）外，代码与平台工程中不再出现 `danbo`、`com.danbo`、`38.76.202.248`、`z234009184`；
  - `pubspec.yaml` `name: zhenhe`；Android/iOS/macOS/Windows/Linux 显示名为「帧盒文音」，标识为 `com.zhenhe.app`。
  - 结果：按分类运行，`scripts/check_fork_identity.sh <分类...>`，`-v` 打印全部命中。分类对应：`package`→T7、`platform`→T8、`backend`→T9（含旧 anon key 指纹、友盟移除）、`branding`→T10、`scripts`→T11、`residual`→全仓收尾。二进制名统一为 `zhenhe`，显示名「帧盒文音」。改名前基线 37 项全部失败；已在临时 worktree 模拟 T7 改名验证 `package` 可通过。
  - 范围补充：T7 允许对 `test/`、`integration_test/` 做 `package:danbo/` → `package:zhenhe/` 的机械替换；T8 允许同步修改测试里的平台通道名（如 `danbo/pip`），除此之外仍不得改测试断言。
  - `residual` 还会命中无任务归属的根目录残留（`README.md`、`AGENTS.md`、`.cursor/rules/danbo-rules.mdc`、`.vscode/launch.json`、`.codex/environments/environment.toml`、`analysis_output.txt`、`build-all.yml`、`danbo-v0.9.3-wechat-cover.png`、`android/app/build.gradle.kts.bak`），`AGENTS.md` 由 T0 处理，其余并入 T11 收尾。
- [x] **T7 Dart 包改名**（`gpt-6-luna` / `low`）：`pubspec.yaml` 改 `name: zhenhe`、`description`；全仓 `package:danbo/` → `package:zhenhe/`（约 480 个文件，纯机械替换）；`fvm flutter pub get`。
  - 自检：`fvm flutter analyze --no-fatal-infos --no-fatal-warnings` 0 error；`fvm flutter test --reporter compact` 与改名前结果一致。
  - 委派边界：只改 `pubspec.yaml` 的 `name`/`description`（`description: "帧盒文音：跨平台影音应用。"`）和 `*.dart` 中的 `package:danbo/`（`lib/` 151、`test/` 188、`integration_test/` 5、`scripts/` 5 个文件，共 1125 处）；不改 import 顺序和其他代码；不碰 `third_party/`、`docs/`、`openspec/`、`README.md`、`analysis_output.txt`、`scripts/check_fork_identity.sh`；不执行 `pub upgrade`/格式化全仓。
  - 验收：`scripts/check_fork_identity.sh package` 通过；analyze 的 error 数不高于改名前且无新增诊断类型；全量测试通过/失败数与改名前一致；`git diff --stat` 只含上述文件。
  - 前置：本仓库 Fork 后从未执行过 `pub get`，2026-10-22 已执行 `fvm flutter pub get`（未改动跟踪文件）后重新记录基线。
  - 结果（2026-10-22，Codex `gpt-6-luna`/`low`，未打回）：改动 349 个 Dart 文件 + `pubspec.yaml`，1111 行全部为 `package:danbo/`→`package:zhenhe/` 纯替换，残留 0；`check_fork_identity.sh package` 通过。analyze 前后均 356 项（error 2 均为 `third_party/umeng_common_sdk_compat/example` 原有、warning 9、info 345），逐条比对仅 6 条 `library_prefixes` 列号 +1（包名长 1 字符）；全量测试前后均 +1025 ~1 -1，唯一失败为原有的 `test/app/modules/shortplay/shortplay_share_view_test.dart`「窄屏大字体识别页可滚动且不溢出」。
- [x] **T8 平台标识改名**（`gpt-6.1-sol` / `medium`）：
  - Android：`namespace`/`applicationId`、Kotlin 包目录、`AndroidManifest` label、自定义 scheme。
  - iOS：`AppIdentity.xcconfig` + `BundleIds/`、`DANBO_*` 变量改为 `ZHENHE_*`、App Group、Widget 扩展 ID、`CFBundleDisplayName`、URL Scheme `danbo` → `zhenhe`、`ExportOptions.plist`。
  - macOS：Bundle ID、`PRODUCT_NAME`、entitlements 中的 group。
  - Windows/Linux：`CMakeLists.txt` 二进制名、`packaging/windows/setup.iss`、workflows 产物名、`web/manifest.json`。
  - 插件 `third_party/danbo_shortplay_native` 是否改名：建议本任务**不改**（只是内部插件名，改名牵涉原生类前缀和 pubspec 路径），后续需要再单独做。
  - 自检：T6 脚本通过；`fvm flutter build ios --debug --no-codesign`、`fvm flutter build macos --debug`、`fvm flutter build apk --debug` 通过。
  - **精确规格（2026-10-22 定稿）**：统一取值——应用 ID `com.zhenhe.app`；二进制/产物名 `zhenhe`；显示名「帧盒文音」；iOS App Group `group.com.zhenhe.app.shortplay`；Widget ID `com.zhenhe.app.ShortplayResumeWidget`；续播 URL Scheme `com.zhenhe.app.shortplay`；测试 target ID `com.zhenhe.app.RunnerTests`。
    - Android：`build.gradle.kts` 的 namespace/applicationId；`src/main/kotlin|java` 与 `src/test/java` 的 `com/danbo/danbo` 目录移到 `com/zhenhe/app` 并改 `package`；`com.danbo.danbo.*` Action 字符串改 `com.zhenhe.app.*`；main/debug/profile 三个 Manifest 的 `android:label`；`android/scripts/test-shortplay-resume-card.sh` 路径与类名；删除跟踪的 `android/app/build.gradle.kts.bak`。**不动签名配置**（`key.jks` 由 T11 处理）。
    - iOS：`BundleIds/` 只保留一个 `com.zhenhe.app.xcconfig`（`ZHENHE_APP_BUNDLE_IDENTIFIER`、`ZHENHE_RESUME_URL_SCHEME`），删除 4 个旧变体并同步 `project.pbxproj` 文件引用；`AppIdentity.xcconfig` 与全部 `DANBO_*` → `ZHENHE_*`；Info.plist 键 `DanboResume*` → `ZhenheResume*`（Runner、Widget 两份 Info.plist 与 Swift 读取处同步）；`CFBundleName`、`CFBundleDisplayName`、`INFOPLIST_KEY_CFBundleDisplayName` →「帧盒文音」；RunnerTests ID；`DanboBrand` 图片集改名 `ZhenheBrand`（只改名不换图）；`ExportOptions.plist` 的 provisioningProfiles 键改 `com.zhenhe.app`，**teamID 与 method 不动**；`ResumeCardTests/`（`check_build.py`、`main.swift`、README）改为单一变体与新 Scheme。
    - macOS：`AppInfo.xcconfig` 的 `PRODUCT_NAME = zhenhe`、`PRODUCT_BUNDLE_IDENTIFIER = com.zhenhe.app`；`project.pbxproj` 里的 `danbo.app`、`TEST_HOST`、Bundle ID 字面量与 `INFOPLIST_KEY_CFBundleDisplayName`；`Runner.xcscheme` 的 BuildableName；`MainMenu.xib` 的 `customModule="zhenhe"`。
    - Windows：`CMakeLists.txt` 的 `project(zhenhe)`、`BINARY_NAME`；`Runner.rc` 的 FileDescription/ProductName「帧盒文音」、InternalName `zhenhe`、OriginalFilename `zhenhe.exe`；`main.cpp` 窗口标题用 `L"帧盒文音"`（工程未开 `/utf-8`）；`packaging/windows/setup.iss` 存为 UTF-8 BOM，AppName/DefaultDirName/快捷方式「帧盒文音」、`zhenhe.exe`、`OutputBaseFilename=Zhenhe_Setup`，删除指向 `yourusername/danbo` 的三个 URL 行（仓库地址待定）。
    - Linux / Web / CI：`linux/CMakeLists.txt` 的 `BINARY_NAME`、`APPLICATION_ID`；`my_application.cc` 两处标题；`web/manifest.json` name/short_name、`web/index.html` 标题；workflows 产物名 `zhenhe_linux_x64`、`installer/Zhenhe_Setup.exe`。
    - Dart：平台通道 `danbo/pip`、`danbo/cast_relay`、`danbo/shortplay_resume_card` 改 `zhenhe/*`（原生侧同步，含 `danbo.shortplay.resume.click` 通知名）；文件名前缀 `Danbo_` → `Zhenhe_`、图片目录 `Danbo/Images` → `Zhenhe/Images`、截图目录 `Danbo` → `Zhenhe`；`danbo-ad-blocker`、`danbo_qr_login` 改 `zhenhe-*`/`zhenhe_*`；测试中的通道名、断言期望与临时目录前缀同步（含 `test/native/*.py`）。
    - **保持不变**：内部插件 `danbo_shortplay_native` 的通道 `danbo/shortplay_*` 与 `danbo-prewarm-` 前缀（插件原生侧约定，检查脚本已放行）；用户可见中文品牌文案（T10）；`main.dart` 标题等 `Danbo` 英文文案与注释（T10/T11）；签名、Team ID、权限声明、最低系统版本。
  - 验收：`scripts/check_fork_identity.sh package platform` 全部通过；`fvm flutter test --no-pub` 与 T7 结果一致（+1025 ~1 -1）；`bash android/scripts/test-shortplay-resume-card.sh`、`ios/ResumeCardTests` README 中的两条检查通过；`fvm flutter build apk --debug`、`fvm flutter build ios --debug --no-codesign`、`fvm flutter build macos --debug` 通过，并核对产物的包名/Bundle ID/显示名；Windows/Linux 本机无法构建，关联远程后看 workflow。
  - 结果（2026-10-22，Codex `gpt-6.1-sol`/`medium`，未打回）：73 个文件变更（各平台工程、`lib/`、`test/`、`packaging/`、`.github/`），未越界改动 `third_party/`、`docs/`、签名与 Team ID。Codex 沙箱无法构建，构建由 Claude 完成：`check_fork_identity.sh package platform` 28 项通过；全量测试 +1025 ~1 -1（与基线一致）；Android 续播卡片 39 项、iOS 续播协议测试、`ios/ResumeCardTests/check_build.py --app` 通过；apk/iOS no-codesign/macOS Debug 均构建成功。产物核对：Android `com.zhenhe.app.debug`（原有 debug 后缀）、标签「帧盒文音」；iOS `com.zhenhe.app`「帧盒文音」，Widget `com.zhenhe.app.ShortplayResumeWidget`；macOS `com.zhenhe.app` `zhenhe.app`。
  - Claude 补充：macOS `Info.plist` 原本没有 `CFBundleDisplayName`（旧项目 Dock 显示 `danbo`），补为「帧盒文音」后重建确认；修正 `check_fork_identity.sh` 把“已删除未暂存”的文件算入的问题。
  - 遗留：Windows/Linux 未构建（等关联远程看 workflow）；`ios/ExportOptions.plist` 的 `teamID` 仍为旧团队 `C7LBEA692G`、`method` 为 app-store，签名环境待用户决定；Widget 品牌图仍是旧图（T10 换）。
- [x] **T9 后端与外部服务切换**（`gpt-6-astra` / `medium`）：
  - Claude 已完成（2026-10-27）：`AppConstants.supabaseUrl` 改为 `https://supabase.zhenhewenyin.top/`，`supabaseAnonKey` 换为新服务器 `ANON_KEY`（legacy JWT，role=anon，与 T3 公网验证所用一致）；`check_fork_identity.sh backend` 新增旧品牌外部地址、`profiles_public`、不写密码三项检查。
  - **委派规格**：
    - 移除友盟：`pubspec.yaml` 删 `umeng_common_sdk`；`git rm -r third_party/umeng_common_sdk_compat`；`lib/app_session.dart` 删 import、`initUmeng()` 及调用、`onProfileSignOff()` 调用；`AppConstants` 删 `umeng*` 常量；`android/app/build.gradle.kts` 删 `com.umeng.umsdk` 依赖、`android/build.gradle.kts` 删对应 `force`、`proguard-rules.pro` 删 umeng 规则；执行 `fvm flutter pub get`。`ios/Podfile.lock` 由 Claude 构建时重新生成。
    - 旧地址集中为常量并置空（用户未给新值，采用推荐方案）：`AppConstants.defaultWebsite = ''`，4 处 `?? 'https://z234009184.github.io'` 改用该常量；新增 `AppConstants.sponsorUrl = ''`（替换 `afdian.com/a/danbo`）、`AppConstants.defaultLiveM3uUrl = ''`（替换 `getLiveM3uUrl()` 中的旧直播源）。外链入口遇到空地址时 `ToastUtil.show('暂未开放')` 不跳转；`getLiveM3uUrl()` 在 config2 无值且默认为空时返回空串，调用方须按“无直播源”处理而不是请求空 URL。`upgrade_manager.dart` 的 `debugTestUpdate()`（仅 Debug）中旧下载链接改为空串、`websiteUrl` 用 `AppConstants.defaultWebsite`。默认头像 seed `danbo_default` 改 `zhenhe_default`。
    - 配合新库 RLS（T2）：`message_controller.dart` 用户列表改查 `profiles_public`；`data_center_controller.dart` 用户数改统计 `profiles_public`；`updateProfileAccount()` 的 upsert 去掉 `password`（保留 `id`、`email`）。
    - 不做：用户可见中文品牌文案（T10）；扫码登录本地明文密码（另行评估）；数据库 `config` 中的旧值（等用户提供新值）。
  - 验收：`scripts/check_fork_identity.sh package platform backend` 全部通过；analyze 的 error 从 2 降为 0（两处 umeng example 随目录删除），且无新增 warning/info；全量测试除原有失败外全部通过（umeng 测试随目录删除）；为空地址提示、空直播源分支补单元测试；`fvm flutter build apk --debug`、`ios --debug --no-codesign`、`macos --debug` 通过；启动 App 确认请求只打到 `supabase.zhenhewenyin.top`（T12 冒烟再全面验证）。
  - 结果（2026-10-27，Codex `gpt-6-astra`/`medium`，未打回）：153 个文件（删除 `third_party/umeng_common_sdk_compat` 137 个文件，`lib/` 11、`android/` 3、`pubspec.*`，新增 `test/app/backend/external_services_test.dart` 8 个用例）。Claude 验收：`check_fork_identity.sh package platform backend` 36 项通过；analyze 0 error / 9 warning / 342 info（error 2 与 info 3 随 umeng example 删除，改动文件中仅原有类型诊断）；全量测试 +1033 ~1 -1（新增 8 个通过，唯一失败仍为原有用例）；apk/iOS/macOS Debug 构建通过，构建时 `ios/Podfile.lock` 自动移除 UMCommon/UMDevice/umeng_common_sdk；三端产物 kernel 中旧 IP 0 处、新域名存在、无友盟代码（仅 intl 加泰罗尼亚语 “diumenge” 误命中）。
  - 遗留：Codex 把新 import 放在 `dart:` 之前、并格式化了改动文件的其余部分（允许范围内）；真实请求只打到新服务器需在 T12 运行 App 抓日志确认。
- [x] **T10 文案与图标**：用户可见的「蛋播/danbo」文案改为「帧盒文音」；App 图标、启动图使用用户提供的新图标（2026-10-27 放入仓库根目录的 `ChatGPT 图像 2026年10月27日 19_09_18.png`，1254×1254，与 `assets/images/zhenhe_app_icon_concept_1024.png` 同一设计）。拆为两个独立任务：
  - **T10a 文案与品牌残留**（`gpt-6.1-terra` / `low`）：
    - 「蛋播」「蛋蛋不语」「蛋蛋通知」统一改为「帧盒文音」（含关于页、用户协议/隐私政策正文、分享文案、VIP 页、工具箱、音乐模式入口、通知渠道名、iOS 续播小组件三处文字、macOS 相机权限说明）；`© 2024 蛋蛋不语` 改为 `© 2026 帧盒文音`。
    - 公众号（帧盒文音暂无公众号）：「联系开发者」入口点击改为 `ToastUtil.show('暂未开放')`，副标题改「暂未开放」，不再复制名称或拉起微信；通知弹窗去掉「蛋蛋不语公众号」链接特判（普通链接照常打开），空通知文案改为「暂无新通知」；致谢页去掉「详情请关注公众号…」一句；VIP 付款弹窗删除「客服：搜索公众号…」一行。
    - 英文与标识：`main.dart` 应用标题 `帧盒文音`；`Danbo Music`/`DANBO MUSIC`/`DANBO READING`/`DANBO` 改为 `Zhenhe Music`/`ZHENHE MUSIC`/`ZHENHE READING`/`ZHENHE`；`onTapDanboWeb` 改名 `onTapOfficialWeb`；注释中的 Danbo 改「帧盒文音」；`__danboAdBlockerInstalled` 改 `__zhenheAdBlockerInstalled`；临时文件 `danbo_vip_qrcode.png`、`danbo_update` 改 `zhenhe_*`；Android 通知渠道 ID `com.danbo.media.channel.playback` 改 `com.zhenhe.app.media.channel.playback`；缓存目录 `danboCache` 改 `zhenheCache`，`cache_util.dart` 两处与 `http_manager.dart` 改用 `AppConstants.cachePath`。
    - 删除 `request_interceptor.dart` 中判断旧 MemFireDB 域名的死分支（Supabase 不经过该 Dio）。
    - 不做：图标/logo/启动图（T10b）；蛋形 loading 动画 `assets/other/egg_loading.json` 与 `Icons.egg_rounded`（随 T10b 处理）；内部插件 `danbo_shortplay_native` 相关标识。
    - 验收：`scripts/check_fork_identity.sh branding backend` 中除「不再引用旧品牌蛋形 logo」外全部通过，`package platform` 保持通过；analyze 无新增诊断；全量测试除原有失败外通过（`vip_admin_controller_test` 输入样例中的旧品牌名可同步改为帧盒文音）。
    - 结果（2026-10-27，Codex `gpt-6.1-terra`/`low`，未打回）：37 个文件（`lib/` 32、iOS 小组件、macOS Info.plist、3 个测试只改期望文案、1 个 T9 测试跟随方法改名）；另删除数据中心页「公众号粉丝数」一行（旧公众号数据）。Claude 验收：身份检查 42 项中仅 T10b 的蛋形 logo 一项未通过；analyze 0 error / 9 warning / 342 info；全量测试 +1033 ~1 -1（与基线一致）。首轮全量测试另有 `test/app/services/casting/cast_service_test.dart`「Android 首选无设备时先释放再启动 Dart Provider」失败，单独连跑 5 次均通过、本次未改投屏代码，再跑全量恢复基线，判定为并发下的不稳定用例（记入遗留）。
  - **T10b 图标与 logo**（`gpt-6.1-terra` / `high`）：
    - 原图：根目录 `ChatGPT 图像 2026年10月27日 19_09_18.png`（1254×1254、不透明）`git mv`/移动为 `assets/branding/zhenhe_app_icon_source.png`；`assets/images/zhenhe_app_icon_concept_1024.png` 移为 `assets/branding/zhenhe_app_icon_concept_1024.png`（`assets/branding/` 不在 pubspec assets 中，不打进包）。
    - 新增可重复执行的 `scripts/generate_brand_assets.sh`（只用 macOS 自带 `sips`；圆角透明版用 `swift` 脚本或同等系统工具生成，不新增 pub/pip 依赖），以源图生成两种母版：**满版不透明**（图标）与**圆角透明**（圆角半径约 22%，用于 logo/启动图/小组件）。以后换正式素材只需替换源图再运行脚本。
    - 产物：Android `mipmap-*/appicon.png`（48/72/96/144/192，满版）与 `mipmap-*/launch.png`（200/250/300/450/600，圆角透明，启动背景保持黑色）；iOS `AppIcon.appiconset/AppIcon.png` 1024 满版**不透明**；iOS 启动图 imageset `logo_egg` 改名 `app_logo`（圆角透明，`LaunchScreen.storyboard` 两处引用同步）；续播小组件 `ZhenheBrand` 20/40/60（圆角透明）；macOS `AppIcon.appiconset` 按其 Contents.json 全部尺寸（圆角透明）；Windows `windows/runner/resources/app_icon.ico`（`sips -s format ico`，至少 256）；Web `icons/Icon-192/512`（圆角透明）、`Icon-maskable-192/512`（满版）、`favicon.png`（32，圆角透明）。
    - Flutter：新增 `assets/images/app_logo.png`（512，圆角透明），9 处 `assets/images/logo_egg.png` 改为它并删除 `logo_egg.png`；关于页、设置页的 `Icons.egg_rounded` 改为显示 `app_logo.png`（保持原尺寸与布局）；删除 `LoadingEggWidget` 与 `assets/other/egg_loading.json`，调用处改用现有 `LoadingCircleWidget`。
    - 不做：Linux 图标（工程未配置）；更改主题色、页面布局；Android adaptive icon（阶段 4 设计时再做）。
    - 验收：`scripts/check_fork_identity.sh` 全部分类中，除 `scripts`、`residual` 外全部通过（含「图标已全部替换」「iOS AppIcon 1024 不透明」）；脚本可重复运行且第二次运行不产生 diff；全量测试除原有失败外通过；apk/iOS/macOS Debug 构建通过；Claude 人工查看各尺寸产物。
    - 结果（2026-10-27，Codex `gpt-6.1-terra`/`high`，未打回）：新增 `scripts/generate_brand_assets.sh`（90 行，sips + swift/CoreGraphics，圆角 22%）与 `assets/branding/` 两张原图；重新生成 Android/iOS/macOS/Windows/Web 全部图标、iOS 启动图 `app_logo` 与小组件品牌图、`assets/images/app_logo.png`（512，388 KB）；9 处 `logo_egg` 与 2 处 `Icons.egg_rounded` 改为新 logo，删除 `logo_egg.png`、`egg_loading.json`、未被引用的 `LoadingEggWidget` 与 Flutter 默认 1×1 `LaunchImage.imageset`（无引用）。Claude 验收：身份检查 45 项通过（37 个图片文件均非旧图，iOS AppIcon 1024 不透明）；再连续运行生成脚本两次所有文件逐字节不变；analyze 0/9/342；全量测试 +1033 ~1 -1；apk/iOS/macOS Debug 构建通过，APK 标签「帧盒文音」且无 egg 资源；查看圆角 logo 与 iOS 编译后图标均为新设计。
    - 遗留：未在真机/模拟器上看启动屏与页面效果（T12）；Android 未做 adaptive icon、Linux 无图标（阶段 4）。
- [x] **T11 打包脚本、签名与残留清理**（`gpt-6.1-terra` / `xhigh`）：
  - Claude 已完成（2026-10-30）：`docs/android_signing.md`（keystore 生成、`key.properties` 填写与备份说明）；`AGENTS.md` §13 改为 `build-zhenhe.sh`、`~/Downloads/帧盒文音安装包/`，删去 `build-all.yml` 条目并新增签名约定；旧 VIP SQL 脚本 `scripts/vip_*.sql` 归档到 `docs/migration/legacy_migrations/`；检查脚本 residual 放行 AGENTS.md（需写明旧服务器边界），新增「build.gradle.kts 无写死签名密码」「有 key.properties.example 且 key.properties 被忽略」。
  - **委派规格**：
    - 签名：`android/app/build.gradle.kts` 改为从 `rootProject.file("key.properties")`（即 `android/key.properties`）读取 `storeFile`/`storePassword`/`keyAlias`/`keyPassword`，删除写死的旧密码与注释掉的 debug 签名块；缺少该文件时 Debug 构建不受影响，Release 构建（任何 `*Release` 任务）失败并给出中文提示「缺少 android/key.properties，见 docs/android_signing.md」。新增不含密钥的 `android/key.properties.example`（`storeFile=/绝对路径/zhenhe-release.jks`、`storePassword=`、`keyAlias=zhenhe`、`keyPassword=`），确认它不被忽略而 `key.properties` 被忽略。
    - 打包脚本：`git mv` `scripts/build-danbo.sh`→`build-zhenhe.sh`、`scripts/build_danbo.py`→`build_zhenhe.py`、`scripts/tests/test_build_danbo.py`→`test_build_zhenhe.py`；内容中的 danbo/Danbo 改为 zhenhe/帧盒文音：输出目录 `~/Downloads/帧盒文音安装包/`、产物名 `zhenhe_*`、远程产物 `Zhenhe_Setup.exe` 与 `zhenhe_linux_x64.tar.gz`（与 workflows 一致）、Linux 包内 `bundle/zhenhe`、临时目录前缀、构建计数文件名；同步 `scripts/README.md`。保持脚本原有安全行为（只记录签名文件摘要、不读取内容）。测试只允许同步名称期望，不得删减用例。
    - 残留清理：删除 `analysis_output.txt`、`danbo-v0.9.3-wechat-cover.png`、`build-all.yml`（非活跃 CI）；`.cursor/rules/danbo-rules.mdc` 改名 `zhenhe-rules.mdc` 并替换项目名；`.vscode/launch.json` 配置名改为 zhenhe/帧盒文音；`README.md` 中的项目名、命令与链接改为帧盒文音/zhenhe（旧仓库或旧服务器链接删除）；`scripts/probe_reading_source.dart`、`scripts/validate_reading_media_source.dart` 临时目录前缀改 zhenhe；`test/app/services/reading/reading_source_test.dart` 示例 UA `Danbo` 改 `Zhenhe`。
    - 不做：生成真实 keystore（由用户按文档本机生成）；运行正式打包脚本；改 `third_party/danbo_shortplay_native`。
  - 验收：`scripts/check_fork_identity.sh`（全部分类）通过；`python3 -m unittest discover -s scripts/tests` 通过；全量 Flutter 测试除原有失败外通过；无 `key.properties` 时 `fvm flutter build apk --debug` 成功、`--release` 以中文提示失败；Claude 用临时测试 keystore（仅会话临时目录，不入库）构建 release 并用 `apksigner verify --print-certs` 确认使用该证书，验证后删除临时文件。
  - 结果（2026-10-30，Codex `gpt-6.1-terra`/`xhigh`，未打回）：`build.gradle.kts` 改为读取 `android/key.properties` 并删除旧签名密码，新增 `android/key.properties.example`；三个打包脚本/测试改名为 zhenhe 并替换内容；删除 `analysis_output.txt`、旧封面图、`build-all.yml`；`.cursor`、`.vscode`、`README.md`、两个 reading 脚本与 1 个测试示例 UA 改名。Codex 沙箱不能写 `.git` 与构建，改名在提交时由 git 识别。Claude 验收：`check_fork_identity.sh` 全部 51 项通过（6 个分类全部通过）；`python3 -m unittest discover -s scripts/tests` 40 项通过；全量 Flutter 测试 +1033 ~1 -1；无 `key.properties` 时 debug APK 构建成功、release 以「缺少 android/key.properties，见 docs/android_signing.md」失败；用会话临时目录的测试 keystore（随机密码，不入库）构建 release，`apksigner` 证书 SHA-256 与测试证书一致，随后删除测试 keystore、`key.properties` 与测试签名 APK。
  - 待用户：按 `docs/android_signing.md` 在本机生成正式 keystore 并填写 `android/key.properties`。
- [x] **T12 跑通验证**（Claude）：
  - iOS 27.0 模拟器、macOS、Android 模拟器分别 `fvm flutter run`；
  - 冒烟：启动 → 拉取 config → 首页资源 → 搜索/播放 → 注册/登录 → 收藏增删 → VIP 判定 → 短剧播放 → 退出登录；
  - 确认网络请求只打到新服务器（抓日志检查域名/IP）。
  - Windows/Linux 本机无法验证，关联远程后看 GitHub workflow。
  - 进展（2026-11-01）：
    - iOS 27.0 模拟器（iPhone 18 Pro）首次运行链接失败 `Library 'shortplay_crypto' not found`：`ShortplayCrypto.xcframework` 模拟器切片只有 arm64，模拟器同时构建 x86_64 时 CocoaPods 找不到切片（danbo 遗留，T8 只做了真机构建故未发现）。`ios/Podfile` 的 `post_install` 对 Pods 排除模拟器 x86_64 后 `flutter run` 通过；`flutter build ios --simulator`（ONLY_ACTIVE_ARCH=NO）仍会失败，冒烟不依赖，暂不处理。
    - iOS（用户操作，服务器日志佐证）：注册 `/auth/v1/signup` 200、profiles 建档、读 config/config2/resource/观看进度/收藏、`get_my_vip_access`、收藏新增（POST/PATCH favorite）、登出 `/auth/v1/logout` 204、再次登录 `/auth/v1/token` 200、忘记密码 `/auth/v1/otp` 200（GoTrue 已交给 SMTP，收件未确认）；短剧可播放（用户确认）。取消收藏未操作。
    - macOS Debug 运行正常，登录态下加载 16 个资源源；Android（新建 AVD `Zhenhe_Phone_API_36`，原 `Medium_Phone_API_36` 目录丢失）运行到登录页正常。
    - 请求去向：服务器 Kong 日志中业务请求全部到达新服务器；客户端日志中其余域名均为 `resource` 表配置的第三方资源/解析接口；旧标识仅命中内部插件名 `danbo_shortplay_native`（允许）。
    - 收尾（2026-11-01）：用户决定跳过 Android 登录后流程，T12 按上述证据收尾；未验证项：取消收藏（DELETE favorite）、Android/macOS 账号链路、验证码邮件实际到达收件箱（用户按已收到处理，T5 一并勾选）。
    - 顺带发现：`supabaseUrl` 末尾带 `/`，请求路径为 `//rest/v1/...`，服务端正常返回，暂不改。

## 5. 阶段 4：UI 重做（规范 `docs/design/zhenhe_design.md`，2026-11-01 用户确认）

规范定稿：沉浸影院风格、一套品牌色 + 浅色/深色/跟随系统、五个一级入口（影视、短剧、直播、文音、我的）、全平台自绘、七个批次。每批流程：Claude 写验收测试并提交 → 委派 Codex（一次一个任务）→ Claude 验收 → 用户设备验收 → 下一批。

### 批次 1：设计令牌与基础组件

**目标**：落地令牌与 `Zh` 组件，全 App 统一换色；页面结构与导航不动（导航在批次 2）。

**全局约束**（每个任务都适用）：
- 令牌值、对比度规则、字号、间距、圆角、动效时长以规范 §2 为准，不得自行改值；需要改值时停下来报告。
- 新文件：令牌在 `lib/app/design/tokens/`，组件在 `lib/app/design/components/`，一个组件一个文件，统一前缀 `Zh`；组件只读令牌，不写字面色值。
- 不新增依赖；不改 `liquid_glass_widgets` / `adaptive_platform_ui` 的现有用法（批次 2、7 再处理）。
- 不得改 `test/` 下 Claude 已写的验收测试与 `docs/`；只格式化本任务涉及的 Dart 文件。
- 用户可见文案用简体中文。

**风险关注**（测试已覆盖）：老用户的 `selected_brightness` 必须保留明暗选择；`selected_theme` 只读不删；跟随系统时系统切换明暗要即时生效；组件禁用态不得触发回调；海报标题在窄屏 + 最大字体缩放下不溢出。

- [x] **T13 设计令牌**（`gpt-6-astra` / `medium`）
  - 结果（2026-11-02，未打回）：新增 `zh_colors.dart`、`zh_typography.dart`、`zh_metrics.dart`，`theme.dart` 注册 `extensions`；13 项验收测试通过，目标文件 analyze 仅原有 `year2023` 弃用提示，全量测试仅已知失败 `shortplay_share_view_test`。纯 Dart 改动，未做平台构建。
  - 发现：`AppTheme.theme()` 仍设置 `fontFamily: 'HarmonyOS_Sans'`（打包字体），与规范 §2.2「使用系统字体」不一致，待用户决定后在后续批次处理。
  - 新建 `zh_colors.dart`：`class ZhColors extends ThemeExtension<ZhColors>`，字段 `bg, surface, elevated, brand, onBrand, textPrimary, textSecondary, textTertiary, divider, success, warning, error, scrim`（均为 `Color`），`static const ZhColors dark`、`static const ZhColors light`（值取规范 §2.1；`divider` 深色 `Color(0x14FFFFFF)`、浅色 `Color(0x14000000)`；`scrim` 深色 `Color(0x99000000)`、浅色 `Color(0x66000000)`），`static ZhColors of(BuildContext)`（取不到扩展时按 `Theme.of(context).brightness` 回落 dark/light），实现 `copyWith`、`lerp`。
  - 新建 `zh_typography.dart`：`class ZhTypography`，`static TextStyle display/title/headline/body/callout/caption(ZhColors c)`，字号 28/20/17/15/13/12，`display/title/headline` 用 `FontWeight.w600` 行高 1.3，其余 `w400` 行高 1.5，颜色 `textPrimary`（`callout`、`caption` 用 `textSecondary`）。
  - 新建 `zh_metrics.dart`：`abstract final class ZhSpace { xs=4, sm=8, md=12, lg=16, xl=24, xxl=32, pagePhone=16, pageWide=24 }`，`ZhRadius { poster=8, card=12, sheet=16 }`，`ZhSize { minTap=44, button=48, input=48, navBar=64, formMaxWidth=480, contentMaxWidth=1200 }`，`ZhMotion { fast=150ms, normal=250ms, curve=Curves.easeOut }`，`ZhBlur { sigma=20, overlayOpacity=0.8 }`。
  - `AppTheme.theme()` 注册 `extensions: [当前明暗对应的 ZhColors]`。
  - 验收测试（Claude 先写）：`test/app/design/tokens/zh_tokens_test.dart`
    - `dark/light 色值与规范一致`：逐字段断言规范表中的十六进制值。
    - `对比度满足规范`：用 WCAG 相对亮度公式断言 §2.1 的全部对比度规则（深浅各一遍）。
    - `lerp 两端与中点`：`lerp(other, 0)==this`、`lerp(other, 1)==other`。
    - `of 在无扩展时按亮度回落`。
    - `字号与字重`：六级字号、字重、行高逐一断言。

- [x] **T14 主题精简与外观迁移**（`gpt-6-astra` / `medium`；依赖 T13）
  - 结果（2026-11-02，未打回）：改 `theme_manager.dart`、`app_color_scheme.dart`、`setting_view.dart`（外观三选一）、`account_security_view.dart`、`player_controller.dart`；12 项验收测试通过；全仓 analyze 0 error；全量测试仅已知失败。`app_appearance_scope_test` 中 3 处系统导航栏旧色值断言由 Claude 改为断言 `ZhColors.bg`（取值逻辑未变，背景色随令牌更新）。纯 Dart 改动，未做平台构建。
  - `lib/app/design/theme/theme_manager.dart`：删除 `AppThemeMode` 与 `currentTheme`、`switchTheme`、`getThemeName`；新增 `enum AppAppearance { system, light, dark }`、`static final Rx<AppAppearance> currentAppearance`、`static void setAppearance(AppAppearance)`（写入新键 `appearance_mode`，值为枚举名）、`static String getAppearanceName(AppAppearance)`（跟随系统 / 浅色 / 深色）。`currentBrightness` 保留为「生效亮度」：`system` 时取 `WidgetsBinding.instance.platformDispatcher.platformBrightness`，并通过注册一次的 `WidgetsBindingObserver.didChangePlatformBrightness` 即时更新（不得覆盖 `onPlatformBrightnessChanged`，框架已占用）。`init()` 每次调用都按存储重新决定外观；无法识别的存储值回落为 `dark`。`switchBrightness` 删除，调用方改用 `setAppearance`。
  - 初始化迁移：`appearance_mode` 存在则用之；否则读旧键 `selected_brightness`（`dark`/`light` → 对应外观），并写入新键；两者都没有时默认 `dark`。旧键 `selected_theme`、`selected_brightness` 只读不删。
  - `AppColorScheme.getScheme(Brightness)` 改为从 `ZhColors` 映射：`primary=brand`、`secondary=brand`、`background=bg`、`cardBackground=surface`、`surface=elevated`、`textPrimary/Secondary/Tertiary`、`success/error/warning`、`divider`、`mask=scrim`。`AppColors` 公共 getter 不变。
  - `lib/main.dart` 的 `themeMode` 与 `AppAppearanceScope` 继续读 `currentBrightness`；`setting_view.dart` 的明暗开关与八色选择器替换为三选一外观选项（暂用现有列表样式，批次 7 再换 `Zh` 组件）；`account_security_view.dart` 改为观察 `currentBrightness`；删除 `player_controller.dart:987` 的注释残留。
  - 验收测试（Claude 先写）：`test/app/design/theme/theme_manager_test.dart`（GetStorage 独立临时目录，每例前后清理）
    - `新用户默认深色`、`旧键 light 迁移为浅色并写入新键`、`旧键 selected_theme 保留不删`、`setAppearance 持久化`、`跟随系统随平台亮度变化`（通过 `tester.platformDispatcher.platformBrightnessTestValue` 切换）、`AppColors 映射到 ZhColors`。
  - Claude 同步修改依赖旧主题的 6 个现有测试（`app_glass_ui_test`、`app_appearance_scope_test`、`reading_widgets_test`、`profile_hero_section_test`、`shortplay_cache_ui_theme_test`、`shortplay_catalog_view_test`）：遍历 `AppThemeMode.values` 改为遍历 `Brightness.values`，`currentTheme` 改为 `currentAppearance`。

- [x] **T15 操作类组件**（`gpt-6-astra` / `medium`；依赖 T13）
  - 结果（2026-11-02，未打回）：新增 5 个组件文件；36 项验收测试通过，`test/app/design` 70 项通过，全量测试仅已知失败。Claude 验收时把文字按钮透明背景的绕写改为 `Colors.transparent`，并把测试中弃用的 `containsSemantics` 换成 `isSemantics`。遗留：接口未含输入框、分段控件的禁用参数（规范未要求，需要时再加）。
  - `ZhButton({required String label, VoidCallback? onPressed, ZhButtonVariant variant = primary, bool loading = false, IconData? icon})`，`enum ZhButtonVariant { primary, secondary, text }`：高 48；`onPressed == null` 为禁用；`loading` 时显示进度且不响应点击。
  - `ZhIconButton({required IconData icon, required String tooltip, VoidCallback? onPressed, double size = 24})`：点击区 44×44，`tooltip` 同时作语义标签。
  - `ZhTextField({TextEditingController? controller, String? hint, IconData? prefixIcon, Widget? suffix, String? errorText, bool obscureText = false, TextInputType? keyboardType, ValueChanged<String>? onChanged, ValueChanged<String>? onSubmitted, FocusNode? focusNode})`：高 48，聚焦时 `brand` 描边，`errorText` 非空时 `error` 描边并显示文字。
  - `ZhSegmented<T>({required List<(T, String)> segments, required T selected, required ValueChanged<T> onChanged})`。
  - `ZhChip({required String label, bool selected = false, VoidCallback? onTap})`。
  - 文件：`zh_button.dart`、`zh_icon_button.dart`、`zh_text_field.dart`、`zh_segmented.dart`、`zh_chip.dart`（均在 `lib/app/design/components/`）。实现约定（测试依赖）：`ZhButton`、`ZhChip` 的背景由组件内第一个 `Material(color:)` 承载（文字按钮为透明）；文字颜色显式写在 `Text.style`；`ZhSegmented` 选中项文字 `onBrand`、未选中 `textSecondary`；`ZhTextField` 基于 `TextField`，`focusedBorder`/`errorBorder`/`focusedErrorBorder` 为 `OutlineInputBorder`；颜色一律经 `ZhColors.of(context)` 读取。
  - 验收测试：`test/app/design/components/zh_action_components_test.dart`，每个组件在深、浅两种 `ZhColors` 下渲染；断言：主按钮背景为 `brand`、禁用不触发回调、`loading` 不触发回调、`ZhIconButton` 尺寸 ≥ 44 且语义标签等于 `tooltip`、`ZhTextField` 聚焦描边为 `brand` 且错误态显示 `errorText`、`ZhSegmented` 点击未选中项回调对应值、`ZhChip` 选中态文字色为 `onBrand`、键盘 Tab 可聚焦按钮并按 Enter 触发。

- [x] **T16 内容类组件**（`gpt-6-astra` / `medium`；依赖 T13）
  - 结果（2026-11-02，未打回）：新增 7 个组件文件；34 项验收测试通过，`test/app/design` 104 项通过，全量测试仅已知失败。Claude 验收时把骨架闪烁周期从 250ms 放慢到约 1 秒，并删除 T14 测试中一条多余 import。
  - `ZhPosterCard({required String title, String? subtitle, String? imageUrl, double? progress, String? badge, ZhPosterAspect aspect = portrait, VoidCallback? onTap})`，`enum ZhPosterAspect { portrait, landscape }`（2:3 / 16:9），圆角 8，标题最多 2 行省略，`progress`（0–1）显示在图片底部，图片加载失败显示占位；图片用项目现有的 `CachedNetworkImageWidget`（`lib/app/common/` 下）。
  - `ZhSection({required String title, VoidCallback? onMore, required Widget child})`，`onMore` 非空时显示「更多」。
  - `ZhListTile({required String title, String? subtitle, IconData? leading, Widget? trailing, VoidCallback? onTap, bool destructive = false})`，`destructive` 标题用 `error`。
  - `ZhEmptyState({required String title, String? message, IconData icon = Icons.inbox_outlined, String? actionLabel, VoidCallback? onAction})`、`ZhLoading({String? message})`、`ZhSkeleton({double? width, required double height, double radius = ZhRadius.card})`（尊重减少动态效果：关闭闪烁动画）、`ZhErrorRetry({String message = '加载失败', required VoidCallback onRetry})`。
  - 文件：`zh_poster_card.dart`、`zh_section.dart`、`zh_list_tile.dart`、`zh_empty_state.dart`、`zh_loading.dart`、`zh_skeleton.dart`、`zh_error_retry.dart`。实现约定（测试依赖）：海报图片区用 `AspectRatio`（2/3 或 16/9）；无 `imageUrl`（null 或空串）时显示 `Icons.movie_outlined` 占位，否则用 `CachedNetworkImageWidget`；进度条用 `FractionallySizedBox(widthFactor: progress.clamp(0, 1))`，`progress` 为 null 时不渲染进度条；文字颜色显式写在 `Text.style`；`ZhEmptyState`、`ZhErrorRetry` 的按钮用 `ZhButton`，重试按钮文案「重试」；`ZhListTile` 最小高度 `ZhSize.minTap`；`ZhSkeleton` 默认循环闪烁动画，`MediaQuery.disableAnimations` 为 true 时静止。
  - 验收测试：`test/app/design/components/zh_content_components_test.dart`：海报 2:3 / 16:9 比例、`progress` 0.5 时进度条宽度为一半、长标题在 320 宽 + `textScaler 2.0` 下无溢出异常、无 `imageUrl` 显示占位、`ZhSection` 无 `onMore` 时无「更多」、`ZhErrorRetry` 点击重试回调、`ZhSkeleton` 在 `disableAnimations: true` 时无持续动画（`pumpAndSettle` 能结束）、深浅两模式均渲染。

- [x] **T17 框架与弹层组件**（`gpt-6-astra` / `medium`；依赖 T13、T15）
  - 结果（2026-11-02，未打回）：新增 `zh_navigation_bar.dart`、`zh_bottom_bar.dart`、`zh_side_rail.dart`、`zh_dialogs.dart`；20 项验收测试通过，`test/app/design` 124 项通过，全量测试仅已知失败。弹层函数按现有 `showIOS26Dialog` 约定改为显式传入 `context`（计划同步修正）。
  - `ZhNavigationBar({String? title, bool showBack = true, VoidCallback? onBack, List<Widget> actions = const [], ScrollController? scrollController})`：实现 `PreferredSizeWidget`，高 64；未滚动时背景透明，`scrollController.offset > 0` 时为 `bg` × `ZhBlur.overlayOpacity` + 模糊；返回按钮用 `ZhIconButton`，默认 `Get.back()`。
  - `ZhBottomBar({required List<ZhNavItem> items, required int currentIndex, required ValueChanged<int> onTap})` 与 `ZhSideRail({同上, bool extended = false})`，`class ZhNavItem { final String label; final IconData icon; final IconData selectedIcon; }`：选中项用 `selectedIcon` 与 `brand`，未选中 `textTertiary`；悬浮层样式。
  - `Future<bool> showZhConfirm({required BuildContext context, required String title, String? message, String confirmLabel = '确定', String cancelLabel = '取消', bool destructive = false})`、`Future<String?> showZhInput({required BuildContext context, required String title, String? initialValue, String? hint, String confirmLabel = '确定'})`（控制器在退出动画结束后释放）、`Future<T?> showZhSheet<T>({required BuildContext context, required Widget Function(BuildContext) builder, String? title})`、`void showZhToast(String message)`；弹层基于 `elevated` 与圆角 16，沿用 SmartDialog 位于最上层的约定。
  - 文件：`zh_navigation_bar.dart`、`zh_bottom_bar.dart`（含 `ZhNavItem`）、`zh_side_rail.dart`、`zh_dialogs.dart`（`showZhConfirm`/`showZhInput`/`showZhSheet`/`showZhToast`）。实现约定（测试依赖）：`ZhNavigationBar` 的背景由组件内第一个 `Material(color:)` 承载，未滚动为 `Colors.transparent`，滚动后为 `bg.withValues(alpha: ZhBlur.overlayOpacity)` 并套 `BackdropFilter`；底栏、侧栏的图标与文字颜色显式设置（选中 `brand`，未选中 `textTertiary`），选中项用 `selectedIcon`；侧栏 `extended == false` 时不渲染文字（用 tooltip）；弹窗、面板与现有 `showIOS26Dialog` 一样推到根导航，输入控制器在 `route.completed` 后释放；`showZhToast` 通过 `SmartDialog.showToast` 的 `builder` 渲染 `elevated` 圆角卡片。
  - 验收测试：`test/app/design/components/zh_frame_components_test.dart`：导航栏高 64、滚动后背景不透明度变化、底栏点击回调索引与选中色、侧栏 `extended` 显示文字、`showZhConfirm` 取消返回 false / 确定返回 true、`showZhInput` 返回输入值且关闭后无控制器已释放异常、`showZhToast` 显示文字。

**批次 1 收尾（Claude）**：全量测试、目标文件 analyze、三端 Debug 构建；iOS 27.0 与 Android 模拟器深浅两模式截图交用户验收；通过后进入批次 2 计划。

- 批次 1 验收（2026-11-02）：三端 Debug 构建通过；用户在 macOS 上手动检查深浅色与外观切换，确认没问题。

### 批次 2：导航框架

**目标**：五个一级入口（影视、短剧、直播、文音、我的），文音页与迷你播放条，新底栏与侧栏；页面标题栏外壳与通用弹窗改走 `Zh` 组件。

**已定决策**（2026-11-02 用户确认）：首页分类栏里基于短剧源的「短剧」入口（`Routes.SHORT_VIDEO`，`short_video` 模块）下线，只删入口、保留模块代码；底栏「短剧」为现有 `ShortplayCatalogView`。

**全局约束**：沿用批次 1 全局约束；另外
- 播放器生命周期是最高风险区：直播 Tab 现有的「先暂停并释放再移除画面、清理期间连点只保留最后目标、失败保留旧画面」行为不得改变（`root_controller_test` 中相关用例保持语义）。
- 音乐沿用现有 VIP 规则：音乐分段仅在 `VipService.showVipProtectedFeatureEntry || app.isVipUser` 时显示；非 VIP 进入音乐分段显示 `ZhEmptyState`（「音乐为会员功能」+「开通会员」按钮调用 `VipService.requireVip(feature: '音乐')`），不加载音乐页。
- `app.isReviewing` 只从根导航移除；其余 25 处使用不在本批处理。
- 旧存储键 `app_mode` 不再读取，也不删除。

**风险关注**（测试已覆盖）：从直播切到其他 Tab 的释放顺序；文音页切走后音乐继续播放、迷你播放条仍显示；迷你播放条点击回到文音并展开全屏播放；返回键在非首个 Tab 先回影视；短剧不支持的平台显示空状态而不是崩溃。

- [x] **T18 文音页**（`gpt-6-astra` / `medium`）
  - 结果（2026-11-02，未打回）：新增 `media` 模块控制器、视图、绑定（会员状态晚到时由 Worker 补注册音乐依赖）；`MusicHomeView` 增加 `embedded`。验收 54 项通过，全量仅已知失败。Claude 验收时修正：顶部 `SafeArea` 原只包分段控件，子页面会重复留白，改为整页一层。
  - 新建 `lib/app/modules/media/views/media_home_view.dart`：`class MediaHomeView extends StatefulWidget`，顶部 `ZhSegmented<MediaSegment>`（`enum MediaSegment { music, reading }`，文案「音乐」「阅读」），下方 `IndexedStack` 保留两个分段状态；构造参数 `MediaHomeView({super.key, WidgetBuilder? musicBuilder, WidgetBuilder? readingBuilder})`（为空时分别构建 `MusicHomeView(embedded: true)` 与 `ReadingHomeView`，测试注入替身）。分段选择保存在 `MediaHomeController`（`lib/app/modules/media/controllers/media_home_controller.dart`）：构造 `MediaHomeController({bool Function()? isVip, bool Function()? showVipEntry, VoidCallback? onRequireVip})`，默认分别读 `app.isVipUser.value`、`Get.isRegistered<VipService>() && Get.find<VipService>().showVipProtectedFeatureEntry`、调用 `Get.find<VipService>().requireVip(feature: '音乐')`；`final Rx<MediaSegment> segment`（`showMusic` 为真默认音乐，否则阅读）、`bool get showMusic`、`bool get isVip`、`void select(MediaSegment)`（不可见分段忽略）、`void requireVip()`；视图用 `Obx` 读取上述状态以随会员变化刷新。
  - 音乐分段：VIP 用户显示 `MusicHomeView(embedded: true)`；非 VIP 显示上述 `ZhEmptyState`；`showMusic == false` 时不显示分段控件，只显示阅读。阅读分段显示现有 `ReadingHomeView`。
  - `MusicHomeView` 新增 `final bool embedded`（默认 false 保持现状）：`embedded` 时不显示退出按钮、不渲染自身的 `MiniPlayerWidget`（由根页统一显示），移动端底部「发现 / 曲库」导航改为顶部 `ZhChip` 行；全屏播放覆盖层与搜索层保持。
  - 新建 `lib/app/modules/media/bindings/media_binding.dart`：注册 `MediaHomeController`、`MusicPlayerBinding().dependencies()`（仅当 `showMusic`）、`ReadingBinding().dependencies()`，均先判 `Get.isRegistered`。
  - 验收测试：`test/app/modules/media/media_home_view_test.dart`：VIP 显示两个分段且默认音乐；点「阅读」切换且切回音乐不重建（同一 State）；非 VIP 显示会员提示并点击调用 `requireVip`；`showMusic == false` 时无分段控件、直接显示阅读；`embedded` 时无退出按钮和内置迷你播放条。`music_home_view_test.dart` 新增「嵌入文音页」用例（无「返回影视模式」按钮、无 `MiniPlayerWidget`、「发现」「资料库」为 `ZhChip`）；其中依赖 `isMusicMode` 的旧用例由 Claude 在 T19 改写。

- [x] **T19 根 Tab、控制器与入口调整**（`gpt-6-astra` / `xhigh`；依赖 T18）
  - 结果（2026-11-02，未打回）：改 11 个文件。Codex 额外发现并修复 `LiveController` 中 6 处写死「直播 Tab 下标为 1」的判断（新顺序直播为 2，改为按 `RootTabId.live` 判断），属必要连带修复；全仓再无写死 Tab 下标。Claude 修正自己测试中的 4 处问题（缺 `PlayMode` 导入、旧玻璃底栏文字叠层导致的重复匹配、音乐侧栏与旧侧栏测试的过时断言）。全仓 analyze 0 error，全量测试仅已知失败。
  - `root_tab_destination.dart`：`enum RootTabId { movies, shortplay, live, media, profile }`；`List<RootTabId> buildRootTabIds()` 固定返回上述顺序（删除 `reviewMode`、`showShortplay` 参数与 `tool`）；名称与图标：影视 `Icons.movie_outlined`/`Icons.movie`，短剧 `Icons.smart_display_outlined`/`Icons.smart_display`，直播 `Icons.live_tv_outlined`/`Icons.live_tv`，文音 `Icons.headphones_outlined`/`Icons.headphones`，我的 `Icons.person_outline`/`Icons.person`。
  - `root_controller.dart`：`widgets` 映射 `movies → HomeView`、`shortplay →` `ShortplayPlatformPolicy.isEnabled()` 为真时 `ShortplayCatalogView`，否则 `ZhEmptyState(title: '当前平台暂不支持短剧')`、`live → LiveView(presentation: tab)`、`media → MediaHomeView`、`profile → ProfileView`；`isMediaTab` 仍只认 `live`；删除 `isMusicMode`、`toggleMode`、`switchToVideoMode`、`switchToMusicMode`、`_trySwitchToMusicMode`、`app_mode` 读写及模式切换时停止音乐的逻辑（音乐跨 Tab 继续播放）；`handleBackPressed`：先 `dismissMusicLayer`（仅当前为文音 Tab 时处理全屏播放 / 搜索层），再「非影视 Tab 先回影视」，最后保持 Android 双击退出；新增 `void openMusicFullPlayer()`：切到文音 Tab、选中音乐分段并调用 `MusicPlayerController.openFullPlayer()`。
  - `root_binding.dart`：总是注册 `ShortplayCatalogBinding`（平台支持时）与 `MediaBinding`。
  - 入口调整：`profile_view.dart` 删除 `MusicModeEntryCard` 与 `ReadingEntryCard` 入口，在服务区新增「工具」入口跳转 `Routes.TOOL`（非审核模式也显示）；`music_home_view.dart` 删除退出按钮及 `onExit` 参数（音乐只以文音分段形式出现，不再有独立模式）；`home_view.dart` 删除短剧分类入口（`onOpenShortDrama`）及 `HomeController.onJumpShortDrama`。
  - 连带编译修复（允许）：`root_view.dart` 只删除音乐模式分支（其余视图改造在 T20）；`app_glass_side_navigation_rail.dart` 中对 `buildRootTabIds` 的旧调用；`HomeCategoryNavigation` 删除 `onOpenShortDrama` 参数与短剧按钮。
  - 验收测试：Claude 改写 `test/app/modules/root/root_tab_destination_test.dart` 与 `controllers/root_controller_test.dart`（保留全部生命周期用例语义，按新 Tab 顺序与 id 定位），新增：五个 Tab 固定顺序与名称、短剧不支持时显示空状态、非影视 Tab 返回先回影视、`openMusicFullPlayer` 切到文音并展开全屏、切离文音后音乐不被停止。

- [x] **T20 根视图、底栏、侧栏与迷你播放条**（`gpt-6-astra` / `medium`；依赖 T19）
  - 结果（2026-11-02，未打回）：改 `root_view.dart`、`mini_player_widget.dart`；根视图 9 项验收测试通过，全仓 analyze 0 error，全量测试仅已知失败（一次全量中 `cast_service_test` 并发偶发失败，复跑通过）。Claude 修正自己测试中直播遮罩用例的写法：`Completer` 须在 `testWidgets` 内创建，且切换流程内部等待帧结束，需推进帧而非直接 await。
  - `root_view.dart`：删除音乐模式分支；手机用 `ZhBottomBar`，宽度 ≥ 600 用 `ZhSideRail`，≥ 900 `extended: true`（原 700 改为 900）；侧栏顶部保留应用 logo（点击 `onTapNotice`、长按 `onLongPressLogo`）；`_buildTabContent` 的媒体保留与切换遮罩逻辑不变，遮罩改用 `ZhLoading(message: '正在切换页面…')`。
  - 迷你播放条：`MusicPlayerController` 已注册且 `currentTrack != null` 且当前不在文音 Tab 的音乐分段时，在底栏上方（宽屏在内容区底部）显示 `MiniPlayerWidget`，点击调用 `RootController.openMusicFullPlayer()`；`MiniPlayerWidget` 新增可选 `VoidCallback? onOpen`（为空时保持 `controller.openFullPlayer`）。
  - 实现约定：窄屏 `Scaffold(extendBody: true, bottomNavigationBar: Column(mainAxisSize: min, children: [迷你播放条（按条件）, ZhBottomBar]))`，使页面底部留白自动包含迷你播放条与底栏高度，列表内容不被遮挡；宽屏迷你播放条放在内容区（侧栏右侧）底部；迷你播放条的显隐条件在 `Obx` 中读取 `MusicPlayerController.currentTrack`、`RootController.currentIndex` 与 `MediaHomeController.segment`；旧的 `LiquidGlassBottomNavBar`、`AppGlassSideNavigationRail` 组件及其测试保留到批次 7 再删除。
  - 验收测试：`test/app/modules/root/views/root_view_test.dart`：窄屏显示 `ZhBottomBar` 五项、600 宽显示收起侧栏、900 宽展开侧栏；有当前曲目时在影视 Tab 显示迷你播放条且点击后切到文音；无曲目时不显示；直播切换遮罩显示「正在切换页面…」。

- [x] **T21 标题栏外壳、弹窗与原生工具栏移除**（`gpt-6-astra` / `medium`）
  - 结果（2026-11-02，未打回）：改 `app_glass_navigation_scaffold.dart`、`main.dart`、`ios26_dialog.dart`，并为委托补充 `showZhInput` 的 `message`、`cancelLabel` 参数（`zh_dialogs.dart`）。Claude 将 `shortplay_share_view_test` 中依赖原生标题栏的安全区用例改为只测新标题栏（62 + 64 + 20 = 146）。全仓 analyze 0 error；**全量测试 1175 项全部通过**，长期已知失败「窄屏大字体识别页可滚动且不溢出」随标题栏更换一并通过。
  - `AppGlassNavigationScaffold`：保留构造参数，内部统一改为 `Scaffold(appBar: ZhNavigationBar(title:, actions: trailingAction 转为 ZhIconButton(icon, tooltip: effectiveLabel, onPressed)))`，删除 `AdaptiveScaffold` 原生分支（`trailingAction` 的类型留到批次 7 再换）。
  - `lib/main.dart`：删除 `AdaptiveToolbarHost` 包裹。
  - `ios26_dialog.dart`：`showIOS26ConfirmDialog`、`showIOS26InputDialog` 删除 `AdaptiveAlertDialog` 原生分支，改为直接调用 `showZhConfirm` / `showZhInput`（参数一一对应，`content → message`、`confirmText → confirmLabel`、`cancelText → cancelLabel`、`isDestructive → destructive`、`placeholder → hint`）；`showIOS26Dialog` 保持不变（自定义动作的旧弹层留到后续批次）。
  - 验收测试：Claude 更新 `test/app/common/app_glass_navigation_test.dart` 与 `shortplay_navigation_safe_area_test.dart` 中对旧 `AppBar`（高 72）的断言为 `ZhNavigationBar`（高 64）；在同一测试文件中新增：外壳使用 64 高 `ZhNavigationBar`、`trailingAction` 渲染为 `ZhIconButton`、确认与输入便捷方法渲染 `ZhButton` / `ZhTextField` 且返回值不变；`shortplay_navigation_safe_area_test` 改为渲染真实页面并断言内容只避让一次（62 状态栏 + 64 标题栏 + 12 内边距 = 138）。

**批次 2 收尾（Claude）**：全量测试、全仓 analyze 0 error、三端 Debug 构建；iOS 27.0 与 Android 模拟器上底栏五项、文音分段、直播切换、迷你播放条深浅两模式截图；macOS 宽屏侧栏截图；用户设备验收后进入批次 3。

- 批次 2 收尾（2026-11-02，用户外出期间自动推进）：全量测试 1175 项全部通过；全仓 analyze 0 error；Android APK、iOS 无签名、macOS Debug 构建通过；macOS 登录态运行正常（16 个资源源加载、日志无异常）。截图未完成：本机无屏幕录制权限、模拟器未登录，**待用户回来后统一设备验收**。

**批次 2 发现（已处理）**：管理员邮箱已于 2026-11-02 改为 `1533727663@qq.com` 并集中到 `AppConstants.vipAdminEmail`；经用户同意，在新库 `public.admin_users` 插入该账号（`role=owner`、`active=true`，回滚：按其 `user_id` 删除该行），并以该账号身份调用 `admin_get_vip_user_by_email` 验证通过。

### 批次 3：认证页

**说明**：用户外出期间按其要求自动推进（2026-11-02），批次 2 的设备验收与本批一并留待用户回来统一进行。

**设计决策（Claude 按规范默认取值，用户回来可调整）**：登录页去掉「Welcome」Lottie 动画（窄屏只显示半截「Welc」）与旧项目的耳朵装饰图，品牌区改为应用 logo（56）+「欢迎回来」（`display`）+「登录您的账号继续使用」（`callout`）；背景为纯色 `bg`，宽屏左侧品牌区为 `surface` 底；表单最大宽度 480。

- [x] **T22 认证组件与页面**（`gpt-6-astra` / `medium`）
  - 结果（2026-11-02，未打回）：改认证模块 7 个文件（净减约 290 行）；认证 11 项验收测试通过，源码检查通过；扫码区固定使用浅色令牌保证白底深码；全仓 analyze 0 error，全量测试 1179 项全部通过。
  - `auth_text_field.dart`、`auth_button.dart`：保留现有构造参数与行为（错误提示、提交动作、禁用时不提交），内部改为 `ZhTextField` / `ZhButton`；`password_strength_indicator.dart`、`step_indicator.dart` 颜色改读 `ZhColors`（强度弱 / 中 / 强分别用 `error` / `warning` / `success`，步骤激活用 `brand`）。
  - `login_page.dart`、`register_page.dart`、`forgot_password_page.dart`：`Scaffold` 背景 `ZhColors.bg`；删除渐变、Lottie、耳朵图片、玻璃组件与字面色值；注册与找回密码页用 `ZhNavigationBar`（找回密码第二步点返回回到第一步，其余返回上一页）；扫码 / 账号模式切换改用 `ZhSegmented`；文字样式用 `ZhTypography`。`AuthController` 业务逻辑不改。
  - 验收测试：Claude 改写 `test/app/modules/auth/views/auth_glass_pages_test.dart`（返回按钮断言改为 `ZhNavigationBar` 与 tooltip「返回」）；新增 `test/app/modules/auth/auth_style_source_test.dart`（`lib/app/modules/auth/views`、`widgets` 下源码不含 `Color(0x`、`LinearGradient`、`LiquidGlass`、`GlassButton`、`AppGlassBackButton`、`withOpacity(`、`PowerAwareLottie`、`ear_left`、`ear_right`）；页面测试新增：登录页显示 logo 与「欢迎回来」、背景为 `ZhColors.bg`、深浅两模式与 320 宽 + 2 倍字体无溢出；组件测试新增 `AuthTextField` 内含 `ZhTextField`、`AuthButton` 内含 `ZhButton`。

**批次 3 收尾（Claude）**：全量测试、全仓 analyze、三端 Debug 构建；iOS 模拟器登录页深浅色截图。
- 批次 3 收尾（2026-11-02）：全量 1179 项全部通过、全仓 0 error、三端 Debug 构建通过；iOS 27.0 模拟器登录页深浅色截图见 `docs/design/review/batch3_login_dark.png`、`batch3_login_light.png`（浅色通过改写模拟器内 `appearance_mode` 后重启获得，截图后已恢复为深色）。待用户回来统一设备验收。

### 批次 4：影视页

**范围调整（Claude，用户外出期间）**：播放器（`lib/app/common/video_player/`，约 8600 行）是最高风险区域且需真机验证，本批**不改播放器控件**，留待用户回来决定；本批只改首页、筛选、更多、搜索、详情页的非播放器部分。

**规则**：视图中不得出现字面色值、`Colors.*`（`Colors.transparent` 除外）、`withOpacity(`、`LiquidGlass*`、`GlassButton`；海报文字压暗渐变允许 `LinearGradient`，但颜色须来自 `ZhColors.scrim`；排行榜前三名用 `brand`，其余 `textTertiary`；分类卡片底色用 `surface`；返回按钮用 `ZhNavigationBar` 或 `ZhIconButton(tooltip: '返回')`。业务逻辑与布局结构不改。

- [x] **T23 首页、筛选、更多与搜索**（`gpt-6-astra` / `medium`）：`lib/app/modules/home/views/`、`home_sift/views/`、`home_more/views/`、`search/views/`。验收测试：`test/app/modules/home/home_style_source_test.dart`（上述目录源码检查）；现有 home、search 测试保持通过。
  - 结果（2026-11-02，未打回）：改 12 个视图文件，排行榜与会员横幅的金橙渐变、马卡龙色分类卡片改为令牌，玻璃按钮改 Zh 组件。Claude 验收时发现自己的检查正则会把 `AppColors.` / `ZhColors.` 误判为 Material 颜色，Codex 为绕过而引入 `typedef` 别名；已修正正则（要求 `Colors` 前不紧跟字母）并还原全部别名。
- [x] **T24 详情页（不含播放器）**（`gpt-6-astra` / `medium`）：`lib/app/modules/video_detail/views/`、`controllers/video_detail_controller.dart` 中的界面颜色（底部面板、提示等）改读令牌，`LiquidGlassButton` 改 `ZhIconButton`。验收测试：`test/app/modules/video_detail/video_detail_style_source_test.dart`；现有 video_detail 测试保持通过。
  - 结果（2026-11-02，未打回）：改 `video_detail_view.dart`、`video_detail_controller.dart`；蓝 / 紫 / 橙渐变卡片与状态色改令牌，玻璃按钮改 `ZhIconButton`；全量 1181 项全部通过。

**批次 4 收尾（Claude）**：全量测试、全仓 analyze、三端 Debug 构建；登录态截图待用户回来验收。
- 批次 4 收尾（2026-11-02）：全量 1181 项全部通过、全仓 0 error、三端 Debug 构建通过；登录态页面截图待用户回来验收；播放器控件未改。

### 批次 5：短剧与直播（非播放部分）

**范围调整（Claude，用户外出期间）**：短剧播放页（`shortplay_player_view`、`shortplay_player_controls`、`shortplay_desktop_player_view`、手势 / 原生画面 / 弹幕层）、直播主页 `live_view.dart`（播放画面与频道列表同文件）以及已下线入口的 `short_video` 模块，本批不改，与播放器控件一起留待用户回来真机验证后处理。本批只改纯列表与设置页面。规则同批次 4。

- [x] **T25 短剧目录与直播自定义源**（`gpt-6-astra` / `medium`）：`lib/app/modules/shortplay/views/shortplay_catalog_view.dart`、`shortplay_series_tile.dart`、`lib/app/modules/live/views/custom_live_resource.dart`。验收测试：`test/app/modules/shortplay/shortplay_style_source_test.dart`（上述三个文件源码检查）；现有 shortplay、live 测试保持通过。
  - 结果（2026-11-02，未打回）：改 3 个文件（净减约 30 行）；全量 1182 项全部通过。Codex 首次全量时历史服务测试偶发失败、复跑通过，与 `cast_service_test` 同属全量并发下的不稳定用例，待后续单独排查。

### 批次 6：文音（音乐与阅读）

**范围说明（Claude）**：音乐全屏播放器、歌词面板、播放控件叠在封面氛围背景上，白色控件属规范允许的「画面上的控件」，不改；阅读器 `reading_style.dart` 是用户可选的纸张主题（内容配色），`reading_page_transition.dart` 是翻页阴影，均不改。本批只改音乐列表页。规则同批次 4。

- [x] **T26 音乐列表页**（`gpt-6-astra` / `medium`）：`lib/app/modules/music_player/views/music_discover_view.dart`、`music_library_view.dart`、`music_download_view.dart`。验收测试：`test/app/modules/music_player/music_style_source_test.dart`；现有 music_player、media 测试保持通过。
  - 结果（2026-11-02，未打回）：改 3 个文件；全量 1183 项全部通过。

### 批次 7：其余页面、依赖移除与规范收尾

**范围说明（Claude）**：弹幕颜色（用户自选的内容色）、扫码页（叠在相机画面上且二维码须白底）以及控制器中的内容数据颜色不套用品牌色；播放器相关仍不改。T19 后已无引用的 `MusicModeEntryCard`、`ReadingEntryCard` 及其 3 个测试删除。规则同批次 4。

- [x] **T27a 我的与设置相关页**（`gpt-6-astra` / `medium`）：`profile`（views、widgets）、`setting`、`account_security`、`privacy`、`privacy_security`、`about`、`vip`、`message`、`favorite`、`history`、`download_page` 的 views。验收测试：`test/app/modules/profile/profile_settings_style_source_test.dart`；现有相关测试保持通过。
  - 结果（2026-11-02，未打回）：改 11 个模块 19 个视图文件；`profile_hero_section_test` 中「白天 VIP 深金色」断言按新规范改为 `ZhColors.light.brand`（Claude）；全仓 0 error，全量 1171 项全部通过（删除 3 个无用卡片测试后总数减少）。
- [x] **T27b 其余工具类页**（`gpt-6-astra` / `medium`）：`timer`、`exception`、`unit_converter`、`webpage`、`super_webview`、`tool`、`vip_admin`、`data_center`、`app_lock`、`analytics`、`device_support` 的 views。 验收测试：`test/app/modules/tool/tool_pages_style_source_test.dart`。
  - 结果（2026-11-02，未打回）：改 11 个视图文件；全仓 0 error，全量 1172 项全部通过。
- [x] **T28 玻璃依赖移除**（`gpt-6-astra` / `xhigh`）：项目自有封装（`LiquidGlassBackButton`、`LiquidGlassButton`、`LiquidGlassSwitch`、`LiquidGlassWidget`、`LiquidGlassTabBar`、`AppGlass*`、`AppGlassNavigationScaffold` 的 `trailingAction` 类型等）保持对外接口、内部改用 `Zh` 组件；删除 `liquid_glass_widgets`、`adaptive_platform_ui` 依赖并 `pub get`；同步 iOS / macOS Pods 与 SPM、Linux / Windows 插件注册文件；三端构建验证。
  - 新建 `lib/app/design/components/zh_nav_action.dart`：`class ZhNavAction { const ZhNavAction({required this.icon, required this.label, required this.onPressed}); final IconData icon; final String label; final VoidCallback onPressed; }`；`AppGlassNavigationScaffold.trailingAction` 改为 `ZhNavAction?`，渲染为 `ZhIconButton(icon, tooltip: label, onPressed)`；阅读、短剧缓存 / 历史页的 `AdaptiveAppBarAction` 改为 `ZhNavAction`（`iosSymbol` 换等义 Material 图标）。
  - 删除已无引用的旧组件：`lib/app/common/liquid_glass_bottom_nav_bar.dart`、`lib/app/common/widgets/liquid_glass_tab_bar.dart`、`lib/app/design/glass/app_glass_side_navigation_rail.dart`（对应测试已由 Claude 删除）。
  - 保留类名与构造参数、内部改用 Zh 组件：`LiquidGlassButton`（`isNavigationAction` 或仅图标时为 `ZhIconButton(tooltip: semanticLabel)`，有 `label` 时为 `ZhButton`）、`LiquidGlassBackButton` / `AppGlassBackButton`（`ZhIconButton(tooltip: semanticLabel)`，点击区 ≥ 44）、`LiquidGlassSwitch`（Flutter `Switch`，激活色 `brand`，`enabled == false` 时 `onChanged: null`）、`LiquidGlassWidget` / `LiquidGlassCard`（`surface` 底 + `divider` 描边的普通容器）、`AppGlassSegmentedControl`（`ZhSegmented<int>`）、`AppGlassTheme`（只保留仍被引用的颜色 getter，改读 `ZhColors`；删除包类型相关成员）、`AppGlassPlatform.useNative` 恒为 false 后删除其分支；`AuthGlassPage` 若无引用删除。
  - `lib/main.dart` 删除两个包的初始化 / 预热调用；阅读模块其余对包的直接使用改为 Zh 组件或 Flutter 原生组件。
  - `pubspec.yaml` 删除两个依赖，执行 `fvm flutter pub get`；检查 `pubspec.lock`、`ios/`、`macos/`（SPM `Package.resolved` / Pods）、`linux/flutter/generated_plugin*`、`windows/flutter/generated_plugin*` 的变化，只保留工具真实生成的修改。
  - 验收测试：`test/app/design/glass/glass_wrappers_test.dart`（依赖与导入检查、封装行为）；`app_glass_navigation_test` 改用 `ZhNavAction`；Claude 已删除 `liquid_glass_bottom_nav_bar_test`、`navigation_glass_actions_test`、`app_glass_ui_test`。
  - 结果（2026-11-02，未打回）：19 个文件，净减约 750 行；`pubspec.lock` 同时移除仅被其依赖的 `foldable`；平台工程无已跟踪文件变化。全仓 0 error，全量 1171 项全部通过；Android APK、iOS 无签名、macOS Debug 构建通过；iOS 27.0 模拟器启动正常。
- [x] **T29 规范收尾**（Claude）：删除 `docs/design/liquid_glass.md`，更新 `AGENTS.md` §15 指向 `zhenhe_design.md`。
  - 结果（2026-11-02）：删除 `docs/design/liquid_glass.md`；`AGENTS.md` §15 改为「视觉与导航规范」，§9 去掉 `adaptive_platform_ui` 与液态玻璃表述；规范状态更新为已实施。

### 验收调整（2026-11-02 用户验收后提出）

- [x] **T30 移除 Lottie 与自带字体**（`gpt-6-astra` / `medium`）
  - 结果（2026-11-02，未打回）：删除 `lottie` 依赖、17 个 Lottie 资源与 13 个字体文件（约 10MB），代码改动 16 个文件；全仓 0 error，全量 1175 项全部通过，三端 Debug 构建通过，平台工程无已跟踪文件变化。
  - 用户要求：所有 Lottie 换掉；我的页顶部背景用渐变色代替；加载用其他方式代替；登录页 Lottie 删除（批次 3 已删，补测试防回归）；自定义字体换系统自带字体。
  - 删除 `lottie` 依赖、`lib/app/common/power_aware_lottie.dart`、`lib/app/utils/lottie_util.dart`、`assets/other/` 目录（17 个 Lottie JSON）及 pubspec 中的 `- assets/other/`；删除 `assets/fonts/` 与 pubspec 的 `fonts:` 段；执行 `fvm flutter pub get`。
  - `ProfileAmbientBackdrop(hero: true)`：纯渐变，`LinearGradient(begin: topCenter, end: bottomCenter, colors: [brand.withValues(alpha: 0.45), bg])`，高对比度模式下降低透明度；非 hero 背景保持静态。
  - `LoadingWidget`、`LoadingCircleWidget` 保留类名，内部为 `ZhLoading()`；`ErrorAnimateWidget` 保留类名与 `onPressed`，内部为错误图标 + 文案「加载失败」+ `ZhButton(label: '重试')`（播放器内使用，文字与图标可用白色语义）。
  - 关于、资料编辑、工具页、我的控制器中的 Lottie 装饰删除（可用应用 logo 或图标代替，不留空洞）。
  - 字体：删除全部 `fontFamily` 自定义值（`HarmonyOS_Sans`、`DINPro-*`、`TTXiChaoYuanJ` 等，`'monospace'` 保留）；原 DINPro 数字样式改为系统字体 + `fontFeatures: [FontFeature.tabularFigures()]`；`AppTheme.theme()` 去掉 `fontFamily`。
  - 规范：§2.4 补充「我的页顶部使用品牌色到 `bg` 的渐变（用户 2026-11-02 决定）」；样式源码检查允许 `scrim` 或 `brand` 渐变。
  - 验收测试：`test/app/assets_cleanup_test.dart`、`test/app/modules/profile/widgets/profile_ambient_backdrop_test.dart`、`test/app/common/loading_widget_test.dart`；Claude 删除 `power_aware_lottie_test.dart`，认证测试改为不依赖 `PowerAwareLottie` 类型。

### 播放器与直播主页（待用户回来决定）

播放器控件、短剧播放页、直播主页、音乐全屏播放器需真机验证，未改。

## 5c. 金币、邀请与会员兑换（OpenSpec `add-coin-invite-membership`，2026-11-02 用户批准）

规范、设计与任务以 `openspec/changes/add-coin-invite-membership/` 为准；本节只记录委派所需的接口约定与执行记录。数据库任务（组 1、7.2）由 Claude 亲自完成，客户端任务委派 Codex。

- 任务 1.1、1.2（Claude）：`database/migrations/002_coin_invite_membership.sql` 与 `database/tests/002_coin_invite_membership_check.sql`；在服务器事务内试跑全部断言通过并已回滚。1.3 正式执行待用户确认。
- 任务 2.1 接口约定（`gpt-6-astra` / `medium`）：
  - `lib/app/data/coin/coin_models.dart`：`CoinWallet`（`coinBalance`、`inviteCode`、`vipExpireAt`、`isVip`、`hasInviter`、`inviteeCount`、`inviteRewardTotal`）、`CoinPackage`（`id`、`name`、`priceCents`、`coins`、`enabled`、`sort`、`priceText`、`toJson`）、`VipPlan`（`id`、`name`、`days`、`coinCost`、`enabled`、`sort`、`toJson`）、`CoinLedgerEntry` 与 `enum CoinLedgerKind { recharge, inviteReward, vipExchange, adminAdjust, unknown }`（`label`）、`InviteeRecord`、`MembershipSettings`（`ratePercentText`）、`VipExchangeResult`、`CoinException`（`fromCode`，中文 `message`）；全部 `const` 构造、手写 `fromJson`（容忍字符串数字与空值）。
  - `lib/app/services/coin_api.dart`：`abstract class CoinApi`（`getMyWallet`、`listPackages`、`listPlans`、`getSettings`、`listMyLedger({DateTime? before, int limit})`、`listMyInvitees({int limit, int offset})`、`exchangeVip(String planId)`、`checkInviteCode(String code)`）；`SupabaseCoinApi` 经 `app.supabase.client` 调用对应 RPC / 表，`static Object mapError(Object error)` 把 `PostgrestException.message` 映射为 `CoinException`，网络 / 超时为「网络异常，请稍后重试」。
  - `lib/app/services/coin_service.dart`：`class CoinService extends GetxService`，构造 `CoinService({CoinApi? api, Future<void> Function()? onVipChanged})`；`Rxn<CoinWallet> wallet`、`RxBool isLoading`、`Future<void> refresh()`（并发去重）、`Future<VipExchangeResult> exchangeVip(VipPlan plan)`（成功后刷新钱包并调用 `onVipChanged`，默认刷新 `VipService`）、`void clear()`（使进行中的刷新失效）、`static Future<CoinService> register()`；在 `AppSession.initService()` 中 `VipService.register` 之后注册，登录后刷新、退出登录时 `clear()`。
  - 结果（2026-11-02，未打回）：新增 3 个文件并在 `app_session.dart` 按登录态刷新 / 清空；代际编号防止旧请求写回；14 项验收测试通过，全量 1201 项通过。
- 任务 3.1 接口约定（`gpt-6-astra` / `medium`）：`AuthController({Future<bool> Function(String code)? inviteCodeChecker})`，默认 `SupabaseCoinApi().checkInviteCode`；新增 `registerInviteCodeController`、`registerInviteCodeFocus`（失焦自动校验，`onClose` 释放）、`Rx<String?> registerInviteCodeError`；`Future<bool> validateRegisterInviteCode()`（留空通过且不调用校验；规范化为去空格大写；无效提示「邀请码无效」；异常提示「邀请码校验失败，请稍后重试」）；`Map<String, dynamic>? get registerSignUpData`（有码时 `{'invite_code': 规范化码}`）；`register()` 在表单校验后先校验邀请码，失败则不注册，成功则 `signUp(..., data: registerSignUpData)`。注册页在「确认密码」后新增 `AuthTextField(label: '邀请码（选填）')`。
  - 结果（2026-11-02，未打回）：输入变化即作废旧校验、页面销毁后结果失效、注册日志去掉原始错误信息；认证 17 项、全量 1206 项通过。
- 任务 4.1 + 4.2 接口约定（`gpt-6-astra` / `medium`）：
  - 路由：新增 `Routes.COIN_LEDGER = '/coin-ledger'`（`GetPage` + `CoinLedgerBinding`）；`Routes.VIP` 保留，页面改为金币中心，类名 `VipController` / `VipView` 不变。
  - `VipController({String Function()? emailProvider, String? Function()? userIdProvider})`，默认取 `app.getCurrentUserEmail()` 与当前用户 id；状态 `RxList<VipPlan> plans`、`RxList<CoinPackage> packages`、`RxBool catalogLoading`、`Rx<String?> catalogError`；`loadCatalog()`、`exchange(VipPlan)`（`showZhConfirm(title: '兑换「名称」', message: '将消耗 N 金币，兑换后余额 M 金币')` → `CoinService.exchangeVip` → 成功提示「兑换成功，会员有效期至 yyyy-MM-dd」，`CoinException` 提示其 `message`）、`openRecharge(CoinPackage)`（`showZhSheet` 标题「扫码付款」，内容「名称 · ¥价格」、可用收款码（微信 / 支付宝 / 收钱吧中非空者，多于一个时用 `ZhSegmented` 切换，收钱吧保留跳转链接）、「付款后请联系管理员入账，并提供你的账号邮箱」、邮箱与「用户 ID：xxx」、水印、保存收款码与联系管理员）、`openLedger()`。不再使用 `vipPriceMonthly`、`vipPayType`。
  - 页面：`ZhNavigationBar(title: '金币中心')`；余额卡「我的金币」+ 余额数字 + 会员状态（「会员有效期至 yyyy-MM-dd」/「未开通会员」）+「金币明细」入口；`ZhSection('兑换会员')` 列出套餐卡（名称、「N 金币」、天数，按钮余额足够时「兑换」，不足时置灰「金币不足」）；`ZhSection('充值金币')` 列出充值套餐卡（名称、`priceText`，点击打开付款面板）；目录加载失败显示 `ZhErrorRetry`；`VipService.isVipPublicEnabled` 为假且非会员时整页显示 `ZhEmptyState(title: '会员功能暂未开放')`。
  - `lib/app/modules/coin_ledger/`：`CoinLedgerController`（`RxList<CoinLedgerEntry> entries`、`loading`、`loadingMore`、`hasMore`、`Rx<String?> error`，每页 20，`loadMore` 以最后一条 `createdAt` 为 `before` 游标，`ScrollController` 接近底部自动加载并在 `onClose` 释放）与 `CoinLedgerView`（`ZhNavigationBar(title: '金币明细')`，每行显示 `kind.label`、备注与时间、带符号的增减（正数 `+N` 用 success 色、负数 `-N` 用 error 色）、「余额 N」；空状态「还没有金币记录」；失败 `ZhErrorRetry`）。
  - 结果（2026-11-02，未打回）：改 VIP 模块、新增 `coin_ledger` 模块与充值面板 `coin_recharge_sheet.dart`、补齐路由；兑换防重复点击，回调前检查 `isClosed`；全量 1218 项通过。
- 任务 4.3 + 5.1 接口约定（`gpt-6-astra` / `medium`）：
  - `lib/app/modules/profile/widgets/profile_coin_card.dart`：`ProfileCoinCard({required int? balance, required String? vipStatusText, required VoidCallback onOpen, required VoidCallback onRecharge, required VoidCallback onExchange})`；标题「我的金币」，余额为空显示「--」，会员状态为空显示「未开通会员」，按钮「充值」「兑换会员」，点击卡片其余区域触发 `onOpen`。我的页在头部下方插入该卡片（余额与会员状态读 `CoinService.wallet`，三个回调都进入 `Routes.VIP`；`VipService.showVipCenterEntry` 为假且非会员时不显示卡片），服务区新增 `ProfileServiceItem(title: '邀请好友', ...)` 跳转 `Routes.INVITE`。
  - `CoinService` 新增 `Future<MembershipSettings> loadSettings()`。
  - 新模块 `lib/app/modules/invite/`：路由 `Routes.INVITE = '/invite'`（`GetPage` + `InviteBinding`）；`InviteController`（读 `CoinService.wallet`，加载 `loadSettings()` 与邀请记录，`RxList<InviteeRecord> invitees`、`loading`、`loadingMore`、`hasMore`、`Rx<String?> error`，每页 20、按 offset 加载更多、`copyCode()` 写剪贴板并提示「邀请码已复制」、`share()` 用 `SharePlus` 分享文案「我在用帧盒文音，注册时填写我的邀请码 XXXXXX」）；`InviteView`（`ZhNavigationBar(title: '邀请好友')`，大号邀请码 + 「复制邀请码」「分享」按钮；规则文案：比例大于 0 时「好友注册时填写你的邀请码，首次充值后你可获得其充值金币的 P，单次最多 N 金币」（P 用 `ratePercentText`），否则「邀请奖励暂未开启」；统计「已邀请 N 人」「累计奖励 N 金币」；记录行显示打码邮箱、注册日期与「已首充 · +N 金币」或「未充值」；空状态「还没有邀请记录」；失败 `ZhErrorRetry`）。
  - 结果（2026-11-02，未打回）：新增金币卡片与 `invite` 模块、`CoinService.loadSettings`；全量 1227 项通过。
- 任务 6.1 + 6.2 接口约定（`gpt-6-astra` / `xhigh`，涉及资金操作）：
  - `lib/app/data/coin/coin_admin_models.dart`：`AdminUserWallet`（`userId`、`email`、`username`、`coinBalance`、`inviteCode`、`vipExpireAt`、`isVip`、`inviterEmail`、`inviteeCount`、`rechargeCount`、`rechargeTotalCents`）、`AdminRechargeResult`（`userId`、`coinBalance`、`isFirst`、`inviterReward`）、`AdminAdjustResult`（`userId`、`coinBalance`）、`AdminLedgerEntry`（`id`、`userId`、`email`、`delta`、`balanceAfter`、`kind`、`note`、`operatorEmail`、`createdAt`）、`AdminRechargeRecord`（`id`、`userId`、`email`、`packageName`、`priceCents`、`coins`、`isFirst`、`operatorEmail`、`note`、`createdAt`）；`const` 构造与 `fromJson`。
  - `lib/app/services/coin_admin_api.dart`：`abstract class CoinAdminApi`（`getUserWallet(email)`、`recharge(email, packageId, note)`、`adjustCoins(email, delta, note)`、`listLedger({email, before, limit})`、`listRecharges({email, limit})`、`listAllPackages()`、`savePackage(CoinPackage)`（`id` 为空则新增）、`deletePackage(id)`、`listAllPlans()`、`savePlan(VipPlan)`、`deletePlan(id)`、`getSettings()`、`updateSettings(double rate, int cap)`）；`SupabaseCoinAdminApi` 调用 `admin_*` RPC 与表，错误经 `SupabaseCoinApi.mapError`。
  - `VipAdminController({VipAdminRpcCaller? rpcCaller, CoinAdminApi? coinAdminApi, VipAdminMessagePresenter? messagePresenter, bool? allowedAdminOverride})`：保留 `sanitizeEmailInput` 与 VIP 对外开关；新增 `Rxn<AdminUserWallet> userWallet`、`queryUser()`、`Future<bool> recharge(CoinPackage, String note)`（成功提示「入账成功：+N 金币」，首充追加「（首充），邀请人获得 M 金币」，随后重新查询用户）、`Future<bool> adjustCoins(String deltaText, String note)`（未查询用户提示「请先查询用户」；空备注「请填写备注」；非整数或 0「请输入非 0 的整数」；成功「已调整 ±N 金币，当前余额 M」）、流水与充值记录加载、`loadCatalog()`、`Future<bool> savePackage({String? id, required String name, required String priceYuanText, required String coinsText, required bool enabled, required String sortText})`（「请填写名称」「价格需大于 0」「金币数需大于 0」，元转分四舍五入，排序为空记 0）、`deletePackage`、`Future<bool> savePlan({String? id, name, daysText, costText, enabled, sortText})`（「天数需大于 0」「所需金币需大于 0」）、`deletePlan`、`Future<bool> saveSettings(String ratePercentText, String capText)`（「奖励比例需在 0–100 之间」「奖励上限需为不小于 0 的整数」，成功「已保存邀请参数」）；所有资金操作提交前二次确认（视图层 `showZhConfirm`），进行中防重复提交。
  - 视图：`VipAdminView`（`ZhNavigationBar(title: '会员管理')`，操作按钮 tooltip「会员管理设置」「金币流水」；邮箱输入 +「查询」；用户卡片；「充值入账」「调整金币」「流水」操作）；`VipAdminSettingsView`（VIP 对外开放开关、「邀请奖励」参数、「充值套餐」与「会员套餐」列表及增删改，停用项标注「已停用」）；`VIP_ADMIN_HISTORY` 路由改为金币流水页。删除 `vip_admin_log_entry.dart`、`vip_admin_log_tile.dart` 与旧历史页，以及所有旧 `admin_extend_* / admin_reduce_* / admin_cancel_vip* / admin_get_vip_user_by_email / admin_list_vip_logs` 调用。

## 5b. 阶段 5

逻辑优化与新功能：另行讨论。

## 6. 其他注意点

1. 旧库用户数据（`auth.users`、`profiles`、`favorite`、`short_drama_follows`、VIP 记录）不要迁到新库，新项目从零用户开始。
2. 资源源 / 阅读源 / 短剧源 / 直播源等运营数据整表复制。
3. iOS 原先有 4 个包名变体（`com.danbo.dbxq*`），新项目只保留一个 `com.zhenhe.app`
4. 新服务器：`root@38.76.202.224`（SSH 别名 `zhenhe-server`，仅密钥登录，密码不入库）；Supabase 通过 Docker 部署，部署目录待 T0 登录后查找；Supabase 地址 `https://supabase.zhenhewenyin.top/`（Studio 登录凭据由用户保管，不入库）；服务器另装有宝塔面板。
5. 新官网 / 更新检查地址 这个得更换新的，官网还没做，后面再做；友盟删掉不需要友盟统计了。
6. 新代码仓库地址之后我再提供。

## 7. 委派记录

| 任务 | 模型 / 强度 | 打回次数 | 结果 |
|---|---|---|---|
| T6 验收脚本 | Claude 亲自完成 | 0 | `scripts/check_fork_identity.sh`，基线 37 项失败（符合预期） |
| T7 Dart 包改名 | `gpt-6-luna` / `low` | 0 | 349 个 Dart 文件纯替换，analyze 与测试结果与改名前一致 |
| T8 平台标识改名 | `gpt-6.1-sol` / `medium` | 0 | 73 个文件；构建因 Codex 沙箱限制由 Claude 执行，三平台通过；Claude 补 macOS 显示名 |
| T9 后端与外部服务切换 | `gpt-6-astra` / `medium` | 0 | 移除友盟、旧地址置空集中、profiles_public；三平台构建由 Claude 执行通过 |
| T10a 文案与品牌残留 | `gpt-6.1-terra` / `low` | 0 | 37 个文件；公众号入口改「暂未开放」；cast_service_test 有并发不稳定 |
| T10b 图标与 logo | `gpt-6.1-terra` / `high` | 0 | 可重复的图标生成脚本，全平台图标与 logo 换新；三平台构建由 Claude 执行通过 |
| T11 打包脚本、签名与残留清理 | `gpt-6.1-terra` / `xhigh` | 0 | 签名改读 key.properties；脚本改名；全仓身份检查 51 项通过；签名由 Claude 用临时 keystore 验证 |
| T13 设计令牌 | `gpt-6-astra` / `medium` | 0 | 三个令牌文件 + 主题注册，13 项验收测试通过 |
| T14 主题精简与外观迁移 | `gpt-6-astra` / `medium` | 0 | 外观三选一与旧设置迁移，12 项验收测试通过；3 处过时色值断言由 Claude 更新 |
| T15 操作类组件 | `gpt-6-astra` / `medium` | 0 | 5 个组件，36 项验收测试通过；Claude 小改透明色写法 |
| T16 内容类组件 | `gpt-6-astra` / `medium` | 0 | 7 个组件，34 项验收测试通过；Claude 放慢骨架闪烁 |
| T17 框架与弹层组件 | `gpt-6-astra` / `medium` | 0 | 标题栏、底栏、侧栏与四个弹层函数，20 项验收测试通过 |
| T18 文音页 | `gpt-6-astra` / `medium` | 0 | 文音分段与音乐嵌入模式；Claude 修正安全区重复留白 |
| T19 根 Tab、控制器与入口 | `gpt-6-astra` / `xhigh` | 0 | 五个固定 Tab、去掉音乐模式；连带修复直播控制器写死下标 |
| T20 根视图与迷你播放条 | `gpt-6-astra` / `medium` | 0 | ZhBottomBar / ZhSideRail 与迷你播放条；Claude 修正测试异步写法 |
| T21 标题栏外壳与弹窗 | `gpt-6-astra` / `medium` | 0 | 外壳改用 ZhNavigationBar，确认/输入弹窗委托 Zh，移除原生工具栏宿主 |
| T22 认证组件与页面 | `gpt-6-astra` / `medium` | 0 | 登录/注册/找回密码改用 Zh 组件与令牌，去掉 Lottie 与旧装饰 |
| T23 首页、筛选、更多与搜索 | `gpt-6-astra` / `medium` | 0 | 12 个视图去掉写死颜色与玻璃按钮；Claude 修正检查正则并还原别名 |
| T24 详情页（不含播放器） | `gpt-6-astra` / `medium` | 0 | 详情页颜色改令牌，玻璃按钮改 ZhIconButton |
| T25 短剧目录与直播自定义源 | `gpt-6-astra` / `medium` | 0 | 3 个列表 / 设置页改令牌与 Zh 组件 |
| T26 音乐列表页 | `gpt-6-astra` / `medium` | 0 | 发现、资料库、下载页改令牌 |
| T27a 我的与设置相关页 | `gpt-6-astra` / `medium` | 0 | 19 个视图改令牌、玻璃开关改 Switch |
| T27b 其余工具类页 | `gpt-6-astra` / `medium` | 0 | 11 个工具类视图改令牌 |
| T28 玻璃依赖移除 | `gpt-6-astra` / `xhigh` | 0 | 自有封装改用 Zh 组件，删除两个玻璃依赖与三个旧导航组件 |
| T30 移除 Lottie 与自带字体 | `gpt-6-astra` / `medium` | 0 | 我的页品牌渐变、加载改 ZhLoading、全部系统字体 |
