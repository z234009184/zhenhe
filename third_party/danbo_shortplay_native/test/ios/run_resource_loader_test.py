"""原始C机器指令 + 生产HTTP/ResourceLoader退出回归（仅Apple Silicon Mac测试）。

不修改仓库二进制。临时对象只改LC_BUILD_VERSION的平台字段以便Mac链接，
其余字节逐一核对；这不是macOS产品支持，也不能替代iPhone真机声画验收。
"""
import hashlib
import http.server
import pathlib
import platform
import struct
import subprocess
import sys
import tempfile
import threading

root = pathlib.Path(__file__).resolve().parents[2]
classes = root / 'ios/Classes'
headers = root / 'ios/Frameworks/ShortplayCrypto.xcframework/ios-arm64-simulator/Headers'
if sys.platform != 'darwin' or platform.machine() != 'arm64':
    raise SystemExit('此原生回归需要Apple Silicon Mac及已安装Xcode')


def box(kind, payload):
    return struct.pack('>I4s', len(payload) + 8, kind.encode()) + payload


def boxes(data):
    position = 0
    while position + 8 <= len(data):
        length, kind = struct.unpack_from('>I4s', data, position)
        header = 8
        if length == 1:
            length = struct.unpack_from('>Q', data, position + 8)[0]
            header = 16
        if length == 0:
            length = len(data) - position
        assert length >= header and position + length <= len(data)
        yield kind.decode(), data[position + header:position + length]
        position += length
    assert position == len(data)


def make_cenc_fixture(clear):
    # 使用完整MP4元数据和合成加密sample，仅验证核心读取/退出，不做声画证明。
    count, sample_size = 512, 65536
    sinf = box('sinf', box('frma', b'avc1')
               + box('schm', bytes(4) + b'cenc' + struct.pack('>I', 65536))
               + box('schi', box('tenc', bytes(6) + bytes([1, 8]) + bytes(16))))

    def rewrite(data):
        result = []
        for kind, payload in boxes(data):
            if kind in ('moov', 'trak', 'mdia', 'minf', 'stbl'):
                payload = rewrite(payload)
            if kind == 'stsd':
                entries = list(boxes(payload[8:]))
                assert len(entries) == 1 and entries[0][0] == 'avc1'
                payload = payload[:8] + box('encv', entries[0][1] + sinf)
            if kind == 'stsz':
                payload = struct.pack('>III', 0, sample_size, count)
            if kind == 'stsc':
                payload = struct.pack('>IIIII', 0, 1, 1, count, 1)
            if kind == 'stco':
                payload = struct.pack('>III', 0, 1, 36)
            if kind == 'stbl':
                payload += box('senc', struct.pack('>II', 0, count) + bytes(8 * count))
            if kind == 'mdat':
                payload = bytes([37]) * (count * sample_size)
            result.append(box(kind, payload))
        return b''.join(result)

    parts = dict(boxes(rewrite(clear)))
    ftyp = box('ftyp', parts['ftyp'])
    moov = parts['moov']
    offset = len(ftyp) + len(moov) + 8 + 8
    old = box('stco', struct.pack('>III', 0, 1, 36))
    assert old in moov
    moov = moov.replace(old, box('stco', struct.pack('>III', 0, 1, offset)))
    return ftyp + box('moov', moov) + box('mdat', parts['mdat'])


def host_archive(directory):
    archive = root / 'ios/Frameworks/ShortplayCrypto.xcframework/ios-arm64-simulator/libshortplay_crypto.a'
    names = ('aes.o', 'crypto_stream.o', 'mp4_cenc.o')
    subprocess.run(['xcrun', 'ar', '-x', str(archive), *names], cwd=directory, check=True)
    objects = []
    for name in names:
        original = (directory / name).read_bytes()
        adapted = bytearray(original)
        assert struct.unpack_from('<I', original, 0)[0] == 0xfeedfacf
        position, changes = 32, []
        for _ in range(struct.unpack_from('<I', original, 16)[0]):
            command, size = struct.unpack_from('<II', original, position)
            if command == 0x32:
                assert struct.unpack_from('<I', original, position + 8)[0] == 7
                struct.pack_into('<I', adapted, position + 8, 1)
                changes.append(position + 8)
            position += size
        assert len(changes) == 1
        location = changes[0]
        # 比只校验__text更严格：除一个现有平台字段之外，整个对象字节完全一致。
        assert original[:location] == adapted[:location]
        assert original[location + 4:] == adapted[location + 4:]
        target = directory / ('host-' + name)
        target.write_bytes(adapted)
        objects.append(str(target))
        print(f'{name}：仅临时平台字段变化，其余字节一致；原对象SHA256={hashlib.sha256(original).hexdigest()}', flush=True)
    result = directory / 'test-only-core.a'
    subprocess.run(['xcrun', 'ar', 'rcs', str(result), *objects], check=True)
    return result


with tempfile.TemporaryDirectory(prefix='danbo_shortplay_core_') as temporary:
    directory = pathlib.Path(temporary)
    base = ['clang++', '-std=c++17', '-fobjc-arc', '-fblocks']
    frameworks = [part for name in ('Foundation', 'AVFoundation', 'QuartzCore', 'CoreMedia', 'CoreVideo')
                  for part in ('-framework', name)]
    generator = directory / 'make-fixture'
    subprocess.run(base + frameworks + [str(root / 'test/ios/make_video_fixture.mm'), '-o', str(generator)], check=True)
    clear_path = directory / 'clear.mp4'
    subprocess.run([str(generator), str(clear_path)], check=True, timeout=20)
    fixture = make_cenc_fixture(clear_path.read_bytes())
    archive = host_archive(directory)
    release = threading.Event()

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            if self.path == '/release':
                release.set()
                self.send_response(200)
                self.send_header('Content-Length', '0')
                self.end_headers()
                return
            first, last = self.headers['Range'].split('=')[1].split('-')
            start = int(first)
            end = min(int(last), len(fixture) - 1) if last else len(fixture) - 1
            self.send_response(206)
            self.send_header('Content-Range', f'bytes {start}-{end}/{len(fixture)}')
            self.send_header('Content-Length', str(end - start + 1))
            self.end_headers()
            if not last:
                self.wfile.write(fixture[start:start + 524288])
                self.wfile.flush()
                release.wait(15)
                start += 524288
            try:
                self.wfile.write(fixture[start:end + 1])
                self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                pass

        def log_message(self, *args):
            pass

    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    compile_flags = base + ['-I', str(headers), '-I', str(classes)]
    try:
        source = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else classes / 'SPResourceLoader.mm'
        resource = directory / 'resource.o'
        # 只包裹调用入口登记“已进入read”；包装器随后直接调用原始C read，无替代实现。
        subprocess.run(compile_flags + ['-Dsp_stream_read=SPObservedRead', '-c', str(source), '-o', str(resource)], check=True)
        executable = directory / 'resource-test'
        subprocess.run(compile_flags + frameworks + [str(classes / 'SPHttpTransport.mm'),
                       str(root / 'test/ios/resource_loader_test.mm'), str(resource), str(archive), '-o', str(executable)], check=True)
        address = f'http://127.0.0.1:{server.server_port}'
        for scenario in ('close', 'seek'):
            release.clear()
            subprocess.run([str(executable), address + '/fixture', address + '/release', scenario], check=True, timeout=12)
    finally:
        release.set()
        server.shutdown()
