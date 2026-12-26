#!/usr/bin/env bash
set -euo pipefail
FREEV6_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
export FLUTTER_SUPPRESS_ANALYTICS=true
export DART_SUPPRESS_ANALYTICS=true
export XDG_CONFIG_HOME="$FREEV6_ROOT/build/flutter-toolchain/config"
export PUB_CACHE="$FREEV6_ROOT/build/flutter-toolchain/pub-cache"
export GOPATH="$FREEV6_ROOT/build/mobile-go"
export GOCACHE="$FREEV6_ROOT/build/mobile-go-cache"
if [[ -d "$FREEV6_ROOT/build/mobile-toolchain/rustup/toolchains" ]]; then
  export CARGO_HOME="${CARGO_HOME:-$FREEV6_ROOT/build/mobile-toolchain/cargo}"
  export RUSTUP_HOME="${RUSTUP_HOME:-$FREEV6_ROOT/build/mobile-toolchain/rustup}"
fi
FREEV6_LOCAL_JDK="$FREEV6_ROOT/build/mobile-toolchain/jdk17/jdk-17.0.21+9/Contents/Home"
if [[ -n "${FREEV6_JAVA_HOME:-${JAVA_HOME:-}}" ]]; then
  export JAVA_HOME="${FREEV6_JAVA_HOME:-$JAVA_HOME}"
elif [[ -x "$FREEV6_LOCAL_JDK/bin/java" ]]; then
  export JAVA_HOME="${FREEV6_JAVA_HOME:-$FREEV6_LOCAL_JDK}"
else
  export JAVA_HOME="${FREEV6_JAVA_HOME:-/Applications/Android Studio.app/Contents/jbr/Contents/Home}"
fi
export ANDROID_HOME="${FREEV6_ANDROID_SDK:-${ANDROID_HOME:-$FREEV6_ROOT/build/mobile-sdk}}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
# Resolve one SDK for both Flutter and Dart, before signing or touching outputs.
freev6_select_flutter() {
  local sdk expected actual executable
  expected="$(python3 "$FREEV6_ROOT/scripts/version.py" --flutter-sdk)" || return 1
  sdk="${FREEV6_FLUTTER_SDK:-$FREEV6_ROOT/build/flutter-toolchain/flutter}"
  if [[ -z "${FREEV6_FLUTTER_SDK:-}" && ! -x "$sdk/bin/flutter" ]]; then
    executable="$(type -P flutter || true)"
    if [[ -n "$executable" ]]; then
      sdk="$(python3 -c 'from pathlib import Path; import sys; print(Path(sys.argv[1]).resolve().parents[1])' "$executable")" || return 1
    fi
  fi
  if [[ ! -x "$sdk/bin/flutter" || ! -x "$sdk/bin/dart" ]]; then
    printf 'Flutter %s required. Set FREEV6_FLUTTER_SDK to the SDK directory. Checked %s\n' "$expected" "$sdk" >&2
    return 1
  fi
  sdk="$(cd "$sdk" && pwd -P)" || return 1
  actual="$("$sdk/bin/flutter" --version --machine | python3 -c 'import json,sys; print(json.load(sys.stdin)["frameworkVersion"])')" || return 1
  if [[ "$actual" != "$expected" ]]; then
    printf 'Expected Flutter %s, found %s under %s. Set FREEV6_FLUTTER_SDK.\n' "$expected" "$actual" "$sdk" >&2
    return 1
  fi
  export FREEV6_FLUTTER_SDK="$sdk"
}
freev6_select_flutter || return 1
export PATH="$FREEV6_FLUTTER_SDK/bin:$FREEV6_ROOT/build/go-toolchain/go/bin:${CARGO_HOME:-$FREEV6_ROOT/build/mobile-toolchain/cargo}/bin:$JAVA_HOME/bin:$ANDROID_HOME/platform-tools:$PATH"
FREEV6_GRADLE_OPTIONS="$(python3 - <<'PY'
import os, shlex
from urllib.parse import urlparse
options = ['-Dorg.gradle.java.home=' + os.environ['JAVA_HOME']]
p = urlparse(os.environ.get('https_proxy', os.environ.get('HTTPS_PROXY', '')))
if p.hostname and p.port and not p.username:
    options += [f'-Dhttp.proxyHost={p.hostname}', f'-Dhttp.proxyPort={p.port}',
                f'-Dhttps.proxyHost={p.hostname}', f'-Dhttps.proxyPort={p.port}',
                '-Dhttp.nonProxyHosts=localhost']
print(' '.join(shlex.quote(option) for option in options))
PY
)"
export GRADLE_OPTS="${GRADLE_OPTS:-} $FREEV6_GRADLE_OPTIONS"
