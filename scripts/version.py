#!/usr/bin/env python3
"""Read platform release versions from their authoritative application manifests."""
import argparse
import json
from pathlib import Path
import plistlib
import re

FLUTTER_VERSION = "3.50.1"
ROOT = Path(__file__).resolve().parents[1]


def versions(root=ROOT, platform=None):
    data = {}
    if platform in (None, 'macos'):
        manifest = plistlib.loads((root / 'apps/macos/Resources/Info.plist').read_bytes())
        data['macos'] = {'version': manifest['CFBundleShortVersionString'], 'build': manifest['CFBundleVersion']}
    if platform in (None, 'android'):
        android = re.search(r'^version:\s*(\S+)\s*$', (root / 'apps/android/pubspec.yaml').read_text(), re.M)
        if android is None or '+' not in android[1]:
            raise ValueError('Android requires a version and build number')
        version, build = android[1].split('+', 1)
        # Pub requires a three-part SemVer core. Stable patch releases use a
        # fourth numeric field in the installed app, Git tag and asset names.
        version = re.sub(r'^(\d+\.\d+\.\d+)-patch\.([1-9]\d*)$', r'\1.\2', version)
        data['android'] = {'version': version, 'build': build}
    if platform in (None, 'windows'):
        manifest = json.loads((root / 'apps/windows/release.json').read_text())
        data['windows'] = {'version': manifest['version'], 'build': manifest['build']}
    for platform, item in data.items():
        if not re.fullmatch(r'\d+\.\d+\.\d+(?:\.[1-9]\d*|-[\w.-]+)?', item['version']):
            raise ValueError(f'Invalid {platform} version')
        if item['build'] is not None and not re.fullmatch(r'[1-9]\d*', str(item['build'])):
            raise ValueError(f'Invalid {platform} build')
        item['tag'] = f"v{item['version']}"
    return data


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--platform', choices=('macos', 'android', 'windows'))
    parser.add_argument('--field', choices=('version', 'build', 'tag'))
    parser.add_argument('--flutter-sdk', action='store_true', help='show the exact Flutter version for all runners')
    args = parser.parse_args()
    if args.flutter_sdk:
        print(FLUTTER_VERSION)
        raise SystemExit
    data = versions(platform=args.platform)
    if args.field and not args.platform:
        parser.error('--field requires --platform')
    selected = data[args.platform] if args.platform else data
    print(selected[args.field] if args.field else json.dumps(selected, ensure_ascii=False, indent=2))
