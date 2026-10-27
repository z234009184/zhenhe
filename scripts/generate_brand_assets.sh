#!/bin/bash
# 从品牌源图生成各平台资源；只使用 macOS 自带工具。
set -euo pipefail
cd "$(dirname "$0")/.."
source_image="$PWD/assets/branding/zhenhe_app_icon_source.png"
tmp_dir=$(mktemp -d "${TMPDIR:-/tmp}/zhenhe-brand.XXXXXX")
trap 'rm -rf "$tmp_dir"' EXIT
cat > "$tmp_dir/generate.swift" <<'SWIFT'
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let source = URL(fileURLWithPath: CommandLine.arguments[1])
guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
      let image = CGImageSourceCreateImageAtIndex(input, 0, nil) else {
    fatalError("无法读取品牌源图")
}
var opaqueMaster: CGImage?
var roundedMaster: CGImage?
func generate(_ path: String, _ size: Int, rounded: Bool) {
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    let alpha = rounded ? CGImageAlphaInfo.premultipliedLast : CGImageAlphaInfo.noneSkipLast
    guard let context = CGContext(data: nil, width: size, height: size,
        bitsPerComponent: 8, bytesPerRow: size * 4, space: colorSpace,
        bitmapInfo: alpha.rawValue) else { fatalError("无法创建图像") }
    let rect = CGRect(x: 0, y: 0, width: size, height: size)
    if rounded {
        context.clear(rect)
        context.addPath(CGPath(roundedRect: rect, cornerWidth: CGFloat(size) * 0.22,
                               cornerHeight: CGFloat(size) * 0.22, transform: nil))
        context.clip()
    } else {
        context.setFillColor(CGColor(gray: 1, alpha: 1))
        context.fill(rect)
    }
    context.interpolationQuality = .high
    context.draw((rounded ? roundedMaster : opaqueMaster) ?? image, in: rect)
    guard let output = context.makeImage() else { fatalError("无法生成图像") }
    let url = path.hasPrefix("/") ? URL(fileURLWithPath: path) : root.appendingPathComponent(path)
    guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { fatalError("无法写入 \(path)") }
    CGImageDestinationAddImage(destination, output, nil)
    guard CGImageDestinationFinalize(destination) else { fatalError("无法保存 \(path)") }
}
generate(CommandLine.arguments[3] + "/opaque.png", 1024, rounded: false)
generate(CommandLine.arguments[3] + "/rounded.png", 1024, rounded: true)
func loadMaster(_ name: String) -> CGImage {
    let url = URL(fileURLWithPath: CommandLine.arguments[3] + "/" + name)
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
          let result = CGImageSourceCreateImageAtIndex(source, 0, nil) else { fatalError("无法读取品牌母版") }
    return result
}
opaqueMaster = loadMaster("opaque.png")
roundedMaster = loadMaster("rounded.png")
let densities = [("mdpi",48,200),("hdpi",72,250),("xhdpi",96,300),("xxhdpi",144,450),("xxxhdpi",192,600)]
for (density, icon, launch) in densities {
    generate("android/app/src/main/res/mipmap-\(density)/appicon.png", icon, rounded: false)
    generate("android/app/src/main/res/mipmap-\(density)/launch.png", launch, rounded: true)
}
generate("ios/Runner/Assets.xcassets/AppIcon.appiconset/AppIcon.png", 1024, rounded: false)
generate("ios/Runner/Assets.xcassets/app_logo.imageset/app_logo.png", 512, rounded: true)
let widget = "ios/ShortplayResumeWidget/Assets.xcassets/ZhenheBrand.imageset/"
for (suffix, size) in [("",20),("@2x",40),("@3x",60)] {
    generate(widget + "ZhenheBrand\(suffix).png", size, rounded: true)
}
let mac = "macos/Runner/Assets.xcassets/AppIcon.appiconset/"
let data = try Data(contentsOf: root.appendingPathComponent(mac + "Contents.json"))
let contents = try JSONSerialization.jsonObject(with: data) as! [String: Any]
for entry in contents["images"] as! [[String: Any]] {
    guard let filename = entry["filename"] as? String,
          let dimensions = entry["size"] as? String,
          let scale = entry["scale"] as? String,
          let size = Int(dimensions.split(separator: "x")[0]),
          let multiplier = Int(scale.dropLast()) else { fatalError("无效的 macOS 图标配置") }
    generate(mac + filename, size * multiplier, rounded: true)
}
for size in [192, 512] {
    generate("web/icons/Icon-\(size).png", size, rounded: true)
    generate("web/icons/Icon-maskable-\(size).png", size, rounded: false)
}
generate("web/favicon.png", 32, rounded: true)
generate("assets/images/app_logo.png", 512, rounded: true)
generate(CommandLine.arguments[2], 256, rounded: true)
SWIFT
# Swift 缓存使用临时目录，避免污染项目和用户缓存。
mkdir -p "$tmp_dir/cache"
CLANG_MODULE_CACHE_PATH="$tmp_dir/cache" swift "$tmp_dir/generate.swift" "$source_image" "$tmp_dir/windows.png" "$tmp_dir"
sips -s format ico "$tmp_dir/windows.png" --out windows/runner/resources/app_icon.ico >/dev/null
