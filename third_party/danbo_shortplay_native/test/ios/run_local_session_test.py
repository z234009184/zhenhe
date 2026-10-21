"""真实 AVPlayer 本地解码/拖拽/暂停/清理；不得进入替代 C 边界。"""
import pathlib
import subprocess
import sys
import tempfile
import os

root = pathlib.Path(__file__).resolve().parents[2]
classes, tests = root / 'ios/Classes', root / 'test/ios'
headers = root / 'ios/Frameworks/ShortplayCrypto.xcframework/ios-arm64/Headers'
workspace = root.parent.parent / '.superpowers/sdd/shortplay-step7'
workspace.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory(prefix='local_player_', dir=workspace) as temporary:
    directory = pathlib.Path(temporary)
    cache = directory / 'shortplay_cache_v1'; cache.mkdir()
    alias = directory / 'home-link'; alias.symlink_to(directory, target_is_directory=True)
    path = cache / 'fixture.mp4'
    base = ['clang++', '-std=c++17', '-fobjc-arc', '-fblocks']
    frameworks = [v for name in ('Foundation', 'AVFoundation', 'QuartzCore', 'CoreMedia', 'CoreVideo') for v in ('-framework', name)]
    generator = directory / 'generator'
    subprocess.run(base + frameworks + [str(tests / 'make_video_fixture.mm'), '-o', str(generator)], check=True)
    subprocess.run([str(generator), str(path)], check=True, timeout=20)
    playback = pathlib.Path(sys.argv[1]) if len(sys.argv)>1 else classes / 'SPNativePlayback.mm'
    executable = directory / 'local-test'
    subprocess.run(base + ['-DSP_LOCAL_HOME', '-DNSHomeDirectory=SPTestHomeDirectory', '-Wno-arc-performSelector-leaks', '-I', str(classes), '-I', str(tests / 'support'), '-I', str(headers)] + frameworks + [str(playback)] + [str(classes / name) for name in ('SPPlaybackResources.mm', 'SPResourceLoader.mm', 'SPHttpTransport.mm')] + [str(tests / 'paused_session_test.mm'), '-o', str(executable)], check=True)
    subprocess.run([str(executable), str(path)], env={**os.environ, 'DANBO_TEST_HOME':str(alias)}, check=True, timeout=20)
