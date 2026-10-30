#!/usr/bin/env bash
# 帧盒文音（zhenhe）Fork 身份验收脚本。
#
# 只读检查：确认代码与平台工程已脱离 danbo 的包名、标识、服务器与品牌。
# 扫描范围为 git 跟踪文件 + 未忽略的未跟踪文件，避免新文件漏检。
#
# 用法：
#   scripts/check_fork_identity.sh                 # 运行全部检查
#   scripts/check_fork_identity.sh package backend # 只运行指定分类
#   scripts/check_fork_identity.sh -v ...          # 打印全部命中行（默认每项最多 10 行）
#
# 分类与计划任务对应关系（见 docs/plan.md §4）：
#   package   T7  Dart 包名
#   platform  T8  Android/iOS/macOS/Windows/Linux/Web 标识与显示名、平台通道名
#   backend   T9  旧服务器、旧官网、旧 anon key、友盟
#   branding  T10 用户可见中文品牌名
#   scripts   T11 打包脚本
#   residual  全仓残留 danbo 字样（最终收尾门槛）
#
# 允许名单：docs/、openspec/（历史记录）、third_party/（内部插件名，暂不改名）、
# 本脚本自身；以及 `danbo_shortplay_native` 插件名、third_party fork 的 `+danbo.N` 版本后缀。

set -uo pipefail

cd "$(git -C "$(dirname "$0")" rev-parse --show-toplevel)" || exit 2

readonly APP_ID='com.zhenhe.app'
readonly DISPLAY_NAME='帧盒文音'
readonly BINARY_NAME='zhenhe'
readonly SELF='scripts/check_fork_identity.sh'
# 旧 Supabase anon key 的 SHA-256 指纹（只存指纹，不存原文）。
readonly OLD_ANON_KEY_SHA256='2cf06aa74f1031fbaf1b8aa9ce3cb4e11b1d604a1b993f4537c41aa0ee8f4717'

VERBOSE=0
CATEGORIES=()
for arg in "$@"; do
  case "$arg" in
    -v | --verbose) VERBOSE=1 ;;
    -h | --help)
      sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    package | platform | backend | branding | scripts | residual) CATEGORIES+=("$arg") ;;
    *)
      echo "未知参数：$arg" >&2
      exit 2
      ;;
  esac
