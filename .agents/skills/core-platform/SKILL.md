---
name: core-platform
description: Use when changing Flux6 shared Go code, native bridges, service or process lifecycle, IPC contracts, Android VPN, macOS XPC, Windows helper, or platform build integration.
license: GPL-3.0; see ../../LICENSE and ../../UPSTREAM.md
---

# Core and platform

Read [AGENTS.md](../../../AGENTS.md), [platform boundaries](../../../docs/architecture/platforms.md) and the affected
platform guide. Paths below are repository-relative. Identify the actual owner and consumers before editing a bridge.

## Ownership and contracts

Flux6 0.2.x ships the Android, macOS and Windows runners in `apps/android`. Both desktop platforms use the native FlClash lifecycle. The separate XPC and Go helper entries below describe the 0.1.x hosts.

| Area | Authoritative boundary and references |
| --- | --- |
| Shared business | `cmd/`, `internal/`, `mobileapi/` and root `go.mod`; platform adapters consume existing Go business interfaces |
| Android | `apps/android/android`, `ServiceState`, gomobile and Go Core. Read the [architecture](../../../apps/android/.agents/architecture.md), [rules](../../../apps/android/.agents/rules.md) and [setting guide](../../../apps/android/.agents/setting-changes.md). |
| macOS | `apps/android/macos`, `lib/core/desktop` and the bundled core. See [build instructions](../../../apps/macos/README.md). |
| Windows | `apps/android/windows`, `lib/core/desktop`, Rust service in `apps/android/services/helper` and NSIS. See [build instructions](../../../apps/windows/README.md). |

Maintain the older [Swift/XPC](../../../apps/macos/DEVELOPMENT.md) and Go helper interfaces for legacy consumers.
Keep their release/update compatibility checks isolated from the current desktop application.

## Change safely## Change safely at the owner

- Trace UI, background, notification, platform callback and exit paths that can reach the changed owner. Preserve
  latest-intent behavior under rapid start/stop/restart, stale responses, partial failure and repeated shutdown.
  Observation callbacks are not new user intent; successful stop must mean termination/restoration was confirmed.
- Keep process ownership and cleanup with the component that acquired the resource. Do not spawn a replacement while
  the previous owner is unresolved, broaden process-kill matching, or report cleanup complete before it is.
- Maintain bridge schemas across producers and consumers, including identifiers, error/timeout semantics, event ordering,
  bounded queues and cancellation. Prefer existing shared fixtures and protocol tests to duplicated assumptions.
- Follow Android's exact queue, gomobile error-return and `ServiceState` invariants when touching those paths. For
  setting changes, check whether the value applies live, re-applies a profile or requires a VPN restart.
- Preserve credential storage, IPC authentication, executable integrity and platform permission boundaries. Logs and
  test fixtures must not reveal real secrets. Use fake dependencies, temporary data and isolated fixtures for checks.
- Build hooks may invoke Go, Rust or native tools indirectly. Use the target platform's pinned toolchain and commands;
  do not disable hooks, relax checks or update vendor revisions merely to get a host test to run.

## Verification by affected consumer

- Shared Go, from the root: `go test -timeout=180s ./cmd/... ./internal/... ./mobileapi/...` and
  `go vet ./cmd/... ./internal/... ./mobileapi/...`. Avoid root `go test ./...`, which can traverse local SDK caches.
- Android Go, separately from `apps/android/core/`: `go test -timeout=180s ./...` and `go vet ./...`.
  Other affected nested modules also need their own checks; root tests do not cover them. Use Android's
  [commands](../../../apps/android/.agents/commands.md) for Dart protocol/lifecycle tests and Kotlin module checks.
- macOS: run the shared Flutter and IPC tests and `bash scripts/macos/build-app.sh` for native changes.
  Run `bash scripts/macos/swift.sh test` separately when maintaining the 0.1.x service.
- Windows: use `scripts/windows/build-flutter.ps1` on a Windows runner. Test the helper from `apps/android/services/helper`
  with `cargo test --locked`. Cross-build the core from `apps/android/core` using `GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -o "$OUT/FlClashCore.exe" ./cmd/core` in an isolated test directory.

Select affected consumers rather than assuming that a shared test covers every client. Do not run live networking or
install services as a routine check. Report unavailable toolchains and native acceptance gaps explicitly.
