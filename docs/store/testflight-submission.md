# TestFlight 外部公测提审信息（可直接粘贴）

适用：App Store Connect → TestFlight → 你的 App →「测试信息 / Test Information」页。
语言：页面右上角选 **Chinese (Simplified)**，下面的中文文本直接粘贴。

> 前提：上传的构建是审核面（`capability_preset = 'review'`），一级入口只有「播放器」「我的」，无会员、无直播、无短剧、无文音、无影视聚合。

## 0. 先填 App 信息（不在本页，在「App 信息」与版本页）

| 字段 | 建议值 |
| --- | --- |
| 名称 | `帧盒文音` |
| 副标题 | `本地视频播放器` |
| 主分类 | 摄影与录像（Photo & Video） |
| 次分类 | 工具（可选） |
| 年龄分级 | 4+（无内置内容、无用户生成内容、无广告） |
| 支持 URL | 与隐私政策同域的支持页，或 App Store 产品页 |
| 截图 | 6.7 英寸 iPhone 必填，建议 3 张：播放器首页 / 播放中 / 设置页 |

## 1. Invitation Experience

**Show approved screenshots and category** → **取消勾选**。

原因：勾选后会展示「最近一次 Ready for Distribution 版本」的截图；当前还没有这样的版本，或截图来自旧的内容版构建，会和审核面不一致。

## 2. Beta App Description（测试说明，≤4000 字符）

```
帧盒文音是一款本地与网络视频播放工具。

你可以从系统「文件」中选择设备里的视频直接播放，也可以粘贴 m3u8 或直链地址播放网络视频；播放进度与最近播放保存在本机，支持暂停、拖动、倍速与全屏，桌面端可使用同一套播放控件。

本次公测主要验证三件事：
1. 本机视频的选择、播放与进度记录；
2. 网络链接（HLS / 直链）的加载、拖动与倍速；
3. iPhone 与 iPad 上播放设置的表现。

应用不内置任何影视内容，不包含内容检索与推荐，不接入广告与第三方统计 SDK。账号为可选功能，仅用于收藏与设置同步，未登录也可以完整使用播放器。

欢迎通过下面的反馈邮箱提交问题，请尽量附上设备型号、系统版本与复现步骤。
```

## 3. Feedback Email

填一个你会长期查看的邮箱，例如 `support@你的域名` 或常用邮箱。

审核员与测试员都会用它反馈问题；不要填一次性邮箱。

## 4. Marketing URL（可留空）

没有公开官网时**留空**即可，不影响审核。

若要填，用一个能打开的静态页（介绍这款播放器），不要填登录页或接口地址。

## 5. Privacy Policy URL（必填）

必须是公网可访问的 HTTPS 页面，内容与 App 内「设置 → 隐私政策」一致。

仓库已准备好可直接发布的页面：

- `docs/legal/privacy-policy.html`
- `docs/legal/user-agreement.html`

发布方式任选其一：

**A. GitHub Pages（最快，零运维）**

1. 新建公开仓库 `zhenhe-legal`，把上面两个 html 放到根目录；
2. Settings → Pages → Source 选 `main` 分支 `/root`；
3. 得到的地址形如
   `https://<你的用户名>.github.io/zhenhe-legal/privacy-policy.html`

**B. 已有服务器（宝塔）**

1. 在 `zhenhe-server` 的宝塔里新建站点（如 `legal.zhenhewenyin.top`，需先加 DNS A 记录）；
2. 把两个 html 放进站点根目录，开启 HTTPS；
3. 地址形如 `https://legal.zhenhewenyin.top/privacy-policy.html`

**C. Cloudflare Pages / Vercel**

直接把 `docs/legal` 目录拖进去，得到 `https://xxx.pages.dev/privacy-policy.html`。

> 注意：当前 `https://zhenhewenyin.top/` 根域没有站点（连接失败），`supabase.zhenhewenyin.top` 是 API 网关（返回 401），两者都不能直接作为隐私政策 URL。

## 6. Beta App Review Information — Contact Information

| 字段 | 填法 |
| --- | --- |
| First Name | 你的名（拼音或中文均可） |
| Last Name | 你的姓 |
| Phone number | 带国家码，如 `+86 138xxxxxxxx`（能接听） |
| Email | 与 Feedback Email 一致或更常用的邮箱 |

## 7. Sign-In Information

**「Sign-in required」不勾选**：审核面允许游客直接使用播放器，登录只是可选功能。

但仍要在 Review Notes 里给一个可用测试账号，方便审核员验证「登录后」的路径（收藏/设置同步）。若你更希望勾选，则必须填写真实可用的账号密码，且账号需已完成邮箱验证。

## 8. Review Notes（≤4000 字符）

```
1. 应用定位
帧盒文音是一款视频播放工具。应用不含任何内置影视内容，也不提供内容检索、推荐或下载。播放来源只有两种：
① 用户通过系统「文件」选择的本地视频；
② 用户自行粘贴的 http(s) 视频链接（含 m3u8 / HLS）。

2. 快速验证路径（无需登录）
① 首次启动直接进入「播放器」页，不需要登录；
② 点「选择本机视频」→ 在系统文件选择器中选择任意视频（可先用 AirDrop 或「文件」把一个 mp4 存到本机）；
③ 或点「粘贴播放链接」，输入 Apple 官方示例 HLS 地址：
   https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_ts/master.m3u8
   可验证加载、暂停、拖动、倍速与全屏；
④ 底部「我的」→「设置」，可查看隐私政策、用户协议与关于帧盒文音；
⑤ 「设置」→「播放设置」，可切换播放内核与是否记录播放进度。

3. 账号说明
登录不是必需功能，账号仅用于收藏与设置同步。如需验证登录态，可使用测试账号：
邮箱：<DEMO_EMAIL>
密码：<DEMO_PASSWORD>
（注册流程需要邮箱验证码，建议直接使用上述账号，无需注册新账号。）

4. 与本版本相关的事实说明
- 本版本不含应用内购买、订阅、充值或任何付费入口；
- 不含广告 SDK，不请求「允许 App 请求跟踪」；
- 申请的系统权限：文件/相册（选择视频）、相机（扫码，仅在使用时）；不申请定位、通讯录、麦克风；
- 本版本不含内容社区、直播、短剧、阅读或会员模块；
- 应用内无用户生成内容（UGC）与社交功能。

5. 已知限制
本地视频需通过「文件」App 或 iTunes/Finder 文件共享放入设备；若没有可用视频，请使用第 2 步的示例 HLS 链接验证播放链路。
```

填写前把 `<DEMO_EMAIL>` / `<DEMO_PASSWORD>` 换成真实可用的测试账号（先在 App 内注册并完成邮箱验证，再在审核面确认能登录）。

## 9. License Agreement

**留空**，使用 Apple 标准 EULA 即可。只有需要自定义条款时才填。

## 10. 提交前自检清单

- [ ] 构建的 `CFBundleShortVersionString` = `1.0.0`，`CFBundleVersion` = `1`，与 TestFlight 显示一致
- [ ] 包里已包含 `PrivacyInfo.xcprivacy`，扩展显示名为中性名称
- [ ] 后台 `config.capability_preset = 'review'`
- [ ] 真机确认：一级入口只有「播放器」「我的」；「我的」无会员/金币/充值
- [ ] 设置页只有「播放设置」；用户协议、隐私政策、关于均为工具口径文案
- [ ] 隐私政策 URL 在无痕窗口能打开，且内容与 App 内一致
- [ ] 测试账号可用，且不是管理员账号
- [ ] 截图与审核面一致（不要用旧的内容版截图）
