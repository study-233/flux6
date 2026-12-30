# Flux6 releases

## v0.2.6 (2026-12-30)

**Bug Fixes**

- The macOS menu bar now shows the Flux6 cat in both monochrome and color, with a different icon for each connection state.
- The USTB campus usage card reads more portal formats and retries when usage is unavailable. It still shows usage if the portal omits the balance.
- App rankings are back in Traffic usage. Turning off usage tracking restores your previous process lookup preference.
- If the WARP exit check fails, Flux6 prompts you to check IPv6 connectivity and retries while the app is in the foreground.
- When the same MASQUE exit returns both IPv4 and IPv6 addresses, Flux6 prefers to display IPv6. A valid IP address is now shown even if location data is missing.
- Switching profiles in quick succession no longer leaves old monitoring connections open or the local controller port in use.

## v0.2.5 (2026-12-20)

**Bug Fixes**

- The updater in 0.2.4 now detects 0.2.5. You can upgrade directly and skip 0.2.4.1.
- The dedicated Traffic usage page remains available in the desktop sidebar and under Tools on your phone.

## v0.2.4.1 (2026-12-20)

**Features**

- Open the new Traffic usage page from the desktop sidebar or from Tools on your phone. It stays available even if you remove the dashboard card.
- A ring chart shows the share of proxied and direct traffic. Rankings by app, domain and node appear side by side on wide screens and stack on narrow screens.
- The updater now recognizes four-part patch versions. If you use an earlier version, download and install 0.2.4.1 manually.

## v0.2.4 (2026-12-19)

**Features**

- Open traffic statistics on the dashboard to compare proxied and direct traffic by day, week or month. Tap or drag across the chart to see uploads and downloads by hour or day.
- Rankings show active connections by default. Keep 7 or 30 days of history on your device to search by app, domain or node and see usage trends.
- The memory card now shows recent usage and the peak value. The exit IP check displays a score out of 100 when enough information is available.
- Search nodes by provider and filter connections by destination port, ASN or region. The connection path now includes the destination address and port.

**Bug Fixes**

- A subscription refresh no longer overwrites edits or restores a deleted profile. Changing a rule set URL clears the old cache.
- Android ignores late DNS updates from the previous network. You can retry an update immediately after cancelling installation.
- Windows ignores Teredo address renewals to avoid unnecessary network resets.

## v0.2.3 (2026-12-12)

**Features**

- Open USTB network usage to see daily and monthly changes and readings from the past 7 or 30 days. Set an IPv4 allowance and alerts for high usage or a low balance.
- In-app updates verify the publisher’s signature and the installer checksum. Android now downloads the installer inside the app.

**Bug Fixes**

- If usage history is damaged, Flux6 backs up the file and combines recoverable counts with the latest snapshot.
- After three consecutive connection failures within a minute, automatic WARP selection favors another healthy entry point for new connections. Manual selections stay in place.
- WARP exit imports now filter out incompatible nodes and keep the last working configuration if a refresh fails.
- Windows clears routes left behind by a disconnected Flux6 adapter to help restore connectivity after an unexpected exit.

## v0.2.2 (2026-12-01)

**Features**

- Import a subscription URL or a shared node link to route traffic through WARP first, then out through your own proxy.
- The Proxies page lists WARP entry points and subscription exits separately. Search by node or group name, or click either hop on the desktop dashboard to switch it.
- Desktop dashboard cards can expand into free space on the same row. On Windows, the default layout puts campus usage and traffic statistics first. The installer creates a desktop shortcut, and the system tray uses the Flux6 icon.

**Bug Fixes**

- Automatic selection now picks a route after the first latency test and switches less often between routes with similar latency.

## v0.2.1 (2026-11-28)

**Features**
- Reorder dashboard cards by dragging, remove them, or add hidden cards back on all three platforms.
- After signing in to the USTB campus network, use the new dashboard card to check IPv4 and IPv6 usage and the available balance.
- In WARP routing settings, use domains or network ranges for direct campus access, block sites by domain list, and test IPv6 TCP connectivity to WARP endpoints.
- The About page now links to the FreeV6 and FlClash projects.

**Bug Fixes**
- Traffic details no longer repeat the WARP ready status.

## v0.2.0 (2026-11-28)

**Features**
- macOS, Android and Windows share the FlClash interface and a built-in MASQUE core. Flux6 sets up WARP on first launch after you approve device registration.
- Connect through Wi-Fi or cellular networks with IPv6 access. All three clients accept local HTTP and SOCKS connections at `127.0.0.1:17890` by default.
- The dashboard charts upload and download shares. Open the card to compare session, monthly and lifetime totals.

**Breaking Changes**
- The first launch clears settings, credentials and usage history from 0.1.x. Disconnect and quit the old client before upgrading. On macOS, install the new DMG manually.

## v0.1.4 (2026-11-28)

**Bug Fixes**
- Windows fixed switching to nodes with Chinese names or icons and restored the connection details, DNS queries and service status views.

## v0.1.3 (2026-11-24)

**Features**
- macOS and Windows gained updated dashboard and node navigation. Windows selects an available control port when the default is already in use.

## v0.1.2 (2026-11-15)

**Features**
- **Android** The network speed card charts live uploads and downloads. Tap it to see monthly and lifetime usage.
- **Windows** Choose a node automatically using speed measurements on the current network, pin one manually, or test latency and download speed for a group.
- **macOS** Flux6 checks for updates at startup by default and asks before installing and reopening. You can turn off startup checks in General settings.
- **Android** Download updates directly from the release. Android verifies the signature and asks before installing.
- **Upgrading from Android 0.1.1** Install the new APK over the existing app once to enable future in-app updates.

**Bug Fixes**
- **Windows** Monthly and lifetime usage now include short connections that open and close between samples.
- **macOS** Flux6 can restore the network service when its launch configuration is missing.

## v0.1.1 (2026-11-12)

**Features**
- **macOS** Check for updates in the app menu or General settings. Flux6 verifies the signed feed and archive before installing and restarting.
- **Android** Check for updates in About or enable checks at startup. Flux6 verifies the APK checksum before Android asks you to install it.
- **Upgrading from 0.1.0** Install 0.1.1 manually once to enable future in-app updates.

## v0.1.0 (2026-11-10)

**Features**
- **Flux6** Unified project, application and installer branding while retaining signing identities, package IDs and existing settings.
- **macOS** First public release for Apple Silicon and macOS 14 or later, with DMG, application ZIP and Homebrew installation.
- **Android** First public release for ARM64 devices running Android 7.0 or later, distributed as an APK.
- **Connection** Campus IPv6 connectivity, node selection and WARP egress management.
- **Source** Corresponding source archives are available alongside each platform's installers.

**Bug Fixes**
- **macOS** Allow normal exit when the service installation is incomplete and no network session is owned, while preserving active-session recovery checks.
