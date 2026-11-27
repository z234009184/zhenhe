"""在指定的现有 iOS 27.0 模拟器运行原生回归，无需启动完整 Flutter 应用。"""
import argparse
import json
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import time

parser = argparse.ArgumentParser()
parser.add_argument("--device", required=True)
args = parser.parse_args()
root = Path(__file__).resolve().parents[2]


def run(*command, **kwargs):
    return subprocess.run(command, check=True, text=True, **kwargs)


def output(*command):
    return run(*command, capture_output=True).stdout.strip()


devices = json.loads(output("xcrun", "simctl", "list", "devices", "available", "--json"))
device = next((d for runtime, ds in devices["devices"].items()
               if runtime.endswith("iOS-27-0") for d in ds if d["udid"] == args.device), None)
if device is None:
    raise SystemExit("仅允许指定已安装 iOS 27.0 运行时的模拟器")
sdk = output("xcrun", "--sdk", "iphonesimulator", "--show-sdk-path")
config = (root / "ios/Flutter/Generated.xcconfig").read_text()
flutter_root = next(line.split("=", 1)[1] for line in config.splitlines() if line.startswith("FLUTTER_ROOT="))
framework = Path(flutter_root) / "bin/cache/artifacts/engine/ios-release/Flutter.xcframework/ios-arm64_x86_64-simulator"
bundle_id = "com.zhenhe.pip-regression-tests"
with tempfile.TemporaryDirectory(prefix="zhenhe-pip-tests-") as temporary:
    base = Path(temporary)
    app = base / "PipTests.app"
    (app / "Frameworks").mkdir(parents=True)
    shutil.copytree(framework / "Flutter.framework", app / "Frameworks/Flutter.framework")
    with (app / "Info.plist").open("wb") as file:
        plistlib.dump({"CFBundleIdentifier": bundle_id, "CFBundleExecutable": "PipTests",
                      "CFBundleName": "画中画回归", "CFBundlePackageType": "APPL",
                      "CFBundleVersion": "1", "CFBundleShortVersionString": "1.0",
                      "MinimumOSVersion": "15.0", "UILaunchScreen": {},
                      "UIBackgroundModes": ["audio"], "UIDeviceFamily": [1, 2],
                      "UIApplicationSceneManifest": {"UIApplicationSupportsMultipleScenes": False}}, file)
    run("ffmpeg", "-hide_banner", "-loglevel", "error", "-f", "lavfi", "-i",
        "color=c=blue:s=64x64:r=1", "-t", "5505", "-c:v", "libx264", "-pix_fmt",
        "yuv420p", "-movflags", "+faststart", str(app / "sample.mp4"))
    run("xcrun", "swiftc", "-sdk", sdk, "-target", "arm64-apple-ios15.0-simulator",
        "-module-cache-path", str(base / "ModuleCache"), "-F", str(framework),
        "-framework", "Flutter", "-Xlinker", "-rpath", "-Xlinker", "@executable_path/Frameworks",
        str(root / "ios/Runner/PictureInPictureManager.swift"),
        str(root / "ios/PictureInPictureTests/main.swift"), "-o", str(app / "PipTests"))
    run("codesign", "--force", "--sign", "-", str(app / "Frameworks/Flutter.framework"))
    run("codesign", "--force", "--sign", "-", str(app))
    if device["state"] != "Booted":
        run("xcrun", "simctl", "boot", args.device)
    run("xcrun", "simctl", "bootstatus", args.device, "-b")
    run("xcrun", "simctl", "install", args.device, str(app))
    container = Path(output("xcrun", "simctl", "get_app_container", args.device, bundle_id, "data"))
    result_file = container / "Documents/result.json"
    result_file.unlink(missing_ok=True)
    try:
        run("xcrun", "simctl", "launch", "--terminate-running-process",
            "--stdout=" + str(base / "stdout.log"), "--stderr=" + str(base / "stderr.log"), args.device, bundle_id)
        deadline = time.monotonic() + 60
        while not result_file.exists() and time.monotonic() < deadline:
            time.sleep(0.2)
        if not result_file.exists():
            if (base / "stderr.log").exists():
                print((base / "stderr.log").read_text())
            raise SystemExit("原生测试没有生成结果；请查看测试应用崩溃记录")
        result = json.loads(result_file.read_text())
        print(json.dumps(result, ensure_ascii=False, indent=2))
        if result["failures"]:
            raise SystemExit(1)
    finally:
        subprocess.run(["xcrun", "simctl", "terminate", args.device, bundle_id], capture_output=True)
        run("xcrun", "simctl", "uninstall", args.device, bundle_id)
