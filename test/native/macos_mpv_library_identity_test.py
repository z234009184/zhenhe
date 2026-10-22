"""验证重建替换 MPV 文件后，Dart 侧加载名仍复用原生渲染侧的库。

先构建 macOS Debug，再传入待验证的加载名。所有文件替换只发生在临时副本。
旧路径复现：--library-name Mpv.framework/Mpv
修复验证：--library-name @rpath/Mpv.framework/Versions/A/Mpv
"""

import argparse
import os
from pathlib import Path
import shutil
import subprocess
import tempfile


PROBE = r"""
#include <dlfcn.h>
#include <stdio.h>

int main(int argc, char **argv) {
  // 与 media_kit_video 链接的 LC_ID_DYLIB 相同。
  void *native = dlopen("@rpath/Mpv.framework/Versions/A/Mpv", RTLD_NOW | RTLD_LOCAL);
  if (!native) { puts(dlerror()); return 2; }
  void *original = dlsym(native, "mpv_create");
  if (!original) { puts(dlerror()); return 3; }
  puts("ready");
  fflush(stdout);
  if (getchar() == EOF) return 4;
  void *dart = dlopen(argv[1], RTLD_NOW | RTLD_LOCAL);
  if (!dart) { puts(dlerror()); return 5; }
  if (original != dlsym(dart, "mpv_create")) {
    puts("FAIL: 同一进程加载了第二份 MPV，跨库句柄不安全");
    return 1;
  }
  puts("PASS: 文件替换后仍复用同一份 MPV");
  return 0;
}
"""


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--library-name", required=True)
    args = parser.parse_args()
    project = Path(__file__).resolve().parents[2]
    frameworks = project / "build/macos/Build/Products/Debug/zhenhe.app/Contents/Frameworks"
    if not (frameworks / "Mpv.framework").exists():
        parser.error("请先执行 fvm flutter build macos --debug")

    with tempfile.TemporaryDirectory(prefix="zhenhe-mpv-identity-") as directory:
        root = Path(directory)
        shutil.copytree(frameworks / "Mpv.framework", root / "Mpv.framework", symlinks=True)
        source = root / "probe.c"
        source.write_text(PROBE)
        executable = root / "probe"
        subprocess.run([
            "xcrun", "clang", str(source), "-o", str(executable),
            f"-Wl,-rpath,{root}", f"-Wl,-rpath,{frameworks}",
        ], check=True, timeout=30)
        process = subprocess.Popen(
            [str(executable), args.library_name], cwd=root,
            stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
            text=True,
        )
        try:
            assert process.stdout.readline().strip() == "ready", "MPV 初始加载失败"
            library = root / "Mpv.framework/Versions/A/Mpv"
            replacement = library.with_suffix(".replacement")
            shutil.copy2(library, replacement)
            os.replace(replacement, library)
            output, errors = process.communicate("\n", timeout=10)
            print(output.strip())
            if process.returncode not in (0, 1):
                print(errors)
            return process.returncode
        finally:
            if process.poll() is None:
                process.kill()
                process.communicate()


if __name__ == "__main__":
    raise SystemExit(main())
