"""Mac上的生产AVPlayer会话回归，替代Flutter、iOS刷新时钟与黑盒C边界。"""
import pathlib
import subprocess

root = pathlib.Path(__file__).resolve().parents[2]
classes = root / 'ios/Classes'
headers = root / 'ios/Frameworks/ShortplayCrypto.xcframework/ios-arm64/Headers'
tests = root / 'test/ios'
base = ['clang++', '-std=c++17', '-fobjc-arc', '-fblocks']
frameworks = [value for name in ('Foundation', 'AVFoundation', 'QuartzCore', 'CoreMedia', 'CoreVideo')
              for value in ('-framework', name)]
fixture = '/tmp/danbo-step6-video-fixture-generator'
subprocess.run(base + frameworks + [str(tests / 'make_video_fixture.mm'), '-o', fixture], check=True)
subprocess.run([fixture], check=True, timeout=20)
out = '/tmp/danbo-step6-paused-session-test'
subprocess.run(base + ['-Wno-arc-performSelector-leaks', '-I', str(tests / 'support'), '-I', str(headers)]
               + frameworks + [str(classes / name) for name in ('SPNativePlayback.mm', 'SPPlaybackResources.mm', 'SPResourceLoader.mm', 'SPHttpTransport.mm')]
               + [str(tests / 'paused_session_test.mm'), '-o', out], check=True)
subprocess.run([out], check=True, timeout=20)