done
if [ ${#CATEGORIES[@]} -eq 0 ]; then
  CATEGORIES=(package platform backend branding scripts residual)
fi

FAILED=0
PASSED=0

pass() {
  PASSED=$((PASSED + 1))
  printf '  \033[32m✓\033[0m %s\n' "$1"
}

fail() {
  FAILED=$((FAILED + 1))
  printf '  \033[31m✗\033[0m %s\n' "$1"
  if [ -n "${2:-}" ]; then
    if [ "$VERBOSE" -eq 1 ]; then
      printf '%s\n' "$2" | sed 's/^/      /'
    else
      printf '%s\n' "$2" | head -n 10 | cut -c1-200 | sed 's/^/      /'
      local total
      total=$(printf '%s\n' "$2" | wc -l | tr -d ' ')
      [ "$total" -gt 10 ] && printf '      …共 %s 行（-v 查看全部）\n' "$total"
    fi
  fi
}

# 跟踪文件 + 未忽略的未跟踪文件，且只保留磁盘上仍存在的（排除已删除但未暂存的）。
list_files() {
  git ls-files -co --exclude-standard -- "$@" 2>/dev/null | while IFS= read -r f; do
    [ -e "$f" ] && printf '%s\n' "$f"
  done
}

# 在扫描范围内搜索正则，去掉允许名单 token 后仍命中的行才算违规。
# 参数：描述 正则 [-i] -- pathspec...
scan() {
  local desc="$1" pattern="$2"
  shift 2
  local icase=()
  if [ "${1:-}" = "-i" ]; then
    icase=(-i)
    shift
  fi
  [ "${1:-}" = "--" ] && shift
  local hits
  hits=$(git grep -n -I --untracked ${icase[@]+"${icase[@]}"} -E "$pattern" -- "$@" \
    ":(exclude)docs/**" ":(exclude)openspec/**" ":(exclude)third_party/**" ":(exclude)$SELF" 2>/dev/null |
    PATTERN="$pattern" ICASE="${#icase[@]}" perl -ne '
      my $line = $_;
      (my $content = $line) =~ s/^[^:]*:\d+://;
      $content =~ s/danbo_shortplay_native//gi;
      $content =~ s/\+danbo\.\d+//gi;
      # 内部插件 danbo_shortplay_native 原生侧约定的通道名与预热 URL 前缀，插件改名前保持一致。
      $content =~ s{danbo/shortplay_[a-z_/]+}{}g;
      $content =~ s/danbo-prewarm-//g;
      my $re = $ENV{ICASE} ? qr/$ENV{PATTERN}/i : qr/$ENV{PATTERN}/;
      print $line if $content =~ $re;
    ')
  if [ -z "$hits" ]; then
    pass "$desc"
  else
    fail "$desc" "$hits"
  fi
}

# 文件中每个匹配行都应包含期望值；文件缺失或没有匹配行都算失败。
expect_lines() {
  local desc="$1" file="$2" pattern="$3" expected="$4"
  if [ ! -f "$file" ]; then
    fail "$desc" "缺少文件：$file"
    return
  fi
  local lines bad
  lines=$(grep -nE "$pattern" "$file")
  if [ -z "$lines" ]; then
    fail "$desc" "$file 中未找到：$pattern"
    return
  fi
  bad=$(printf '%s\n' "$lines" | grep -vF -- "$expected")
  if [ -z "$bad" ]; then
    pass "$desc"
  else
    fail "$desc" "$(printf '%s\n' "$bad" | sed "s|^|$file:|")（期望包含 $expected）"
  fi
}

# Xcode 工程/配置中所有字面量 Bundle ID（非 $(VAR) 引用）都应为 APP_ID 或其子 ID。
check_bundle_ids() {
  local desc="$1"
  shift
  local lines bad
  lines=$(git grep -n -I --untracked -E '(PRODUCT_BUNDLE_IDENTIFIER|_BUNDLE_IDENTIFIER)[[:space:]]*=' -- "$@" 2>/dev/null |
    grep -vE '=[[:space:]]*"?\$\(')
  if [ -z "$lines" ]; then
    fail "$desc" "未找到任何字面量 Bundle ID 定义"
    return
  fi
  bad=$(printf '%s\n' "$lines" | grep -vE "=[[:space:]]*\"?${APP_ID//./\\.}(\.[A-Za-z0-9]+)*\"?;?[[:space:]]*$")
  if [ -z "$bad" ]; then
    pass "$desc"
  else
    fail "$desc" "$bad"
  fi
}

# 旧项目图标文件的 SHA-1 指纹（T10b 前的 28 个图标/启动图/小组件品牌图）。
readonly OLD_ICON_SHAS="01480d04a700702ce43f7aa4716aca4e4133afe6 0322e4c518014094ed2c99d9628d2ef97be26f14 09e8116d41fd01d1833b8abeeac2432f29a732df 2476313aa0aa1495c403a7e4fcd1a5bd497bdcec 293b2825c89d2abd4b17e2f5ac30c30f5ba3724f 30c191b148e071d77027b273e3561c5fb830fbcd 3579e9de38dd79ac73889eef2d0c4a21424dfcf9 43dcada8f4a072b8f80b55e708750adb22c993bd 44fa28fa033467b5c36dea4fb1bd6b32c68b5bc5 5c1b425945e90cdefe220d5a17969cd33549e8e2 613a0486109f718abddaae6b39e49ad3fbee8492 61a67757ed3e0129ddccda6e9fa0df255ee92962 6227b6d0855993fa6405a1a82b66a5d3d3b041d0 6d7757f577761df5c82c9f0833b48d20098e673b 70adb9602667790e7721f83cd2b8f1ced7799b56 8ebfc904ef64ba7e31090996babc64e212542d91 9a193da5a4e84248c507a4714b0fe3d55fb2c229 9fbdaf552f93eb2bebd16c2efb27a0d7e2099899 a4759db21d09fed87f4841bb4fca88b532ebb5d7 a8044cae56587f27111b8249b1c72a0331fd1a10 afcb011cfe6b924f202ee9544f17f631b32a01b1 b3fc122b12b47f9925deaf8158a8e630b610d622 ba78bfa00ba94149c9864a7082e39fd7211922a6 bcf1efec0dd90e584781bb3cc2a7183ef1743922 e1c09e35e9fdf92687ec67eddaf41a9cd7a743dd e28e493a7357cd5d2ff5118fea906b38ef24c117 ec156766f8d77e967f35bdc122336b46d7067998 f99e9e49e4ed44fe08f0ce40745c61da429088ad"

check_icons_replaced() {
  local files f sum bad="" n=0
  files=$(list_files 'android/app/src/main/res/mipmap-*/*.png' 'ios/Runner/Assets.xcassets/*.png' \
    'ios/ShortplayResumeWidget/Assets.xcassets/*.png' 'macos/Runner/Assets.xcassets/*.png' \
    'web/icons/*.png' web/favicon.png windows/runner/resources/app_icon.ico 'assets/images/*.png')
  while IFS= read -r f; do
    [ -z "$f" ] && continue
    n=$((n + 1))
    sum=$(shasum "$f" | cut -d' ' -f1)
    case " $OLD_ICON_SHAS " in *" $sum "*) bad="$bad$f"$'\n' ;; esac
  done <<< "$files"
  if [ -z "$bad" ]; then
    pass "图标、启动图与品牌图均已替换（检查 $n 个文件）"
  else
    fail "图标、启动图与品牌图均已替换" "${bad%$'\n'}（仍为旧图）"
  fi
}

# App Store / iOS 要求 1024 图标不透明。
check_ios_app_icon() {
  local icon=ios/Runner/Assets.xcassets/AppIcon.appiconset/AppIcon.png info
  info=$(sips -g pixelWidth -g pixelHeight -g hasAlpha "$icon" 2>/dev/null | awk '/pixelWidth|pixelHeight|hasAlpha/{printf "%s ", $2}')
  if [ "$info" = "1024 1024 no " ]; then
    pass "iOS AppIcon 为 1024×1024 且不透明"
  else
    fail "iOS AppIcon 为 1024×1024 且不透明" "$icon：宽 高 透明 = $info"
  fi
}

check_package() {
  echo "▶ package（T7 Dart 包名）"
  expect_lines "pubspec.yaml name 为 $BINARY_NAME" pubspec.yaml '^name:' "name: $BINARY_NAME"
  scan "Dart 代码不再引用 package:danbo/" 'package:danbo/' -- '*.dart'
}

check_platform() {
  echo "▶ platform（T8 平台标识与显示名）"
  local f
  # Android
  expect_lines "Android namespace" android/app/build.gradle.kts '^[[:space:]]*namespace[[:space:]]*=' "\"$APP_ID\""
  expect_lines "Android applicationId" android/app/build.gradle.kts '^[[:space:]]*applicationId[[:space:]]*=' "\"$APP_ID\""
  if [ -f "android/app/src/main/kotlin/${APP_ID//.//}/MainActivity.kt" ]; then
    pass "Kotlin 包目录为 ${APP_ID//.//}"
  else
    fail "Kotlin 包目录为 ${APP_ID//.//}" "缺少 android/app/src/main/kotlin/${APP_ID//.//}/MainActivity.kt"
  fi
  for f in android/app/src/main/AndroidManifest.xml android/app/src/debug/AndroidManifest.xml android/app/src/profile/AndroidManifest.xml; do
    [ -f "$f" ] && expect_lines "Android 显示名（${f#android/app/src/}）" "$f" 'android:label=' "android:label=\"$DISPLAY_NAME\""
  done
  # iOS
  check_bundle_ids "iOS 字面量 Bundle ID 均为 $APP_ID(.*)" ios
  if git grep -q -I --untracked -E "ZHENHE_APP_BUNDLE_IDENTIFIER[[:space:]]*=[[:space:]]*${APP_ID//./\\.}[[:space:]]*$" -- ios; then
    pass "iOS 定义 ZHENHE_APP_BUNDLE_IDENTIFIER = $APP_ID"
  else
    fail "iOS 定义 ZHENHE_APP_BUNDLE_IDENTIFIER = $APP_ID" "ios/ 下未找到该 xcconfig 赋值"
  fi
  local variants
  variants=$(list_files ios/BundleIds | grep -c '\.xcconfig$')
  if [ "$variants" -le 1 ]; then
    pass "iOS 只保留一个包名变体（ios/BundleIds 下 $variants 个）"
  else
    fail "iOS 只保留一个包名变体" "ios/BundleIds 下有 $variants 个 xcconfig"
  fi
  if grep -A1 '<key>CFBundleDisplayName</key>' ios/Runner/Info.plist 2>/dev/null | grep -qF "<string>$DISPLAY_NAME</string>"; then
    pass "iOS Info.plist 显示名为 $DISPLAY_NAME"
  else
    fail "iOS Info.plist 显示名为 $DISPLAY_NAME" "$(grep -A1 '<key>CFBundleDisplayName</key>' ios/Runner/Info.plist 2>/dev/null)"
  fi
  expect_lines "iOS 工程 INFOPLIST_KEY_CFBundleDisplayName" ios/Runner.xcodeproj/project.pbxproj 'INFOPLIST_KEY_CFBundleDisplayName' "\"$DISPLAY_NAME\""
  # macOS
  expect_lines "macOS AppInfo PRODUCT_BUNDLE_IDENTIFIER" macos/Runner/Configs/AppInfo.xcconfig '^PRODUCT_BUNDLE_IDENTIFIER' "= $APP_ID"
  expect_lines "macOS AppInfo PRODUCT_NAME" macos/Runner/Configs/AppInfo.xcconfig '^PRODUCT_NAME' "= $BINARY_NAME"
  check_bundle_ids "macOS 字面量 Bundle ID 均为 $APP_ID(.*)" macos
  expect_lines "macOS 工程 INFOPLIST_KEY_CFBundleDisplayName" macos/Runner.xcodeproj/project.pbxproj 'INFOPLIST_KEY_CFBundleDisplayName' "\"$DISPLAY_NAME\""
  # Windows
  expect_lines "Windows BINARY_NAME" windows/CMakeLists.txt 'set\(BINARY_NAME' "\"$BINARY_NAME\""
  expect_lines "Windows ProductName" windows/runner/Runner.rc '"ProductName"' "\"$DISPLAY_NAME\""
  # Windows 工程未启用 /utf-8，C++ 源码中的中文须写成 \u 转义，否则 MSVC 按本地代码页解析会乱码。
  expect_lines "Windows 窗口标题（\\u 转义）" windows/runner/main.cpp 'window\.Create\(' 'L"\u5E27\u76D2\u6587\u97F3"'
  expect_lines "Windows 安装包 AppName" packaging/windows/setup.iss '^AppName=' "AppName=$DISPLAY_NAME"
  # Inno Setup 只有带 BOM 时才按 UTF-8 读取 .iss，中文 AppName 需要 BOM。
  if [ "$(head -c 3 packaging/windows/setup.iss 2>/dev/null | od -An -tx1 | tr -d ' \n')" = "efbbbf" ]; then
    pass "setup.iss 为 UTF-8 BOM 编码"
  else
    fail "setup.iss 为 UTF-8 BOM 编码" "packaging/windows/setup.iss 缺少 UTF-8 BOM"
  fi
  # Linux
  expect_lines "Linux BINARY_NAME" linux/CMakeLists.txt 'set\(BINARY_NAME' "\"$BINARY_NAME\""
  expect_lines "Linux APPLICATION_ID" linux/CMakeLists.txt 'set\(APPLICATION_ID' "\"$APP_ID\""
  expect_lines "Linux 窗口标题" linux/runner/my_application.cc 'set_title\(' "\"$DISPLAY_NAME\""
  # Web
  expect_lines "web/manifest.json name" web/manifest.json '"(short_)?name"' "\"$DISPLAY_NAME\""
  # 平台目录与通道名不再含 danbo
  scan "平台工程 / CI / 安装包配置不含 danbo" 'danbo' -i -- android ios macos windows linux web .github packaging
  scan "Dart 字符串字面量不含 danbo（通道名、文件名等）" "['\"]danbo[/._-]" -i -- lib test integration_test
}

check_backend() {
  echo "▶ backend（T9 后端与外部服务）"
  scan "不含旧服务器 38.76.202.248" '38\.76\.202\.248' -- .
  scan "不含旧官网 z234009184" 'z234009184' -i -- .
  scan "不含旧 MemFireDB 后端" 'memfiredb' -i -- lib test
  local key
  key=$(perl -0ne "print \$1 if /supabaseAnonKey\s*=\s*'([^']+)'/" lib/app/utils/app_constants.dart 2>/dev/null)
  if [ -z "$key" ]; then
    fail "AppConstants.supabaseAnonKey 已配置" "未能从 lib/app/utils/app_constants.dart 读取 supabaseAnonKey"
  elif [ "$(printf '%s' "$key" | shasum -a 256 | cut -d' ' -f1)" = "$OLD_ANON_KEY_SHA256" ]; then
    fail "AppConstants.supabaseAnonKey 已更换" "仍是旧 danbo anon key"
  else
    pass "AppConstants.supabaseAnonKey 已更换"
  fi
  scan "不含旧品牌外部地址（官网/下载/赞助/TestFlight/直播源）" 'danboxq|danboxingqiu|afdian\.com/a/danbo|aX6mrETv' -i -- lib test
  # 新库 profiles 仅本人可读（T2），他人资料与用户数须经 profiles_public 视图；且不再向 profiles 写密码。
  scan "用户列表与用户数改查 profiles_public" "from\\('profiles'\\)" -- lib/app/modules/message/controllers/message_controller.dart lib/app/modules/data_center/controllers/data_center_controller.dart
  scan "不再向 profiles 写入 password" "'password':[[:space:]]*pwd" -- lib/app_session.dart
  scan "不再使用友盟（umeng）" 'umeng' -i -- lib test pubspec.yaml android ios macos
  if [ -e third_party/umeng_common_sdk_compat ]; then
    fail "已移除 third_party/umeng_common_sdk_compat" "目录仍存在"
  else
    pass "已移除 third_party/umeng_common_sdk_compat"
  fi
}

check_branding() {
  echo "▶ branding（T10 用户可见品牌名）"
  scan "不含旧品牌名「蛋播」「蛋蛋不语」" '蛋播|蛋蛋不语' -- lib test integration_test android ios macos windows linux web packaging assets
  scan "不含旧品牌名「蛋蛋通知」" '蛋蛋通知' -- lib
  # 帧盒文音暂无公众号，不能把用户引导到旧项目的公众号。
  scan "不再引导搜索/关注公众号" '公众号' -- lib
  scan "lib 中无 danbo 字样（含英文文案与注释）" 'danbo' -i -- lib
  scan "不再引用旧品牌蛋形 logo" 'logo_egg' -- lib ios/Runner android/app/src/main macos/Runner
  scan "不再使用蛋形加载动画与蛋形图标" 'egg_loading|LoadingEggWidget|Icons\.egg' -- lib
  check_icons_replaced
  check_ios_app_icon
}

check_scripts() {
  echo "▶ scripts（T11 打包脚本）"
  local paths
  paths=$(list_files scripts | grep -i 'danbo')
  if [ -z "$paths" ]; then
    pass "scripts/ 下无 danbo 命名的文件"
  else
    fail "scripts/ 下无 danbo 命名的文件" "$paths"
  fi
  scan "scripts/ 内容不含 danbo" 'danbo' -i -- scripts
}

check_residual() {
  echo "▶ residual（全仓残留）"
  local paths
  paths=$(list_files | grep -i 'danbo' |
    grep -vE '^(docs|openspec|third_party)/' | grep -v '^\.git/')
  if [ -z "$paths" ]; then
    pass "文件路径不含 danbo"
  else
    fail "文件路径不含 danbo" "$paths"
  fi
  # AGENTS.md 需写明旧项目服务器边界（SSH 别名 danbo-server），属于有意保留。
  scan "全仓内容不含 danbo（允许名单外）" 'danbo' -i -- . ':(exclude)AGENTS.md'
  if grep -qE '^[[:space:]]*(storePassword|keyPassword)[[:space:]]*=[[:space:]]*"' android/app/build.gradle.kts 2>/dev/null; then
    fail "build.gradle.kts 不含写死的签名密码" "android/app/build.gradle.kts 仍有字面量 storePassword/keyPassword"
  else
    pass "build.gradle.kts 不含写死的签名密码"
  fi
  if [ -f android/key.properties.example ] && ! git check-ignore -q android/key.properties.example && git check-ignore -q android/key.properties; then
    pass "提供 key.properties.example 且 key.properties 被忽略"
  else
    fail "提供 key.properties.example 且 key.properties 被忽略" "缺少模板或忽略规则不正确"
  fi
}

for c in "${CATEGORIES[@]}"; do
  "check_$c"
done

echo
if [ "$FAILED" -eq 0 ]; then
  printf '\033[32m全部通过\033[0m：%s 项\n' "$PASSED"
  exit 0
fi
printf '\033[31m未通过\033[0m：%s 项失败，%s 项通过\n' "$FAILED" "$PASSED"
exit 1
