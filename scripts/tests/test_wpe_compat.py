"""旧版 WPE 编译兼容及新版原生 API 保留的回归测试。"""
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[2]
HEADER = ROOT / 'linux/compat/wpe_theme_color.h'


class WpeThemeColorTests(unittest.TestCase):
    def compile_and_run(self, modern):
        compiler = os.environ.get('CXX') or shutil.which('clang++') or shutil.which('g++')
        self.assertIsNotNone(compiler, '回归测试需要 C++ 编译器')
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / 'wpe').mkdir()
            declarations = """#pragma once
using gboolean = int;
constexpr gboolean FALSE = 0;
struct WebKitWebView { int identity; };
struct WebKitColor { double red, green, blue, alpha; };
"""
            declarations += '#define WEBKIT_CHECK_VERSION(a,b,c) ' + ('1' if modern else '0') + '\n'
            if modern:
                declarations += """inline gboolean webkit_web_view_get_theme_color(
    WebKitWebView* view, WebKitColor* color) {
  color->red = view->identity;
  color->alpha = 1.0;
  return 1;
}
"""
            (root / 'wpe/webkit.h').write_text(declarations)
            client = """#include <cassert>
int main() {
  WebKitWebView view{7};
  WebKitColor color{};
  auto has_color = webkit_web_view_get_theme_color(&view, &color);
"""
            client += ('  assert(has_color && color.red == 7 && color.alpha == 1.0);\n'
                       if modern else '  assert(!has_color);\n')
            client += '}\n'
            source = root / 'client.cc'
            source.write_text(client)
            binary = root / 'client'
            result = subprocess.run([compiler, '-std=c++17', '-Wall', '-Wextra', '-Werror',
                                     '-I', str(root), '-include', str(HEADER),
                                     str(source), '-o', str(binary)], capture_output=True, text=True)
            self.assertEqual(result.returncode, 0, result.stderr)
            subprocess.run([str(binary)], check=True)

    def test_old_wpe_headers_compile_and_report_no_theme_color(self):
        self.compile_and_run(modern=False)

    def test_modern_wpe_keeps_native_theme_color_result(self):
        self.compile_and_run(modern=True)


if __name__ == '__main__':
    unittest.main()
