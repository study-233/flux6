# Flux6 统一客户端迁移

## 0.2.0 实现

Android arm64、macOS arm64 和 Windows x64 的当前构建入口都使用 `apps/android` 内的 FlClash v0.9.5 派生应用和固定版本的 mihomo。Android 使用 ServiceState，两个桌面端使用 FlClash 的原生运行机制。首次同意后自动准备 WARP 配置并写入本机凭据存储，连接由用户发起。默认接入点需要 IPv6 出口，客户端接受校园内外的可用网络。

升级后从空的应用配置开始。桌面 0.1.x 的 XPC 服务、Windows Go helper、热点与自动启动配置的接管均已结束。升级前应先从原客户端断开连接并退出。

## 各平台的验证范围

0.2.0 三端的 Flutter、Go、原生构建与设备验证范围见[统一实现及发布记录](repository-maintenance.md#2026-11-28--020-三端统一)。

0.1.x 的候选源码对照、切换阶段和各平台待验项保存在当时的发布标签。[完整迁移记录](https://github.com/study-233/flux6/blob/v0.1.4/docs/development/unified-client.md) · [0.1.x 各平台的验证范围](https://github.com/study-233/flux6/blob/v0.1.4/docs/development/unified-client.md#各平台的验证范围)
