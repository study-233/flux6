"""Check that shipped links and update channels belong to this distribution."""
import base64
import json
from pathlib import Path
import re

root = Path(__file__).resolve().parents[1]
source = (root / "internal/publisher/publisher.go").read_text()
repository = re.search(r'Repository\s*=\s*"([^"]+)"', source).group(1)
expected = {
    "scripts/windows/write-update-manifest.ps1": f"$repository = 'https://github.com/{repository}'",
    "apps/windows/web/app.js": f"const UPDATE_OWNER_REPO = '{repository}';",
    "apps/windows/web/index.html": f"@{repository}",
    "scripts/macos/github_channel.py": f'REPOSITORY = "{repository}"',
    "apps/windows/src-tauri/nsis-hooks.nsh": f"https://github.com/{repository}/blob/main/docs/agreement.md",
}
errors = []
if (root / "apps/android").is_dir():
    expected["apps/android/lib/common/constant.dart"] = f"const repository = '{repository}';"
if (root / "apps/macos").is_dir():
    try:
        channel = json.loads((root / "apps/macos/Resources/update-channel.json").read_text())
        if channel["format"] != 1 or len(base64.b64decode(channel["publicKey"], validate=True)) != 32:
            errors.append("macOS update channel requires a valid Ed25519 public key")
        if (root / "apps/android").is_dir():
            expected["apps/android/lib/common/release_manifest.dart"] = (
                f"const updatePublicKey = '{channel['publicKey']}';"
            )
        if channel["feeds"] != {
            arch: f"https://raw.githubusercontent.com/{repository}/macos-updates/appcast-{arch}.xml"
            for arch in ("arm64", "x86_64")
        }:
            errors.append("macOS update channel does not match the publisher")
    except (OSError, KeyError, TypeError, ValueError):
        errors.append("Invalid macOS update channel configuration")
for path, text in expected.items():
    # Windows-only checkouts may not yet contain the Mac release tools.
    if path.startswith("scripts/macos/") and not (root / path).exists():
        continue
    if text not in (root / path).read_text():
        errors.append(f"{path}: publisher does not match {repository}")

for directory, suffixes in {
    "internal": {".go"}, "cmd": {".go"}, "apps/windows/web": {".js", ".html"},
    "apps/windows/src-tauri": {".rs", ".nsh"}, "apps/macos/Sources": {".swift"},
}.items():
    for path in (root / directory).rglob("*"):
        if (path.suffix not in suffixes or path.name.endswith("_test.go")
                or "vendor" in path.parts or "target" in path.parts):
            continue
        text = path.read_text()
        if re.search(r"evansrrr/free-v6|(?:freev6|ich)\.cc\.cd", text):
            errors.append(f"{path.relative_to(root)}: previous publisher endpoint")

notice = json.loads((root / "notice.json").read_text())
if not isinstance(notice.get("cloudProfile"), bool):
    errors.append("notice.json: cloudProfile must be an explicit boolean")
if errors:
    raise SystemExit("\n".join(errors))
print(f"Publisher links verified: {repository}")
