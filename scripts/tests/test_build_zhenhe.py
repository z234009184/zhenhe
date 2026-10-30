"""只使用临时仓库和构建替身，不发布真实仓库。"""
import datetime
import importlib.util
import io
import json
import os
import re
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch
import zipfile

SPEC = importlib.util.spec_from_file_location('build_zhenhe', Path(__file__).parents[1] / 'build_zhenhe.py')
m = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(m)


class VersionTests(unittest.TestCase):
    def test_daily_and_existing_counter(self):
        day = datetime.date(2026, 9, 29)
        self.assertEqual(m.release_version('1.2.3+26092809', day), '1.2.3+26092901')
        self.assertEqual(m.release_version('1.2.3+26092908', day), '1.2.3+26092908')
        self.assertEqual(m.release_version('1.2.3+26092901', day), '1.2.3+26092901')

    def test_future_version_is_not_downgraded(self):
        with self.assertRaises(m.ReleaseError):
            m.release_version('1.2.3+26093001', datetime.date(2026, 9, 29))

    def test_exclusions_are_narrow(self):
        for name in ['android/.kotlin/sessions/a', 'third_party/p/android/.gradle/lock',
                     'ios/Flutter/Generated.xcconfig', 'android/local.properties', 'x.log']:
            self.assertTrue(m.excluded(name), name)
        for name in ['ios/Runner.xcodeproj/project.pbxproj', 'pubspec.lock',
                     'third_party/p/lib/main.dart', '.github/workflows/build-windows.yml']:
            self.assertFalse(m.excluded(name), name)


class RepositoryFixture(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name) / 'repo'
        self.root.mkdir()
        self.git('init', '-b', 'master')
        self.git('config', 'user.name', 'Test')
        self.git('config', 'user.email', 'test@example.invalid')
        self.write('pubspec.yaml', 'name: zhenhe\nversion: 1.0.2+26092801\n')
        self.write('lib/main.dart', 'old')
        self.write('android/.gradle/cache', 'old cache')
        self.git('add', '.')
        self.git('commit', '-m', 'initial')
        self.repo = m.Repository(self.root)

    def git(self, *args):
        return subprocess.check_output(['git', '-C', str(self.root), *args], stderr=subprocess.DEVNULL).decode().strip()

    def write(self, name, content):
        p = self.root / name
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(content)


class GitTests(RepositoryFixture):
    def test_commit_preserves_staged_cache_and_uses_working_source(self):
        self.write('lib/main.dart', 'staged')
        self.write('android/.gradle/cache', 'new cache')
        self.git('add', '.')
        self.write('lib/main.dart', 'working')
        sha = self.repo.snapshot('1.0.2+26092901')
        self.assertEqual(self.git('show', sha + ':lib/main.dart'), 'working')
        self.assertEqual(self.git('show', sha + ':android/.gradle/cache'), 'old cache')
        self.assertEqual(self.git('diff', '--cached', '--name-only'), 'android/.gradle/cache')
        self.assertEqual((self.root / 'android/.gradle/cache').read_text(), 'new cache')
        self.assertEqual(self.repo.snapshot('1.0.2+26092901'), sha)

    def test_untracked_source_stops_without_committing(self):
        before = self.git('rev-parse', 'HEAD')
        self.write('lib/new.dart', 'new')
        with self.assertRaises(m.ReleaseError):
            self.repo.snapshot('1.0.2+26092901')
        self.assertEqual(self.git('rev-parse', 'HEAD'), before)

    def test_staged_addition_and_deletion(self):
        self.write('lib/new file.dart', 'new')
        self.git('add', 'lib/new file.dart')
        (self.root / 'lib/main.dart').unlink()
        self.repo.snapshot('1.0.2+26092901')
        self.assertEqual(self.git('show', 'HEAD:lib/new file.dart'), 'new')
        self.assertNotIn('lib/main.dart', self.git('ls-tree', '-r', '--name-only', 'HEAD'))

    def test_source_drift_rejected(self):
        sha = self.git('rev-parse', 'HEAD')
        self.write('lib/main.dart', 'changed during build')
        with self.assertRaises(m.ReleaseError):
            self.repo.assert_snapshot(sha)

    def test_upstream_not_default_branch_and_divergence(self):
        remote = Path(self.tmp.name) / 'remote.git'
        subprocess.run(['git', 'init', '--bare', str(remote)], check=True, capture_output=True)
        self.git('remote', 'add', 'origin', str(remote))
        self.git('push', '-u', 'origin', 'master')
        self.assertEqual(self.repo.upstream(), ('master', 'origin', 'refs/heads/master'))
        self.repo.check_remote('origin', 'refs/heads/master')
        old = self.git('rev-parse', 'HEAD')
        self.write('lib/main.dart', 'remote version')
        self.git('add', 'lib/main.dart')
        self.git('commit', '-m', 'remote advanced')
        self.git('push')
        self.git('reset', '--hard', old)  # 仅本测试创建的临时仓库
        with self.assertRaises(m.ReleaseError):
            self.repo.check_remote('origin', 'refs/heads/master')


