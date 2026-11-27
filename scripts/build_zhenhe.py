#!/usr/bin/env python3
"""帧盒文音发布编排；仅用标准库，正式副作用集中于 main 的非预演分支。"""
import argparse
from contextlib import contextmanager
import datetime
import fcntl
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import plistlib
import re
import shutil
import signal
import stat
import subprocess
import tarfile
import tempfile
import time
from urllib.parse import urlparse
import zipfile


class ReleaseError(Exception):
    pass


def say(message):
    print(message, flush=True)


def command(args, cwd, env=None, stream=False, timeout=None):
    child_env = dict(os.environ, GIT_OPTIONAL_LOCKS='0')
    if env:
        child_env.update(env)
    with subprocess.Popen([str(a) for a in args], cwd=cwd, env=child_env,
                          stdout=None if stream else subprocess.PIPE,
                          stderr=None if stream else subprocess.PIPE,
                          start_new_session=True) as process:
        try:
            stdout, _ = process.communicate(timeout=timeout)
        except BaseException as exc:
            # 停止整组子进程，避免中断后 Xcode/Flutter 仍写构建目录。
            try:
                os.killpg(process.pid, signal.SIGTERM)
                process.wait(timeout=5)
            except subprocess.TimeoutExpired:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
            except ProcessLookupError:
                pass
            if isinstance(exc, subprocess.TimeoutExpired):
                raise ReleaseError(f'{Path(args[0]).name} 操作超时') from None
            raise
    if process.returncode:
        # 网络响应与构建配置可能带凭据，不将完整命令或捕获输出写入错误/状态。
        raise ReleaseError(f'{Path(args[0]).name} 操作失败（退出码 {process.returncode}）')
    return '' if stream else stdout.decode('utf-8', errors='replace').rstrip('\n')


def digest(path):
    h = hashlib.sha256()
    with Path(path).open('rb') as f:
        for block in iter(lambda: f.read(1024 * 1024), b''):
            h.update(block)
    return h.hexdigest()


def atomic_json(path, value):
    temp = path.with_suffix('.tmp')
    temp.write_text(json.dumps(value, ensure_ascii=False, indent=2) + '\n')
    os.replace(temp, path)


def release_version(current, day):
    match = re.fullmatch(r'(\d+\.\d+\.\d+)(?:\+(\d+))?', current)
    if not match:
        raise ReleaseError('pubspec 版本须为 主版本+数字构建号')
    major, old = match.groups()
    prefix = day.strftime('%y%m%d')
    number = prefix + '01'
    if old and len(old) == 8 and old.startswith(prefix):
        number = old
    elif old and int(old) > int(number):
        raise ReleaseError('当前构建号大于日期构建号，已停止以避免降级；请检查系统日期和版本')
    return major + '+' + number


def excluded(name):
    """明确排除缓存和本机配置，不排除插件源码、lockfile、平台工程。"""
    p = PurePosixPath(name)
    if any(part in {'.git', '.gradle', '.kotlin', '.dart_tool', '.fvm',
                    'build', '.build', '.buildlog', 'Pods', '.symlinks',
                    'ephemeral', '__pycache__'} for part in p.parts):
        return True
    return (p.name in {'.DS_Store', 'local.properties', 'key.properties',
                       'Generated.xcconfig', 'Flutter-Generated.xcconfig',
                       'flutter_export_environment.sh', '.flutter-plugins',
                       '.flutter-plugins-dependencies', '.last_build_id'}
            or p.name.startswith('.env') or p.suffix.lower() in
            {'.log', '.jks', '.keystore', '.p12', '.mobileprovision', '.pyc'})


