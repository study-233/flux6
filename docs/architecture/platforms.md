# Flux6 平台边界

## 0.2.0 平台边界

三端共用 [Flutter 应用](../../apps/android/lib)、[嵌套 Go 核心](../../apps/android/core)与根 Go 模块的 WARP 业务。每个会话由对应平台的服务管理启停。上游版本与本地适配见[来源说明](../../apps/android/FREEV6.md)。

| 平台 | 原生入口 | 系统能力所有者 |
| --- | --- | --- |
| Android arm64 | [Android runner](../../apps/android/android) | ServiceState 与 VpnService 管理 VPN 会话 |
| macOS arm64 | [macOS runner](../../apps/android/macos) | FlClash 桌面核心及原生授权流程 |
| Windows x64 | [Windows runner](../../apps/android/windows) | FlClash 桌面核心，TUN 按需使用 Flux6HelperService |

[共享协议与夹具](../../shared)供各端校验接口和业务数据。公共品牌资源位于 `assets/branding/`，随包许可位于 `third_party/licenses/`。iOS 和 OpenWrt 仅保留平台说明。

0.1.x 使用的 Swift/XPC 宿主、Windows Go helper 与迁移验收记录见[统一客户端迁移](../development/unified-client.md)。
