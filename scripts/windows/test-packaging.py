#!/usr/bin/env python3
"""Check the source inputs and the ZIP produced by build-flutter.ps1."""
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
import zipfile

from package_source import REQUIRED, ROOT, check_names, check_zip, prepare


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


class SnapshotTests(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.repo = Path(temporary.name) / 'working copy'
        self.repo.mkdir()
        self.git('init', '-q')
        for path in REQUIRED:
            target = self.repo / path
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(b'committed\n')
        (self.repo / '.gitignore').write_text('/build/\n*.local.json\n')
        self.source = self.repo / 'apps/android/lib/main.dart'
        self.stage = self.repo / 'build' / 'candidate'
        self.git('add', '.')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 'commit', '-q', '-m', 'fixture')

    def git(self, *args):
        return subprocess.check_output(['git', *args], cwd=self.repo).strip()

    def test_build_reads_the_pinned_archive_only(self):
        (self.repo / 'secret.local.json').write_bytes(b'local')
        commit = self.git('rev-parse', 'HEAD')
        prepare(self.repo, self.stage)
        self.source.write_bytes(b'later')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 'commit', '-qam', 'other revision')
        with zipfile.ZipFile(self.stage / 'source.zip') as archive:
            self.assertEqual(archive.comment, commit)
            self.assertNotIn('Flux6/secret.local.json', archive.namelist())
            for item in archive.infolist():
                if not item.is_dir():
                    self.assertEqual((self.stage / item.filename).read_bytes(), archive.read(item))
        self.assertFalse((self.stage / 'Flux6/secret.local.json').exists())

    def test_dirty_inputs_never_reach_the_build(self):
        self.source.write_bytes(b'changed')
        for case in ('modified', 'staged', 'deleted', 'untracked'):
            with self.subTest(case=case):
                if case == 'staged':
                    self.git('add', '.')
                elif case == 'deleted':
                    self.git('restore', '--staged', '--worktree', '.')
                    self.source.unlink()
                elif case == 'untracked':
                    self.git('restore', '.')
                    (self.repo / 'another input.dart').write_text('new')
                with self.assertRaisesRegex(RuntimeError, 'uncommitted'):
                    prepare(self.repo, self.stage)
                self.assertFalse(self.stage.exists())

    def test_unsupported_archive_is_rejected_before_extraction(self):
        self.git('rm', '-q', 'go.sum')
        self.git('-c', 'user.name=Fixture', '-c', 'user.email=test@example.invalid',
                 'commit', '-qm', 'missing input')
        with self.assertRaisesRegex(ValueError, 'Missing Windows'):
            prepare(self.repo, self.stage)
        self.assertFalse((self.stage / 'Flux6').exists())


if __name__ == '__main__':
    if len(sys.argv) == 2 and not sys.argv[1].startswith('-'):
        check_zip(sys.argv[1])
        print('Windows source archive verified')
    else:
        unittest.main()