class Repository:
    def __init__(self, root):
        self.root = Path(root)

    def git(self, *args, env=None):
        return command(['git', *args], self.root, env=env, timeout=120)

    def paths(self, *args):
        return [p for p in self.git(*args, '-z').split('\0') if p]

    def changes(self):
        return [p for p in self.paths('diff', '--name-only', '--no-renames', 'HEAD') if not excluded(p)]

    def check_inputs(self):
        for marker in ('MERGE_HEAD', 'CHERRY_PICK_HEAD', 'REVERT_HEAD', 'rebase-merge', 'rebase-apply'):
            path = Path(self.git('rev-parse', '--git-path', marker))
            if not path.is_absolute():
                path = self.root / path
            if path.exists():
                raise ReleaseError('Git 合并、变基或拣选尚未结束，请先处理')
        if self.git('diff', '--name-only', '--diff-filter=U'):
            raise ReleaseError('存在 Git 冲突，请先处理')
        unknown = [p for p in self.paths('ls-files', '--others', '--exclude-standard') if not excluded(p)]
        if unknown:
            raise ReleaseError('存在未跟踪文件，请先用 git add 明确纳入发布或加入忽略规则：\n  ' + '\n  '.join(unknown))
        # 子模块无法由父仓库发布其未提交内容。
        if any(line.startswith(('-', '+', 'U')) for line in self.git('submodule', 'status').splitlines()):
            raise ReleaseError('子模块状态未就绪，请先处理')

    def upstream(self):
        branch = self.git('symbolic-ref', '--quiet', '--short', 'HEAD')
        remote = self.git('config', '--get', f'branch.{branch}.remote')
        ref = self.git('config', '--get', f'branch.{branch}.merge')
        if remote == '.' or not ref.startswith('refs/heads/'):
            raise ReleaseError('当前分支需要真实远程上游，不使用远程默认分支代替')
        return branch, remote, ref

    def check_remote(self, remote, ref):
        rows = self.git('ls-remote', '--heads', remote, ref).splitlines()
        if len(rows) != 1:
            raise ReleaseError('未找到上游远程分支')
        remote_sha = rows[0].split()[0]
        try:
            self.git('merge-base', '--is-ancestor', remote_sha, 'HEAD')
        except ReleaseError:
            raise ReleaseError('上游存在本地未包含的提交；请先自行同步，脚本不会合并或强推') from None

    def snapshot(self, version):
        self.check_inputs()
        paths = self.changes()
        if paths:
            say('自动提交业务文件：\n  ' + '\n  '.join(paths))
            with tempfile.TemporaryDirectory(prefix='zhenhe-index-') as temp:
                env = {'GIT_INDEX_FILE': str(Path(temp) / 'index')}
                self.git('read-tree', 'HEAD', env=env)
                # 分批传显式路径，支持空格/删除文件，不提交用户索引里的缓存。
                for start in range(0, len(paths), 100):
                    self.git('add', '--', *paths[start:start + 100], env=env)
                self.git('commit', '-m', f'chore(release): {version}', env=env)
            for start in range(0, len(paths), 100):
                self.git('reset', '-q', 'HEAD', '--', *paths[start:start + 100])
        return self.git('rev-parse', 'HEAD')

    def assert_snapshot(self, sha):
        self.check_inputs()
        if self.git('rev-parse', 'HEAD') != sha or self.changes():
            raise ReleaseError('构建期间源码或工程发生变化，已停止发布；检查变更后重新执行以建立一致快照')


