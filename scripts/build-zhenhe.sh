#!/bin/bash
# 保留原入口；从任意工作目录执行均定位到本项目。
set -euo pipefail
SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
if ! command -v python3 >/dev/null 2>&1; then
    echo "需要 Python 3.9 或更新版本（仅使用标准库）。" >&2
    exit 1
fi
exec python3 -B "$SCRIPT_DIR/build_zhenhe.py" "$@"
