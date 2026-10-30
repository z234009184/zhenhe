# Android 发布签名

帧盒文音的 Android 发布签名证书（keystore）与密码**只保存在本机和你的密码管理器里，永远不进 git 仓库**。仓库里只有不含任何密钥的模板 `android/key.properties.example`。

## 为什么必须妥善保管

自行分发的 APK 以签名证书识别“是不是同一个应用”。丢失 keystore 或密码后，新版本无法覆盖安装旧版本，用户只能卸载重装（本地数据会丢失）。请至少备份到两处（例如密码管理器附件 + 加密 U 盘）。

## 一次性准备（本机执行）

1. 在仓库外建一个只有自己可读的目录：

   ```bash
   mkdir -p ~/.zhenhe-keys && chmod 700 ~/.zhenhe-keys
   ```

2. 生成 keystore（按提示**自己输入**密码和证书信息；名字可填「帧盒文音」，其余可留空）：

   ```bash
   keytool -genkeypair -v -keystore ~/.zhenhe-keys/zhenhe-release.jks -alias zhenhe -keyalg RSA -keysize 2048 -validity 10000
   ```

   - 新版 `keytool` 默认 PKCS12，store 密码与 key 密码相同即可。
   - 有效期 10000 天（约 27 年）。

3. 复制模板并填写：

   ```bash
   cp android/key.properties.example android/key.properties && chmod 600 android/key.properties
   ```

   用编辑器打开 `android/key.properties`，把 `storeFile` 改为 keystore 的绝对路径（如 `/Users/你的用户名/.zhenhe-keys/zhenhe-release.jks`），填入两处密码，`keyAlias=zhenhe`。

4. 验证：

   ```bash
   git status --short android/
   ```

   不应出现 `key.properties` 或 `.jks`（已被 `android/.gitignore` 忽略）。然后 `fvm flutter build apk --release` 应能成功签名。

5. 把 `~/.zhenhe-keys/zhenhe-release.jks` 和密码备份到密码管理器。

## 行为约定

- `android/app/build.gradle.kts` 只从 `android/key.properties` 读取签名信息，不在代码里写任何路径以外的签名值。
- 缺少 `key.properties` 时：Debug 构建照常；Release 构建直接失败并提示阅读本文。
- 以后若在 CI 打 Android 包：把 keystore 做 base64 存入 GitHub Secrets，在工作流里还原成临时文件并生成 `key.properties`，不要提交到仓库。

## 历史说明

本仓库从旧项目派生时，`build.gradle.kts` 中写死过旧项目的签名密码（已在 T11 删除，但仍存在于早期提交历史中）。旧 keystore 文件从未进入本仓库；新项目使用全新 keystore，与旧证书无关。若仓库将来公开，可考虑重写历史或接受该风险（无旧 keystore 文件时，旧密码无法单独用于签名）。
