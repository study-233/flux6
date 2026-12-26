#!/usr/bin/env python3
"""Check the source inputs and the ZIP produced by build-flutter.ps1."""
from pathlib import Path, PurePosixPath
import subprocess
import sys
import unittest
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
    'scripts/windows/write-update-manifest.ps1',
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


class PackagingTest(unittest.TestCase):
    def test_current_checkout(self):
        files = subprocess.check_output(['git', 'ls-files', '-z'], cwd=ROOT).decode().split('\0')
        check_names({name for name in files if name and (ROOT / name).is_file()})

    def test_rejects_missing_runner(self):
        with self.assertRaises(ValueError):
            check_names(REQUIRED - {'apps/android/windows/runner/main.cpp'})

    def test_rejects_retired_sources_and_private_outputs(self):
        for name in ('apps/flux6/windows_client/flclash.patch', 'apps/windows/state/warp.json',
                     'build/release.zip', 'apps/android/.env', 'apps/android/preview.jks',
                     'apps/windows/config.local.json', '../escape', 'apps/android/.dart_tool/x'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                check_names(REQUIRED | {name})


if __name__ == '__main__':
    if len(sys.argv) == 2 and not sys.argv[1].startswith('-'):
        check_zip(sys.argv[1])
        print('Windows source archive verified')
    else:
        unittest.main()
