"""Create the Windows build inputs from the exact source ZIP shipped alongside the installer."""
from pathlib import Path, PurePosixPath
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
REQUIRED = {
    'apps/android/lib/main.dart', 'apps/android/pubspec.yaml', 'apps/android/pubspec.lock',
    'apps/android/windows/runner/main.cpp', 'apps/android/windows/EnableLoopback.exe',
    'apps/android/services/helper/Cargo.lock', 'apps/android/core/cmd/core/main.go',
    'apps/android/lib/providers/state/navigation.dart', 'apps/android/core/Clash.Meta/LICENSE',
    'apps/android/plugins/prism_ui/LICENSE', 'apps/android/plugins/prism_ui/NOTICE',
    'apps/android/LICENSE', 'LICENSE', 'THIRD-PARTY.txt', 'go.mod', 'go.sum',
    'apps/windows/release.json', 'apps/windows/installer/flutter.nsi', 'assets/branding/icon.ico',
    'scripts/version.py', 'scripts/windows/build-flutter.ps1', 'scripts/windows/test-packaging.py',
    'scripts/windows/write-update-manifest.ps1', 'scripts/windows/package_source.py',
}
RETIRED = ('apps/flux6/windows_client/', 'apps/macos/flutter_ui/', 'apps/windows/flutter_ui/', 'scripts/unified/')


def check_names(names):
    missing = REQUIRED.difference(names)
    if missing:
        raise ValueError(f'Missing Windows build inputs: {sorted(missing)}')
    for name in names:
        path = PurePosixPath(name)
        if (name.startswith(RETIRED) or path.is_absolute() or '..' in path.parts
                or '\\' in name or ':' in name or path.name.startswith('.env')
                or {'build', 'dist', '.dart_tool', 'target', '.git', 'ephemeral'}.intersection(path.parts)
                or path.suffix.lower() in {'.p12', '.p8', '.jks', '.keystore', '.keychain-db'}
                or name.endswith('.local.json') or name.startswith(('apps/windows/state/', 'runtime/'))):
            raise ValueError(f'Unexpected Windows source input: {name}')


def check_zip(filename):
    with zipfile.ZipFile(filename) as bundle:
        names = [item.filename for item in bundle.infolist() if not item.is_dir()]
        if len(names) != len(set(names)) or any(not n.startswith('Flux6/') for n in names):
            raise ValueError('Duplicate entry or invalid archive root')
        check_names({n.removeprefix('Flux6/') for n in names})
        if bundle.testzip() is not None:
            raise ValueError('Corrupt source ZIP')
        for name in REQUIRED:
            if not bundle.read('Flux6/' + name):
                raise ValueError(f'Empty Windows input: {name}')


def prepare(repo, stage):
    revision = subprocess.check_output(['git', 'rev-parse', '--verify', 'HEAD'], cwd=repo).strip()
    changes = subprocess.check_output(
        ['git', 'status', '--porcelain=v1', '--untracked-files=all', '--ignore-submodules=none'], cwd=repo)
    if changes:
        raise RuntimeError('Windows build has uncommitted inputs. Commit them or use a clean worktree.')
    stage.mkdir(parents=True, exist_ok=False)
    source = stage / 'source.zip'
    subprocess.run(['git', 'archive', '--format=zip', '--prefix=Flux6/', '--output', str(source),
                    revision.decode('ascii')], cwd=repo, check=True)
    check_zip(source)
    with zipfile.ZipFile(source) as archive:
        if archive.comment != revision:
            raise ValueError('Source ZIP does not match the selected commit')
        archive.extractall(stage)
    print(f"Windows build source: {revision.decode('ascii')}")


if __name__ == '__main__':
    prepare(ROOT, Path(sys.argv[1]).resolve())