class ArtifactTests(unittest.TestCase):
    def test_ios_configurations_inherit_flutter_versions(self):
        root = Path(__file__).resolve().parents[2]
        project = (root / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
        settings = re.findall(r'buildSettings = \{(.*?)\n\s*\};', project, re.S)
        runner = [block for block in settings if 'INFOPLIST_FILE = Runner/Info.plist;' in block]
        self.assertEqual(len(runner), 3, '应覆盖 Runner 的 Debug/Profile/Release')
        for block in runner:
            self.assertNotRegex(block, r'(?m)^\s*FLUTTER_BUILD_(NAME|NUMBER)\s*=')
            self.assertIn('CURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)";', block)
            self.assertIn('MARKETING_VERSION = "$(FLUTTER_BUILD_NAME)";', block)
        import plistlib
        with (root / 'ios/Runner/Info.plist').open('rb') as f:
            info = plistlib.load(f)
        self.assertEqual(info['CFBundleShortVersionString'], '$(FLUTTER_BUILD_NAME)')
        self.assertEqual(info['CFBundleVersion'], '$(FLUTTER_BUILD_NUMBER)')

    def test_version_mismatch_reports_actual_and_expected(self):
        import plistlib
        with tempfile.TemporaryDirectory() as temp:
            info = Path(temp) / 'Info.plist'
            info.write_bytes(plistlib.dumps({'CFBundleShortVersionString': '1.0.2', 'CFBundleVersion': '26082001'}))
            release = m.Release(Path(temp))
            release.version = '1.0.2+26092901'
            with self.assertRaisesRegex(m.ReleaseError, r'期望 1\.0\.2\+26092901，实际 1\.0\.2\+26082001'):
                release.check_app_version(info)

    def test_nested_ipa_and_bad_apk(self):
        import plistlib
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            app = root / 'Runner.app'
            app.mkdir()
            (app / 'Info.plist').write_bytes(plistlib.dumps({'CFBundleExecutable': 'Runner'}))
            (app / 'Runner').write_bytes(b'executable')
            ipa = root / 'zhenhe_ios_09-29.ipa'
            m.package_ipa(app, ipa)
            outer = root / 'zhenhe_ios_09-29.ipa.zip'
            with zipfile.ZipFile(outer, 'w') as z:
                z.write(ipa, ipa.name)
            m.validate_artifact('ios', outer)
            with zipfile.ZipFile(outer) as z, zipfile.ZipFile(io.BytesIO(z.read(ipa.name))) as inner:
                self.assertIn('Payload/Runner.app/Runner', inner.namelist())
            bad = root / 'bad.apk'
            with zipfile.ZipFile(bad, 'w') as z:
                z.writestr('AndroidManifest.xml', 'x')
            with self.assertRaises(m.ReleaseError):
                m.validate_artifact('android', bad)


class SimulatedRelease(m.Release):
    """仅替换外部构建/API，使用真实状态、打包、Git 和文件校验逻辑。"""
    def __init__(self, root, output):
        super().__init__(root, output, datetime.date(2026, 9, 29))
        self.version = '1.0.2+26092901'
        self.sha = self.repo.git('rev-parse', 'HEAD')
        self.tag = f'v1.0.2-build26092901-{self.sha[:12]}'
        self.input_digest = 'test-inputs'
        self.github_repo = 'test/zhenhe'
        self.builds = []
        self.commands = []
        self.fail_builds = set()
        self.download_failure = False
        self.runs = {'windows': [], 'linux': []}
        self.ticks = 0
        self.clock = lambda: self.ticks
        self.sleep = self.advance
        self.wait_seconds = 45
        self.start_state()

    def advance(self, seconds):
        self.ticks += seconds

    def assert_inputs(self):
        self.repo.assert_snapshot(self.sha)

    def prepare(self):
        pass

    def api(self, endpoint):
        if endpoint.endswith('/artifacts?per_page=100'):
            return {'artifacts': [{'name': 'windows-installer', 'expired': False},
                                  {'name': 'linux-x64-bundle', 'expired': False}]}
        kind = 'windows' if 'build-windows' in endpoint else 'linux'
        queue = self.runs[kind]
        if not queue:
            return {'workflow_runs': []}
        value = queue.pop(0) if len(queue) > 1 else queue[0]
        if isinstance(value, Exception):
            raise value
        return {'workflow_runs': value}

    def run_value(self, kind='windows', status='completed', conclusion='success', attempt=1, **kwargs):
        return dict({'id': 10 if kind == 'windows' else 20, 'head_sha': self.sha,
                     'head_branch': self.tag, 'event': 'push', 'run_attempt': attempt,
                     'status': status, 'conclusion': conclusion,
                     'path': '.github/workflows/' + self.REMOTE[kind][0],
                     'html_url': 'https://github.com/test/zhenhe/actions/runs/10'}, **kwargs)

    def cmd(self, *args, **kwargs):
        self.commands.append(args)
        if args[:3] == ('gh', 'run', 'download'):
            if self.download_failure:
                raise m.ReleaseError('模拟下载中断')
            target = Path(args[args.index('--dir') + 1])
            kind = 'windows' if 'windows-installer' in args else 'linux'
            self.make_artifact(kind, target / self.REMOTE[kind][2])
        return ''

    def make_artifact(self, kind, target):
        import plistlib
        if kind == 'android':
            with zipfile.ZipFile(target, 'w') as z:
                z.writestr('AndroidManifest.xml', b'manifest')
                for abi in ('armeabi-v7a', 'arm64-v8a', 'x86_64'):
                    z.writestr(f'lib/{abi}/libflutter.so', b'elf')
        elif kind == 'ios':
            inner = io.BytesIO()
            with zipfile.ZipFile(inner, 'w') as z:
                z.writestr('Payload/Runner.app/Info.plist', plistlib.dumps({'CFBundleExecutable': 'Runner'}))
                z.writestr('Payload/Runner.app/Runner', b'mach-o')
            with zipfile.ZipFile(target, 'w') as z:
                z.writestr('test.ipa', inner.getvalue())
        elif kind == 'linux':
            import tarfile
            with tarfile.open(target, 'w:gz') as z:
                info = tarfile.TarInfo('bundle/zhenhe')
                info.size = 3
                z.addfile(info, io.BytesIO(b'elf'))
        else:
            target.write_bytes(b'MZ-test' if kind == 'windows' else b'dmg-test')

    def build(self, kind, temp):
        self.builds.append(kind)
        if kind in self.fail_builds:
            raise m.ReleaseError('模拟构建失败')
        target = temp / self.filename(kind)
        self.make_artifact(kind, target)
        return target


class FlowTests(RepositoryFixture):
    def release(self):
        return SimulatedRelease(self.root, Path(self.tmp.name) / 'output')

    def test_local_partial_failure_resume_and_corruption(self):
        release = self.release()
        release.fail_builds = {'mac_arm64'}
        with self.assertRaises(m.ReleaseError):
            release.build_local()
        self.assertTrue(release.cached('android'))
        self.assertTrue(release.cached('ios'))
        release2 = self.release()
        release2.build_local()
        self.assertEqual(release2.builds, ['mac_arm64'])
        (release2.output / release2.filename('android')).write_bytes(b'corrupted')
        release2.builds.clear()
        release2.build_local()
        self.assertEqual(release2.builds, ['android'])

    def test_code_change_invalidates_prior_batch(self):
        first = self.release()
        first.build_local()
        self.write('lib/main.dart', 'new version')
        self.repo.snapshot('1.0.2+26092901')
        second = self.release()
        self.assertNotEqual(first.tag, second.tag)
        self.assertEqual(first.version, second.version)
        self.assertFalse(second.cached('android'))
        second.build_local()
        self.assertEqual(second.builds, list(second.LOCAL))

    def test_wrong_remote_tasks_are_ignored(self):
        release = self.release()
        right = release.run_value()
        wrong = [dict(right, head_sha='wrong'), dict(right, head_branch='other'),
                 dict(right, path='.github/workflows/other.yml'), dict(right, event='workflow_dispatch')]
        release.runs['windows'] = [wrong]
        self.assertIsNone(release.find_run('windows'))
        self.assertFalse(release.state['runs'])
        release.runs['windows'] = [wrong + [right]]
        self.assertEqual(release.find_run('windows')['id'], 10)

    def test_failed_run_rerun_waits_for_new_attempt(self):
        release = self.release()
        failed = release.run_value(conclusion='failure')
        release.runs['windows'] = [[failed], [failed],
                                  [release.run_value(status='in_progress', conclusion=None, attempt=2)],
                                  [release.run_value(attempt=2)]]
        release.wait_seconds = 90
        release.collect_windows()
        self.assertTrue(release.cached('windows'))
        self.assertEqual(sum(c[:3] == ('gh', 'run', 'rerun') for c in release.commands), 1)
        self.assertEqual(release.state['runs']['windows']['attempt'], 2)

    def test_download_retry_does_not_rebuild_or_rerun(self):
        release = self.release()
        release.runs['windows'] = [[release.run_value()]]
        release.download_failure = True
        with self.assertRaises(m.ReleaseError):
            release.collect_windows()
        self.assertFalse(release.cached('windows'))
        second = self.release()
        second.runs['windows'] = [[second.run_value()]]
        second.collect_windows()
        self.assertEqual(second.builds, [])
        self.assertFalse(any(c[:3] == ('gh', 'run', 'rerun') for c in second.commands))

    def test_new_run_failure_and_timeout(self):
        release = self.release()
        release.runs['windows'] = [[release.run_value(status='in_progress', conclusion=None)],
                                  [release.run_value(conclusion='failure')]]
        with self.assertRaises(m.ReleaseError):
            release.collect_windows()
        self.assertFalse(any(c[:3] == ('gh', 'run', 'rerun') for c in release.commands))
        release.runs['windows'] = []
        with self.assertRaisesRegex(m.ReleaseError, '两小时'):
            release.collect_windows()

    def test_linux_failure_running_missing_and_api_error_are_nonblocking(self):
        for status, conclusion in [('completed', 'failure'), ('in_progress', None), ('queued', None)]:
            release = self.release()
            release.runs['linux'] = [[release.run_value('linux', status, conclusion)]]
            release.collect_linux()
            self.assertFalse(release.cached('linux'))
        release.runs['linux'] = [m.ReleaseError('API 不可用')]
        release.collect_linux()
        release.runs['linux'] = []
        release.collect_linux()

    def test_linux_malformed_api_and_missing_artifact_are_nonblocking(self):
        release = self.release()
        with patch.object(release, 'api', return_value={}):
            release.collect_linux()
        release.runs['linux'] = [[release.run_value('linux')]]
        with patch.object(release, 'remote_artifact_available', return_value=False):
            release.collect_linux()
        self.assertFalse(release.cached('linux'))

    def test_toolchain_change_invalidates_cached_artifacts(self):
        release = self.release()
        release.build_local()
        release.input_digest = 'different-toolchain'
        release.start_state()
        self.assertFalse(release.cached('android'))

    def test_tag_collision_is_not_overwritten(self):
        release = self.release()
        remote = Path(self.tmp.name) / 'remote.git'
        subprocess.run(['git', 'init', '--bare', str(remote)], check=True, capture_output=True)
        self.git('remote', 'add', 'origin', str(remote))
        self.git('push', '-u', 'origin', 'master')
        self.write('lib/main.dart', 'another commit')
        self.repo.snapshot(release.version)
        other = self.git('rev-parse', 'HEAD')
        self.git('tag', release.tag, other)
        self.git('push', 'origin', release.tag)
        self.git('reset', '--hard', release.sha)  # 仅临时测试仓库
        self.git('tag', '-d', release.tag)
        release.branch, release.remote, release.ref = release.repo.upstream()
        with self.assertRaisesRegex(m.ReleaseError, '远程同名标签'):
            release.push()
        self.assertIn(other, self.git('ls-remote', 'origin', 'refs/tags/' + release.tag))

    def test_linux_download_later(self):
        release = self.release()
        release.runs['linux'] = [[release.run_value('linux', 'in_progress', None)]]
        release.collect_linux()
        release.runs['linux'] = [[release.run_value('linux')]]
        release.collect_linux()
        self.assertTrue(release.cached('linux'))

    def test_overall_success_with_linux_failure(self):
        release = self.release()
        release.runs['windows'] = [[release.run_value()]]
        release.runs['linux'] = [[release.run_value('linux', conclusion='failure')]]
        with patch.object(release, 'push') as push:
            release.execute()
        push.assert_called_once()
        self.assertTrue(all(release.cached(k) for k in (*release.LOCAL, 'windows')))
        self.assertFalse(release.cached('linux'))

    def test_no_push_after_local_failure(self):
        release = self.release()
        release.fail_builds = {'android'}
        with patch.object(release, 'push') as push, self.assertRaises(m.ReleaseError):
            release.execute()
        push.assert_not_called()

    def test_atomic_push_tag_reuse_and_failure_preserves_results(self):
        remote = Path(self.tmp.name) / 'remote.git'
        subprocess.run(['git', 'init', '--bare', str(remote)], check=True, capture_output=True)
        self.git('remote', 'add', 'origin', str(remote))
        self.git('push', '-u', 'origin', 'master')
        release = self.release()
        release.branch, release.remote, release.ref = release.repo.upstream()
        release.build_local()
        release.push()
        release.push()
        self.assertEqual(self.git('tag', '--list'), release.tag)
        self.assertIn(release.sha, self.git('ls-remote', 'origin', 'refs/tags/' + release.tag))
        with patch.object(release.repo, 'check_remote', side_effect=m.ReleaseError('断网')):
            with self.assertRaises(m.ReleaseError):
                release.push()
        self.assertTrue(release.cached('android'))

    def test_dry_run_does_not_write(self):
        remote = Path(self.tmp.name) / 'remote.git'
        subprocess.run(['git', 'init', '--bare', str(remote)], check=True, capture_output=True)
        self.git('remote', 'add', 'origin', str(remote))
        self.git('push', '-u', 'origin', 'master')
        output = Path(self.tmp.name) / 'dry-output'
        release = m.Release(self.root, output, datetime.date(2026, 9, 29))
        before = (self.root / 'pubspec.yaml').read_bytes()
        head = self.git('rev-parse', 'HEAD')
        with patch.object(release, 'cmd', side_effect=AssertionError('不可调用构建命令')):
            release.preflight(dry_run=True)
        self.assertEqual((self.root / 'pubspec.yaml').read_bytes(), before)
        self.assertEqual(self.git('rev-parse', 'HEAD'), head)
        self.assertFalse(output.exists())

    def test_lock_released_after_failure(self):
        lock = Path(self.tmp.name) / 'lock'
        with m.release_lock(lock):
            with self.assertRaises(m.ReleaseError):
                with m.release_lock(lock):
                    pass
        with m.release_lock(lock):
            pass


class BuildCommandTests(RepositoryFixture):
    def test_native_builder_flags_and_ipa_structure(self):
        import plistlib
        release = m.Release(self.root, Path(self.tmp.name) / 'output')
        release.version = '1.0.2+26092901'
        release.date = '09-29'
        release.flutter = ['fvm', 'flutter']
        calls = []
        def fake(*args, **kwargs):
            calls.append(args)
            if args[:4] == ('fvm', 'flutter', 'build', 'apk'):
                path = self.root / 'build/app/outputs/flutter-apk/app-release.apk'
                path.parent.mkdir(parents=True, exist_ok=True)
                with zipfile.ZipFile(path, 'w') as z:
                    z.writestr('AndroidManifest.xml', 'x')
                    for abi in ('armeabi-v7a', 'arm64-v8a', 'x86_64'):
                        z.writestr(f'lib/{abi}/libflutter.so', 'x')
            if args[:4] == ('fvm', 'flutter', 'build', 'ios'):
                app = self.root / 'build/ios/iphoneos/Runner.app'
                app.mkdir(parents=True)
                (app / 'Info.plist').write_bytes(plistlib.dumps({
                    'CFBundleExecutable': 'Runner', 'CFBundleVersion': '26092901',
                    'CFBundleShortVersionString': '1.0.2'}))
                (app / 'Runner').write_bytes(b'fake-mach-o')
            return ''
        release.cmd = fake
        with tempfile.TemporaryDirectory() as temp:
            apk = release.build('android', Path(temp))
            m.validate_artifact('android', apk)
            ipa = release.build('ios', Path(temp))
            m.validate_artifact('ios', ipa)
        android = next(c for c in calls if 'apk' in c)
        ios = next(c for c in calls if 'ios' in c)
        self.assertNotIn('--split-per-abi', android)
        self.assertNotIn('--no-pub', android)
        self.assertIn('--release', android)
        self.assertIn('--no-codesign', ios)
        self.assertIn('--release', ios)
        self.assertNotIn('--no-pub', ios)

    def test_release_configuration_precedes_snapshot(self):
        release = m.Release(self.root)
        release.flutter = ['fvm', 'flutter']
        with patch.object(release, 'cmd') as cmd:
            release.prepare_platform_configs()
        calls = [c.args for c in cmd.call_args_list]
        self.assertEqual([c[3] for c in calls], ['apk', 'macos', 'ios'])
        for call in calls:
            self.assertIn('--release', call)
            self.assertIn('--config-only', call)
            self.assertNotIn('--no-pub', call)

    def test_generated_build_fields_do_not_change_input_digest(self):
        release = m.Release(self.root)
        release.toolchain = {'flutter': '3.44.9'}
        self.write('android/local.properties', 'sdk.dir=/sdk\nflutter.sdk=/flutter\nflutter.buildMode=debug\nflutter.versionName=1.0.2\nflutter.versionCode=26092801\n')
        self.write('ios/Flutter/Generated.xcconfig', 'FLUTTER_BUILD_NUMBER=26092801\n')
        self.write('macos/Flutter/ephemeral/Flutter-Generated.xcconfig', 'FLUTTER_BUILD_NUMBER=26092801\n')
        before = release.local_input_digest()
        self.write('android/local.properties', '# Flutter 更新了输出\nflutter.versionCode=26092901\nflutter.sdk=/flutter\nsdk.dir=/sdk\nflutter.buildMode=release\nflutter.versionName=1.0.2\n')
        self.write('ios/Flutter/Generated.xcconfig', 'FLUTTER_BUILD_NUMBER=26092901\n')
        self.write('macos/Flutter/ephemeral/Flutter-Generated.xcconfig', 'FLUTTER_BUILD_NUMBER=26092901\n')
        self.assertEqual(release.local_input_digest(), before)
        self.write('android/local.properties', 'sdk.dir=/another-sdk\nflutter.sdk=/flutter\n')
        self.assertNotEqual(release.local_input_digest(), before)

    def test_signing_and_custom_properties_still_invalidate_inputs(self):
        release = m.Release(self.root)
        release.toolchain = {'flutter': '3.44.9'}
        self.write('android/local.properties', 'sdk.dir=/sdk\ncustom.option=one\n')
        self.write('android/key.properties', 'test-only-placeholder=one\n')
        before = release.local_input_digest()
        self.write('android/key.properties', 'test-only-placeholder=two\n')
        self.assertNotEqual(release.local_input_digest(), before)
        before = release.local_input_digest()
        self.write('android/local.properties', 'sdk.dir=/sdk\ncustom.option=two\n')
        self.assertNotEqual(release.local_input_digest(), before)

    def test_android_failure_with_generated_changes_continues_other_platforms(self):
        release = SimulatedRelease(self.root, Path(self.tmp.name) / 'output')
        release.toolchain = {'flutter': '3.44.9'}
        self.write('android/local.properties', 'sdk.dir=/sdk\nflutter.buildMode=debug\n')
        release.input_digest = release.local_input_digest()
        release.assert_inputs = lambda: m.Release.assert_inputs(release)
        build = release.build
        def fail_android(kind, temp):
            if kind == 'android':
                self.write('android/local.properties', 'sdk.dir=/sdk\nflutter.buildMode=release\nflutter.versionCode=26092901\n')
                raise m.ReleaseError('模拟 Android 编译失败')
            return build(kind, temp)
        release.build = fail_android
        with self.assertRaisesRegex(m.ReleaseError, '本地平台失败：android'):
            release.build_local()
        self.assertEqual(release.builds, ['mac_arm64', 'mac_intel_x64', 'ios'])
        self.assertTrue(release.cached('ios'))

    def test_both_macos_architectures_and_verification(self):
        import plistlib
        release = m.Release(self.root, Path(self.tmp.name) / 'output')
        release.version = '1.0.2+26092901'
        release.flutter = ['fvm', 'flutter']
        calls = []
        active_arch = ['arm64']
        def fake(*args, **kwargs):
            calls.append(args)
            if args[0] == 'xcodebuild':
                active_arch[0] = next(a.split('=')[1] for a in args if str(a).startswith('ARCHS='))
                app = self.root / 'build/macos/Build/Products/Release/zhenhe.app/Contents'
                (app / 'MacOS').mkdir(parents=True)
                (app / 'MacOS/zhenhe').write_bytes(b'fake-mach-o')
                (app / 'Info.plist').write_bytes(plistlib.dumps({
                    'CFBundleExecutable': 'zhenhe', 'CFBundleVersion': '26092901',
                    'CFBundleShortVersionString': '1.0.2'}))
            if args[0] == 'lipo':
                return active_arch[0]
            if args[0] == 'ditto':
                import shutil
                shutil.copytree(args[1], args[2])
            if args[:2] == ('hdiutil', 'create'):
                Path(args[-1]).write_bytes(b'fake-dmg')
            return ''
        release.cmd = fake
        for kind in ('mac_arm64', 'mac_intel_x64'):
            with tempfile.TemporaryDirectory() as temp:
                self.assertTrue(release.build(kind, Path(temp)).exists())
        self.assertTrue(any('ARCHS=arm64' in c for c in calls))
        self.assertTrue(any('ARCHS=x86_64' in c for c in calls))
        self.assertEqual(sum(c[:2] == ('codesign', '--verify') for c in calls), 2)
        self.assertEqual(sum(c[:2] == ('hdiutil', 'verify') for c in calls), 2)

    def test_invalid_result_does_not_replace_prior_file(self):
        release = SimulatedRelease(self.root, Path(self.tmp.name) / 'output')
        release.build_local()
        previous = (release.output / release.filename('android')).read_bytes()
        bad = Path(self.tmp.name) / 'bad.apk'
        bad.write_bytes(b'broken')
        with self.assertRaises(m.ReleaseError):
            release.publish_artifact('android', bad)
        self.assertEqual((release.output / release.filename('android')).read_bytes(), previous)

    def test_stale_output_not_reported_as_current(self):
        release = SimulatedRelease(self.root, Path(self.tmp.name) / 'output')
        (release.output / 'zhenhe_android_old.apk').write_bytes(b'old')
        with patch('sys.stdout', new_callable=io.StringIO) as output:
            release.summary()
        self.assertIn('旧文件，不属于本批次', output.getvalue())

    def test_generated_cache_changes_do_not_invalidate_snapshot(self):
        release = SimulatedRelease(self.root, Path(self.tmp.name) / 'output')
        self.write('android/.gradle/cache', 'changed by Gradle')
        release.assert_inputs()
        self.write('ios/Runner.xcodeproj/project.pbxproj', 'new project')
        with self.assertRaises(m.ReleaseError):
            release.assert_inputs()

    def test_shell_entry_works_outside_project(self):
        import shutil
        scripts = self.root / 'scripts'
        scripts.mkdir()
        for name in ('build-zhenhe.sh', 'build_zhenhe.py'):
            shutil.copy2(Path(__file__).parents[1] / name, scripts / name)
        self.git('add', 'scripts')
        self.git('commit', '-m', 'test script')
        self.git('config', 'branch.master.remote', 'origin')
        self.git('config', 'branch.master.merge', 'refs/heads/master')
        result = subprocess.run(['bash', str(scripts / 'build-zhenhe.sh'), '--dry-run'],
                                cwd=self.tmp.name, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn('预演', result.stdout)
        self.assertEqual(self.git('status', '--porcelain'), '')

    def test_lock_is_released_on_exception(self):
        lock = Path(self.tmp.name) / 'lock'
        with self.assertRaises(ValueError):
            with m.release_lock(lock):
                raise ValueError('模拟中断')
        with m.release_lock(lock):
            pass


if __name__ == '__main__':
    unittest.main()
