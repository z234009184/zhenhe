#!/bin/bash

# 检测系统架构和 Windows 构建能力
echo "🔍 检测系统架构和 Windows 构建能力"

# 检测系统架构
ARCH=$(uname -m)
OS=$(uname -s)

echo "📋 系统信息："
echo "  操作系统: $OS"
echo "  架构: $ARCH"

# 检测 Flutter 环境
echo -e "\n🔧 Flutter 环境："
if command -v flutter &> /dev/null; then
    echo "  ✅ Flutter 已安装"
    flutter --version | head -1
    
    # 检查 Windows 支持
    if flutter config --list | grep -q "enable-windows-desktop: true"; then
        echo "  ✅ Windows 桌面支持已启用"
    else
        echo "  ❌ Windows 桌面支持未启用"
    fi
else
    echo "  ❌ Flutter 未安装"
fi

# 检测 Windows 构建能力
echo -e "\n🪟 Windows 构建能力："
if [[ "$ARCH" == "arm64" ]]; then
    echo "  ❌ Apple Silicon Mac 不支持本地 Windows 构建"
    echo "  💡 建议使用 GitHub Actions 或云构建服务"
    echo "  📋 参考: scripts/apple-silicon-windows-solutions.md"
elif [[ "$ARCH" == "x86_64" ]]; then
    echo "  ✅ Intel Mac 支持 Windows 构建"
    echo "  💡 需要安装 Windows 工具链"
    echo "  📋 参考: scripts/install-windows-toolchain.md"
else
    echo "  ❓ 未知架构，Windows 构建能力不确定"
fi

# 检测项目支持
echo -e "\n📁 项目支持："
if [ -d "windows" ]; then
    echo "  ✅ 项目包含 Windows 平台代码"
else
    echo "  ❌ 项目不包含 Windows 平台代码"
    echo "  💡 运行: flutter create --platforms=windows ."
fi

# 总结
echo -e "\n📊 总结："
if [[ "$ARCH" == "arm64" ]]; then
    echo "  🍎 Apple Silicon Mac"
    echo "  ❌ 不支持本地 Windows 构建"
    echo "  ✅ 支持 Android、iOS、macOS 构建"
    echo "  💡 推荐使用 GitHub Actions 构建 Windows"
elif [[ "$ARCH" == "x86_64" ]]; then
    echo "  💻 Intel Mac"
    echo "  ⚠️  需要安装 Windows 工具链"
    echo "  ✅ 支持所有平台构建"
else
    echo "  ❓ 未知架构"
    echo "  ⚠️  Windows 构建能力不确定"
fi

echo -e "\n🎯 建议："
if [[ "$ARCH" == "arm64" ]]; then
    echo "  1. 使用 GitHub Actions 构建 Windows 应用"
    echo "  2. 本地构建 Android、iOS、macOS 应用"
    echo "  3. 参考: .github/workflows/build-windows.yml"
else
    echo "  1. 安装 Windows 工具链"
    echo "  2. 使用本地脚本构建所有平台"
    echo "  3. 参考: scripts/install-windows-toolchain.md"
fi
