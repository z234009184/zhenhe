"""使用原始 C 指令与本机 range 服务验证生产预热及取消隔离；不修改仓库二进制。"""
from pathlib import Path
import http.server
import subprocess
import tempfile
import threading

helper = Path(__file__).with_name('run_resource_loader_test.py')
namespace = {'__file__': str(helper)}
exec(helper.read_text().split('with tempfile.TemporaryDirectory')[0], namespace)
root, classes, headers = (namespace[name] for name in ('root', 'classes', 'headers'))
with tempfile.TemporaryDirectory(prefix='danbo_prewarm_core_') as temporary:
    directory = Path(temporary)
    flags = ['clang++', '-std=c++17', '-fobjc-arc', '-fblocks', '-I', str(headers), '-I', str(classes)]
    frameworks = [part for name in ('Foundation', 'AVFoundation', 'QuartzCore', 'CoreMedia', 'CoreVideo') for part in ('-framework', name)]
    generator = directory / 'fixture'
    subprocess.run(flags + frameworks + [str(root / 'test/ios/make_video_fixture.mm'), '-o', str(generator)], check=True)
    clear = directory / 'clear.mp4'
    subprocess.run([str(generator), str(clear)], check=True, timeout=20)
    fixture = namespace['make_cenc_fixture'](clear.read_bytes())
    archive = namespace['host_archive'](directory)
    paths = []
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            paths.append(self.path)
            import time
            time.sleep(.02)
            if self.path == '/slow':
                import time
                time.sleep(2)
            start, end = self.headers['Range'].split('=')[1].split('-')
            start = int(start)
            end = min(int(end), len(fixture)-1) if end else len(fixture)-1
            self.send_response(206)
            self.send_header('Content-Range', f'bytes {start}-{end}/{len(fixture)}')
            self.send_header('Content-Length', str(end-start+1)); self.end_headers()
            try: self.wfile.write(fixture[start:end+1])
            except (BrokenPipeError, ConnectionResetError): pass
        def log_message(self, *args): pass
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    try:
        executable = directory / 'test'
        subprocess.run(flags + frameworks + [str(classes / 'SPHttpTransport.mm'), str(classes / 'SPDownloadStream.mm'), str(classes / 'SPPrewarmTask.mm'), str(root / 'test/ios/prewarm_test.mm'), str(archive), '-o', str(executable)], check=True)
        subprocess.run([str(executable), f'http://127.0.0.1:{server.server_port}/fixture'], check=True, timeout=30)
        assert paths and all(path in ('/fixture', '/slow') for path in paths), '隔离标识不应传到服务器'
    finally: server.shutdown()