@contextmanager
def release_lock(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open('a+') as handle:
        try:
            fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise ReleaseError('已有打包进程正在运行') from None
        try:
            yield
        finally:
            fcntl.flock(handle, fcntl.LOCK_UN)


def package_ipa(app, target):
    """保留可执行权限和符号链接，将真机 .app 放在标准 Payload 下。"""
    with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as archive:
        for path in sorted([app, *app.rglob('*')]):
            name = 'Payload/' + path.relative_to(app.parent).as_posix()
            if path.is_symlink():
                info = zipfile.ZipInfo(name)
                info.create_system = 3
                info.external_attr = (stat.S_IFLNK | 0o777) << 16
                archive.writestr(info, os.readlink(path))
            else:
                archive.write(path, name)


def validate_artifact(kind, path):
    path = Path(path)
    if not path.is_file() or path.stat().st_size == 0:
        raise ReleaseError(f'{kind} 产物不存在或为空')
    try:
        if kind == 'android':
            with zipfile.ZipFile(path) as z:
                names = set(z.namelist())
                required = {'AndroidManifest.xml'} | {f'lib/{abi}/libflutter.so' for abi in
                                                      ('armeabi-v7a', 'arm64-v8a', 'x86_64')}
                if not required <= names or z.testzip():
                    raise ReleaseError('APK 缺少通用架构或压缩内容损坏')
        elif kind == 'ios':
            with zipfile.ZipFile(path) as outer:
                names = outer.namelist()
                if len(names) != 1 or not names[0].endswith('.ipa') or outer.testzip():
                    raise ReleaseError('iOS ZIP 必须只包含一个 IPA')
                with outer.open(names[0]) as source, tempfile.TemporaryFile() as temp:
                    shutil.copyfileobj(source, temp)
                    temp.seek(0)
                    with zipfile.ZipFile(temp) as inner:
                        plists = [n for n in inner.namelist() if re.fullmatch(r'Payload/[^/]+\.app/Info.plist', n)]
                        if len(plists) != 1 or inner.testzip():
                            raise ReleaseError('IPA Payload 结构无效')
                        info = plistlib.loads(inner.read(plists[0]))
                        executable = plists[0].rsplit('/', 1)[0] + '/' + info['CFBundleExecutable']
                        if executable not in inner.namelist():
                            raise ReleaseError('IPA 缺少主程序')
        elif kind == 'windows':
            with path.open('rb') as f:
                if f.read(2) != b'MZ':
                    raise ReleaseError('Windows 产物不是 EXE')
        elif kind == 'linux':
            with tarfile.open(path, 'r:gz') as archive:
                if not any(n.rstrip('/') == 'bundle/zhenhe' for n in archive.getnames()):
                    raise ReleaseError('Linux 产物缺少主程序')
    except (zipfile.BadZipFile, tarfile.TarError, KeyError, plistlib.InvalidFileException) as exc:
        raise ReleaseError(f'{kind} 产物结构校验失败（{type(exc).__name__}）') from None


class Release:
    LOCAL = ('android', 'mac_arm64', 'mac_intel_x64', 'ios')
    REMOTE = {'windows': ('build-windows.yml', 'windows-installer', 'Zhenhe_Setup.exe'),
              'linux': ('build-linux.yml', 'linux-x64-bundle', 'zhenhe_linux_x64.tar.gz')}
    # Release 附件名；Actions artifact 配额受限时以 release 作为产物来源。
    RELEASE_ASSETS = {'windows': 'zhenhe_windows_x64.exe',
                      'linux': 'zhenhe_linux_x64.tar.gz'}

    def __init__(self, root, output_base=None, today=None):
        self.root = Path(root).resolve()
        self.repo = Repository(self.root)
        self.day = today or datetime.datetime.now().astimezone().date()
        self.date = self.day.strftime('%m-%d')
        self.output = (Path(output_base) if output_base else Path.home() / 'Downloads/帧盒文音安装包') / self.date
        self.state = {'artifacts': {}, 'runs': {}}
        self.state_path = None
        self.env = {}
        self.wait_seconds = 7200
        self.poll_seconds = 15
        self.clock = time.monotonic
        self.sleep = time.sleep
        self.sha = None
        self.flutter = ['fvm', 'flutter'] if shutil.which('fvm') else ['flutter']

    def cmd(self, *args, stream=False, timeout=None):
        return command(args, self.root, env=self.env, stream=stream, timeout=timeout)

    def api(self, endpoint):
        return json.loads(self.cmd('gh', 'api', endpoint, timeout=60))

    def filename(self, kind):
        ext = {'android': 'apk', 'ios': 'ipa.zip', 'windows': 'exe', 'linux': 'tar.gz'}
        label = {'windows': 'windows_x64', 'linux': 'linux_x64'}.get(kind, kind)
        return f'zhenhe_{label}_{self.date}.{ext.get(kind, "dmg")}'

    def preflight(self, dry_run=False):
        pubspec = (self.root / 'pubspec.yaml').read_text()
        match = re.search(r'^version:\s*([^\s#]+)', pubspec, re.M)
        if not match:
            raise ReleaseError('未找到 pubspec version')
        self.version = release_version(match[1], self.day)
        self.branch, self.remote, self.ref = self.repo.upstream()
        say(f'日期：{self.day}；版本：{self.version}\n上游：{self.remote}/{self.ref.removeprefix("refs/heads/")}\n输出：{self.output}')
        say('流程：提交快照 → Android / Mac arm64 / Mac Intel / iOS → 推送标签 → Windows → 尽力收集 Linux')
        if dry_run:
            say('预演：不会更新版本、安装依赖、构建、提交或推送。')
            say('拟提交业务文件：\n  ' + '\n  '.join(self.repo.changes() or ['（仅在版本需要更新时提交版本）']))
            self.repo.check_inputs()
            return
        if platform.system() != 'Darwin':
            raise ReleaseError('完整打包需要 macOS 主机')
        for tool in (self.flutter[0], 'gh', 'git', 'xcodebuild', 'hdiutil', 'codesign', 'lipo', 'ditto', 'xcrun'):
            if not shutil.which(tool):
                raise ReleaseError(f'缺少工具：{tool}')
        self.repo.check_inputs()
        self.repo.check_remote(self.remote, self.ref)
        push_urls = self.repo.git('remote', 'get-url', '--push', '--all', self.remote).splitlines()
        if len(push_urls) != 1:
            raise ReleaseError('上游必须只有一个推送地址，避免意外发布到多个仓库')
        remote_url = push_urls[0]
        if self.repo.git('remote', 'get-url', self.remote) != remote_url:
            raise ReleaseError('上游读取和推送地址不一致，请统一后执行')
        match = re.fullmatch(r'(?:git@github\.com:|https://github\.com/|ssh://git@github\.com/)([^/]+/[^/]+?)(?:\.git)?', remote_url)
        if not match:
            raise ReleaseError('上游推送地址必须是 github.com 仓库且不得在 URL 中嵌入凭据')
        self.github_repo = match[1]
        repo_info = self.api(f'repos/{self.github_repo}')
        if not repo_info.get('permissions', {}).get('push'):
            raise ReleaseError('GitHub CLI 未登录或缺少该仓库推送权限')
        self.api(f'repos/{self.github_repo}/actions/workflows/build-windows.yml')
        # Linux 工作流不可访问也属于可选失败，在收集阶段给出提示。
        configured = json.loads((self.root / '.fvmrc').read_text())['flutter']
        actual = json.loads(self.cmd(*self.flutter, '--version', '--machine'))
        if actual['frameworkVersion'] != configured:
            raise ReleaseError('Flutter 版本与 .fvmrc 不一致，请先安装项目固定版本')
        self.toolchain = {'flutter': actual, 'xcode': self.cmd('xcodebuild', '-version'),
                          'machine': platform.machine()}

    def prepare(self):
        pubspec = self.root / 'pubspec.yaml'
        pubspec.write_text(re.sub(r'(?m)^version:.*$', f'version: {self.version}', pubspec.read_text()))
        sdk = self.root / '.fvm/flutter_sdk'
        if not sdk.exists():
            sdk = Path(shutil.which('flutter') or '').resolve().parent.parent
        if not (sdk / 'bin/flutter').exists():
            raise ReleaseError('未找到 Flutter SDK；请先执行 fvm use 或检查 PATH')
        properties = self.root / 'android/local.properties'
        content = properties.read_text() if properties.exists() else ''
        line = f'flutter.sdk={sdk.resolve()}'
        content = re.sub(r'(?m)^flutter.sdk=.*$', line, content) if re.search(r'(?m)^flutter.sdk=', content) else content.rstrip() + '\n' + line + '\n'
        properties.write_text(content)
        proxy = next((os.environ[k] for k in ('HTTPS_PROXY', 'https_proxy', 'HTTP_PROXY', 'http_proxy', 'ALL_PROXY', 'all_proxy') if os.environ.get(k)), '')
        if proxy:
            parsed = urlparse(proxy if '://' in proxy else 'http://' + proxy)
            if parsed.hostname:
                port = parsed.port or (1080 if parsed.scheme.startswith('socks') else 443 if parsed.scheme == 'https' else 80)
                prefixes = ('socksProxy',) if parsed.scheme.startswith('socks') else ('http.proxy', 'https.proxy')
                flags = ' '.join(f'-D{p}Host={parsed.hostname} -D{p}Port={port}' for p in prefixes)
                self.env['GRADLE_OPTS'] = os.environ.get('GRADLE_OPTS', '') + ' ' + flags
        say('准备依赖（保留构建缓存）')
        self.cmd(*self.flutter, 'pub', 'get', stream=True)
        self.prepare_platform_configs()
        self.sha = self.repo.snapshot(self.version)
        self.repo.assert_snapshot(self.sha)
        self.tag = f'v{self.version.replace("+", "-build")}-{self.sha[:12]}'
        self.input_digest = self.local_input_digest()
        self.start_state()

    def prepare_platform_configs(self):
        # Flutter 3.44 的 --no-pub 也跳过 Release 插件注册生成，不能在
        # 普通 pub get 后直接使用，否则 Android 会残留 integration_test。
        # 所有平台的配置/迁移先由 Flutter 正式命令生成，再提交发布快照。
        self.cmd(*self.flutter, 'build', 'apk', '--release', '--config-only', stream=True)
        self.cmd(*self.flutter, 'build', 'macos', '--release', '--config-only', stream=True)
        self.cmd(*self.flutter, 'build', 'ios', '--release', '--config-only', '--no-codesign', stream=True)

    def local_input_digest(self):
        h = hashlib.sha256(json.dumps(self.toolchain, sort_keys=True).encode())
        # local.properties 混合了人工输入与 Flutter 生成输出。
        # 版本/模式由本批次版本和 Release 命令决定，不能作为不可变输入；
        # SDK 和自定义配置继续参与校验，忽略注释、行序等非语义变化。
        properties = self.root / 'android/local.properties'
        values = {}
        if properties.is_file():
            for line in properties.read_text().splitlines():
                line = line.strip()
                if not line or line.startswith(('#', '!')):
                    continue
                key, separator, value = line.partition('=')
                key = key.strip()
                if key not in {'flutter.buildMode', 'flutter.versionName', 'flutter.versionCode'}:
                    values[key] = value.strip() if separator else ''
        h.update(json.dumps(values, sort_keys=True).encode())
        # 本机签名/SDK 等不提交的输入只记录摘要，绝不记录其内容。
        # Apple Generated.xcconfig 也是生成输出，其来源工程文件由 Git 快照校验。
        paths = [self.root / 'android/key.properties']
        paths += list((self.root / 'android').rglob('*.jks')) + list((self.root / 'android').rglob('*.keystore'))
        for p in sorted(set(paths)):
            if p.is_file():
                h.update(str(p.relative_to(self.root)).encode())
                h.update(bytes.fromhex(digest(p)))
        # 避免常见构建环境变化被当作同一次构建；摘要不会泄露值。
        for key in ('JAVA_HOME', 'ANDROID_HOME', 'ANDROID_SDK_ROOT', 'DEVELOPER_DIR', 'DART_DEFINES'):
            h.update((key + '=' + os.environ.get(key, '')).encode())
        return h.hexdigest()

    def start_state(self):
        self.output.mkdir(parents=True, exist_ok=True)
        state_dir = self.output / '.build-state'
        state_dir.mkdir(exist_ok=True)
        identity = f'{self.day}-{self.version}-{self.sha}-{self.input_digest}'
        self.state_path = state_dir / (identity + '.json')
        if self.state_path.exists():
            self.state = json.loads(self.state_path.read_text())
        else:
            self.state = {'schema': 1, 'date': str(self.day), 'version': self.version,
                          'sha': self.sha, 'tag': self.tag, 'inputs': self.input_digest,
                          'artifacts': {}, 'runs': {}}
        self.save()

    def save(self):
        atomic_json(self.state_path, self.state)

    def cached(self, kind):
        record = self.state['artifacts'].get(kind, {})
        path = self.output / self.filename(kind)
        try:
            return bool(record.get('sha256') and path.is_file() and digest(path) == record['sha256'])
        except OSError:
            return False

    def publish_artifact(self, kind, source):
        validate_artifact(kind, source)
        os.replace(source, self.output / self.filename(kind))
        path = self.output / self.filename(kind)
        self.state['artifacts'][kind] = {'file': path.name, 'sha256': digest(path), 'size': path.stat().st_size}
        self.save()

    def assert_inputs(self):
        self.repo.assert_snapshot(self.sha)
        if self.local_input_digest() != self.input_digest:
            raise ReleaseError('本机构建配置发生变化，请重新执行以建立新批次')

    def build_local(self):
        failed = []
        for kind in self.LOCAL:
            self.assert_inputs()
            if self.cached(kind):
                say(f'复用已校验产物：{self.filename(kind)}')
                continue
            say(f'开始构建：{kind}')
            try:
                with tempfile.TemporaryDirectory(prefix='.zhenhe-', dir=self.output) as temp:
                    result = self.build(kind, Path(temp))
                    self.assert_inputs()
                    self.publish_artifact(kind, result)
            except (ReleaseError, OSError) as exc:
                failed.append(kind)
                say(f'失败：{kind}，{exc}')
        self.assert_inputs()
        if failed:
            raise ReleaseError('本地平台失败：' + ', '.join(failed) + '；已完成包保留，尚未推送标签')

    def check_app_version(self, info_path):
        with info_path.open('rb') as f:
            info = plistlib.load(f)
        major, number = self.version.split('+')
        actual_major = str(info.get('CFBundleShortVersionString', '缺失'))
        actual_number = str(info.get('CFBundleVersion', '缺失'))
        if actual_major != major or actual_number != number:
            raise ReleaseError(f'应用内部版本与发布版本不一致：期望 {self.version}，实际 {actual_major}+{actual_number}')
        return info

    def build(self, kind, temp):
        target = temp / self.filename(kind)
        if kind == 'android':
            apk = self.root / 'build/app/outputs/flutter-apk/app-release.apk'
            if apk.exists():
                apk.unlink()
            self.cmd(*self.flutter, 'build', 'apk', '--release', stream=True)
            shutil.copy2(apk, target)
        elif kind == 'ios':
            self.cmd(*self.flutter, 'build', 'ios', '--release', '--no-codesign', stream=True)
            apps = list((self.root / 'build/ios/iphoneos').glob('*.app'))
            if len(apps) != 1:
                raise ReleaseError('必须存在唯一 iOS 真机 .app 产物')
            self.check_app_version(apps[0] / 'Info.plist')
            ipa = temp / f'zhenhe_ios_{self.date}.ipa'
            package_ipa(apps[0], ipa)
            with zipfile.ZipFile(target, 'w', zipfile.ZIP_DEFLATED) as outer:
                outer.write(ipa, ipa.name)
        else:
            self.cmd(*self.flutter, 'build', 'macos', '--release', '--config-only', stream=True)
            arch = 'arm64' if kind == 'mac_arm64' else 'x86_64'
            app = self.root / 'build/macos/Build/Products/Release/zhenhe.app'
            if app.exists():
                shutil.rmtree(app)
            self.cmd('xcodebuild', '-workspace', 'macos/Runner.xcworkspace', '-scheme', 'Runner',
                     '-configuration', 'Release', '-derivedDataPath', 'build/macos', 'build',
                     f'ARCHS={arch}', 'ONLY_ACTIVE_ARCH=NO', 'CODE_SIGN_IDENTITY=-',
                     'CODE_SIGNING_ALLOWED=NO', '-quiet', stream=True)
            info = self.check_app_version(app / 'Contents/Info.plist')
            binary = app / 'Contents/MacOS' / info['CFBundleExecutable']
            if arch not in self.cmd('lipo', '-archs', binary).split():
                raise ReleaseError('Mac 应用架构校验失败')
            self.cmd('codesign', '--force', '--deep', '--sign', '-', app)
            self.cmd('codesign', '--verify', '--deep', '--strict', app)
            staging = temp / 'dmg'
            staging.mkdir()
            self.cmd('ditto', app, staging / app.name)
            (staging / 'Applications').symlink_to('/Applications')
            self.cmd('hdiutil', 'create', '-volname', f'帧盒文音 {arch}', '-srcfolder', staging,
                     '-ov', '-format', 'UDZO', target, stream=True)
            self.cmd('hdiutil', 'verify', target)
        return target

    def push(self):
        self.assert_inputs()
        if self.repo.upstream() != (self.branch, self.remote, self.ref):
            raise ReleaseError('构建期间分支或上游改变，停止推送')
        self.repo.check_remote(self.remote, self.ref)
        local = self.repo.git('tag', '--list', self.tag)
        if local:
            if self.repo.git('rev-parse', f'{self.tag}^{{commit}}') != self.sha:
                raise ReleaseError('本地同名标签指向其他提交，拒绝覆盖')
        else:
            self.repo.git('tag', self.tag, self.sha)
        remote_tags = self.repo.git('ls-remote', '--tags', self.remote, f'refs/tags/{self.tag}', f'refs/tags/{self.tag}^{{}}')
        refs = dict(reversed(line.split()) for line in remote_tags.splitlines())
        existing = refs.get(f'refs/tags/{self.tag}^{{}}', refs.get(f'refs/tags/{self.tag}'))
        if existing and existing != self.sha:
            raise ReleaseError('远程同名标签指向其他提交，拒绝覆盖')
        # 精确 refspec，原子推送：不会推其他分支/标签，不强推。
        self.repo.git('push', '--atomic', self.remote, f'{self.sha}:{self.ref}', f'refs/tags/{self.tag}:refs/tags/{self.tag}')
        say(f'已推送发布快照：{self.tag}')

    def find_run(self, kind):
        workflow = self.REMOTE[kind][0]
        endpoint = f'repos/{self.github_repo}/actions/workflows/{workflow}/runs?event=push&head_sha={self.sha}&per_page=100'
        runs = self.api(endpoint)['workflow_runs']
        matches = [r for r in runs if r['head_sha'] == self.sha and r['head_branch'] == self.tag
                   and r['event'] == 'push' and r.get('path', '').split('@')[0] == f'.github/workflows/{workflow}']
        if not matches:
            return None
        run = max(matches, key=lambda r: r['id'])
        self.state['runs'][kind] = {'id': run['id'], 'attempt': run['run_attempt'],
                                    'status': run['status'], 'conclusion': run['conclusion'],
                                    'url': run['html_url']}
        self.save()
        return run

    def remote_artifact_available(self, kind, run):
        data = self.api(f'repos/{self.github_repo}/actions/runs/{run["id"]}/artifacts?per_page=100')
        name = self.REMOTE[kind][1]
        return any(a['name'] == name and not a['expired'] for a in data['artifacts'])

    def release_asset_available(self, kind):
        """Release 附件已就绪时优先使用，不受 Actions artifact 配额影响。"""
        asset = self.RELEASE_ASSETS[kind]
        try:
            data = self.api(f'repos/{self.github_repo}/releases/tags/{self.tag}')
        except Exception:
            return False
        return any(a.get('name') == asset and a.get('state', 'uploaded') == 'uploaded'
                   for a in data.get('assets', []))

    def download(self, kind, run):
        _, artifact, filename = self.REMOTE[kind]
        if self.release_asset_available(kind):
            asset = self.RELEASE_ASSETS[kind]
            with tempfile.TemporaryDirectory(prefix='.zhenhe-download-', dir=self.output) as temp:
                self.cmd('gh', 'release', 'download', self.tag, '--repo', self.github_repo,
                         '--pattern', asset, '--dir', temp, timeout=600)
                source = Path(temp) / asset
                if not source.is_file():
                    raise ReleaseError('Release 附件下载后不存在：' + asset)
                self.publish_artifact(kind, source)
            say(f'已下载（Release）：{self.filename(kind)}')
            return
        with tempfile.TemporaryDirectory(prefix='.zhenhe-download-', dir=self.output) as temp:
            self.cmd('gh', 'run', 'download', str(run['id']), '--repo', self.github_repo,
                     '--name', artifact, '--dir', temp, timeout=300)
            source = Path(temp) / filename
            self.publish_artifact(kind, source)
        say(f'已下载：{self.filename(kind)}')

    def collect_windows(self):
        if self.cached('windows'):
            say('复用 Windows 安装器')
            return
        deadline = self.clock() + self.wait_seconds
        rerun_requested = False
        previous_attempt = None
        seen_active = False
        last_status = None
        while self.clock() < deadline:
            run = self.find_run('windows')
            if run:
                status = (run['id'], run['run_attempt'], run['status'], run['conclusion'])
                if status != last_status:
                    say(f'Windows：{run["status"]} / {run["conclusion"] or "等待"}  {run["html_url"]}')
                    last_status = status
                # 重跑请求后 API 可能暂时仍返回旧 attempt，不能误报旧失败或下载旧结果。
                if previous_attempt is not None and run['run_attempt'] <= previous_attempt:
                    self.sleep(self.poll_seconds)
                    continue
                if run['status'] != 'completed':
                    seen_active = True
                elif run['conclusion'] == 'success' and (
                        self.remote_artifact_available('windows', run) or self.release_asset_available('windows')):
                    self.download('windows', run)
                    return
                elif not rerun_requested and not seen_active:
                    self.cmd('gh', 'run', 'rerun', str(run['id']), '--repo', self.github_repo, timeout=60)
                    rerun_requested = True
                    previous_attempt = run['run_attempt']
                    say('重试原 Windows 任务（相同提交）；等待新 attempt')
                else:
                    raise ReleaseError('Windows 构建失败或产物缺失；修复后重试，任务：' + run['html_url'])
            self.sleep(self.poll_seconds)
        raise ReleaseError('Windows 等待超过两小时；已保留任务和产物，重新执行可继续收集')

    def collect_linux(self):
        if self.cached('linux'):
            return
        try:
            run = self.find_run('linux')
            if run and run['status'] == 'completed' and run['conclusion'] == 'success':
                if not (self.remote_artifact_available('linux', run) or self.release_asset_available('linux')):
                    raise ReleaseError('Linux 产物缺失或已过期')
                self.download('linux', run)
            else:
                detail = '未发现任务' if not run else f'{run["status"]} / {run["conclusion"] or "运行中"}  {run["html_url"]}'
                say('Linux 可选结果：' + detail + '；不影响整体成功，下次执行可补收')
        except Exception as exc:
            # 可选平台连 API 结构异常也不得改变核心平台成功结果；中断仍向上传递。
            detail = str(exc) if isinstance(exc, ReleaseError) else type(exc).__name__
            say(f'Linux 可选收集失败：{detail}；不影响整体成功')

    def summary(self):
        say(f'\n本批次：{self.version} / {self.sha}\n目录：{self.output}')
        current = set()
        for kind in (*self.LOCAL, 'windows', 'linux'):
            if self.cached(kind):
                current.add(self.filename(kind))
                say(f'  已校验：{self.filename(kind)}')
            else:
                say(f'  未完成：{kind}' + ('（可选）' if kind == 'linux' else ''))
        for path in sorted(self.output.glob('zhenhe_*')):
            if path.is_file() and path.name not in current:
                say(f'  旧文件，不属于本批次：{path.name}')

    def execute(self):
        self.prepare()
        try:
            self.build_local()
            self.push()
            self.collect_windows()
            self.collect_linux()
            self.assert_inputs()
            if not all(self.cached(k) for k in (*self.LOCAL, 'windows')):
                raise ReleaseError('必需产物不完整')
            say('必需平台全部完成。Linux 为可选结果。')
            if shutil.which('open'):
                try:
                    self.cmd('open', self.output, timeout=10)
                except ReleaseError:
                    say('无法自动打开目录，请按输出路径查看产物')
        finally:
            self.summary()


def main(argv=None):
    parser = argparse.ArgumentParser(description='帧盒文音 一键多平台打包（会自动提交和推送业务改动）')
    parser.add_argument('--dry-run', action='store_true', help='只读预演，不改文件或触发构建')
    args = parser.parse_args(argv)
    root = Path(__file__).resolve().parent.parent
    release = Release(root)
    try:
        if args.dry_run:
            release.preflight(dry_run=True)
            return 0
        def interrupted(signum, frame):
            raise KeyboardInterrupt
        signal.signal(signal.SIGTERM, interrupted)
        lock_path = Path(release.repo.git('rev-parse', '--git-common-dir'))
        if not lock_path.is_absolute():
            lock_path = root / lock_path
        with release_lock(lock_path / 'zhenhe-release.lock'):
            release.preflight()
            with release_lock(release.output / '.build-state' / 'release.lock'):
                release.execute()
        return 0
    except KeyboardInterrupt:
        say('已中断；已完成产物保留，重新执行可恢复。')
        return 130
    except (ReleaseError, OSError, ValueError) as exc:
        say(f'打包未完成：{exc}')
        return 1


if __name__ == '__main__':
    raise SystemExit(main())
