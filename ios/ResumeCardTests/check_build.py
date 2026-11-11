#!/usr/bin/env python3
"""检查 Xcode 解析结果或实际 App，防止主应用、扩展、共享组和点击入口串包。"""
import argparse
import json
import plistlib
import subprocess
from pathlib import Path

VARIANTS = {
    "com.zhenhe.app": "com.zhenhe.app.shortplay",
}
SIGNING_TEAM = "29UMX43458"
APP_GROUP_SUFFIX = ".shortplay.t29umx43458"
WIDGET_BUNDLE_SUFFIX = ".ShortplayResumeWidget-t29umx43458"


def verify_widget_identifier(bundle_id, widget_id):
    """App Store 要求扩展标识只在主应用标识后追加一个非空段。"""
    prefix = bundle_id + "."
    assert widget_id.startswith(prefix), "扩展 Bundle ID 必须以主应用 Bundle ID 加点号开头"
    suffix = widget_id[len(prefix):]
    assert suffix and "." not in suffix, "扩展 Bundle ID 后缀必须是非空单段，不能再含点号（App Store 要求）"


def verify_settings(path, bundle_id):
    targets = {item["target"]: item["buildSettings"]
               for item in json.loads(path.read_text())}
    verify_widget_identifier(bundle_id, targets["ShortplayResumeWidget"]["PRODUCT_BUNDLE_IDENTIFIER"])
    expected = {"Runner": bundle_id,
                "ShortplayResumeWidget": bundle_id + WIDGET_BUNDLE_SUFFIX}
    for name, identity in expected.items():
        settings = targets[name]
        assert settings["PRODUCT_BUNDLE_IDENTIFIER"] == identity, f"{name} 包名不匹配"
        assert settings.get("DEVELOPMENT_TEAM") == SIGNING_TEAM, f"{name} 未使用当前开发团队"
        assert settings.get("ZHENHE_RESUME_APP_GROUP") == f"group.{bundle_id}{APP_GROUP_SUFFIX}", f"{name} 缺少当前团队的 App Group 配置"
        assert settings.get("ZHENHE_RESUME_URL_SCHEME") == VARIANTS[bundle_id], f"{name} 缺少当前包名的点击协议配置"


def verify_app(path, bundle_id, signed):
    app_info = plistlib.loads((path / "Info.plist").read_bytes())
    widget = path / "PlugIns/ShortplayResumeWidget.appex"
    widget_info = plistlib.loads((widget / "Info.plist").read_bytes())
    verify_widget_identifier(app_info["CFBundleIdentifier"], widget_info["CFBundleIdentifier"])
    group = f"group.{bundle_id}{APP_GROUP_SUFFIX}"
    teams = set()
    for product, identity in [(path, bundle_id), (widget, bundle_id + WIDGET_BUNDLE_SUFFIX)]:
        info = plistlib.loads((product / "Info.plist").read_bytes())
        assert info["CFBundleIdentifier"] == identity, "成品包名不匹配"
        assert info["ZhenheResumeAppGroup"] == group, "成品共享组不匹配"
        assert info["ZhenheResumeURLScheme"] == VARIANTS[bundle_id], "成品点击协议不匹配"
        assert info["CFBundleVersion"] == app_info["CFBundleVersion"], "主/扩展构建号不一致"
        assert info["CFBundleShortVersionString"] == app_info["CFBundleShortVersionString"], "主/扩展版本不一致"
        if signed:
            subprocess.run(["codesign", "--verify", "--strict", str(product)], check=True)
            result = subprocess.run(["codesign", "-d", "--entitlements", ":-", str(product)],
                                    check=True, capture_output=True)
            entitlements = plistlib.loads(result.stdout)
            assert entitlements["com.apple.security.application-groups"] == [group], "实际签名共享组不匹配"
            assert entitlements["application-identifier"].endswith("." + identity), "实际签名包名不匹配"
            teams.add(entitlements["com.apple.developer.team-identifier"])
            profile = subprocess.run(["security", "cms", "-D", "-i", str(product / "embedded.mobileprovision")],
                                     check=True, capture_output=True)
            allowed = plistlib.loads(profile.stdout)["Entitlements"]
            assert allowed["com.apple.developer.team-identifier"] == SIGNING_TEAM, "描述文件不属于当前开发团队"
            assert group in allowed["com.apple.security.application-groups"], "描述文件未授权共享组"
            assert allowed["application-identifier"].endswith("." + identity), "描述文件包名不匹配"
    if signed:
        assert teams == {SIGNING_TEAM}, "主应用与扩展未统一使用当前开发团队"
    schemes = [scheme for item in app_info["CFBundleURLTypes"]
               for scheme in item.get("CFBundleURLSchemes", [])]
    assert schemes == [VARIANTS[bundle_id]], "注册了其他版本的点击协议"
    assert app_info["NSSupportsLiveActivities"] is True, "未启用实时活动"


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--bundle-id", required=True, choices=VARIANTS)
    source = parser.add_mutually_exclusive_group(required=True)
    source.add_argument("--settings", type=Path)
    source.add_argument("--app", type=Path)
    parser.add_argument("--signed", action="store_true")
    args = parser.parse_args()
    if args.settings:
        verify_settings(args.settings, args.bundle_id)
    else:
        verify_app(args.app, args.bundle_id, args.signed)
    print(f"{args.bundle_id}：主应用、实时活动扩展、App Group 与点击协议一致")
