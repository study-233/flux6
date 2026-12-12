# Flux6 Android 0.2.3

Android ARM64 客户端基于 FlClash v0.9.5。首次启动同意设备注册后，应用自动准备 WARP 配置。配置就绪后可手动连接并授予 Android VPN 权限。离线或注册失败时，可在仪表盘打开用量入口重试。再次生成配置也可从配置页的添加菜单进入。

从 0.2.0、0.2.1 或 0.2.2 升级会保留配置、账户凭据、偏好和流量历史。从 0.1.x 直接升级会在首次启动时清空旧数据。清理中断时下次继续，完成后保留新数据。Android Keystore 保护凭据，核心使用的 YAML 包含隧道密钥，保存在应用私有目录；手动导出此配置会包含密钥。

仪表盘显示本月用量，点击可查看本次连接、本月和累计的上下行统计。设置中的「仅统计代理流量」也适用于历史读数。这里显示本机核心的字节数；实际套餐用量由网络提供方计算。

流量历史损坏时，内核先备份原件，再合并可恢复的计数和最近一次完整快照。成功读回后即更新快照。历史和快照均无可恢复读数时只能从头统计。

在本设备登录北科大校园网后，仪表盘的「北科大校园网用量」卡片会自动显示学校门户统计的 IPv4、IPv6 用量（MB）及可用余额。卡片显示最近更新时间，右上角可手动刷新。成功读取后，卡片在前台可见时每 5 分钟刷新一次，读取失败或退出登录后停止定时查询。旁边的「流量统计」显示本机用量。

点开校园网卡片，可以查看今日、本月的 IPv4 和 IPv6 增量，以及近 7 天或 30 天每天最后一次记录的门户读数。按北京时间划分日期，增量从本机在该周期的首次采样算起，某项计数回退后该项重新开始。缺失读数不补零。本机最多保留最近 31 天的用量样本，不保存原始校园账号和余额历史。换账号后替换前一账号的采样。

点按柱状图或左右拖动可切换日期，查看当日最后一次读数和截至该日的增量。缺少基准时隐藏对应的增量行。详情页按 1,000 MB 换算为 1 GB，悬停或长按读数可看原始 MB 值。

点详情页右上角的滑杆图标，打开「用量提醒」，填入 IPv4 套餐额度、预警值（MB）或余额下限（元）。设置额度后，圆环显示已用比例，旁边显示剩余流量。用量达到预警值或额度，或余额低于或等于设定下限时，卡片和详情会显示提醒。各项留空即关闭，提醒设置仅在本机生效。

Android、macOS 和 Windows 共用此界面。点右上角铅笔后，桌面可按住展示区卡片跨行拖动，手机可长按拖动。点卡片上的减号移除，在底部「可添加」中可将它加回。布局自动保存在本机，调整窗口宽度时会按保存的顺序重新排列。

配置准备适用于 Wi-Fi、蜂窝及其他可用网络。默认配置包含 28 个 IPv6 MASQUE 接入点，连接这些接入点需要底层网络能访问 IPv6。连接生命周期由 Android ServiceState 管理。

## 自动优选故障恢复

内置 WARP 自动选择组会记录当前入口的连续建连失败。1 分钟内连续失败 3 次，后续新连接优先使用其他健康入口，暂时避开原入口 1 分钟。成功建连会清零失败次数，取消和不支持的操作不计入失败。没有可选入口时保留当前路径，触发已有健康检查，每分钟最多一次。不会重放失败请求、重启会话或更改手动指定的入口和订阅出口。

## WARP 分流

三端均可在「配置 → ＋ → WARP 分流」编辑并保存规则。校园直连支持域名和 IPv4、IPv6 CIDR 网段。新配置默认包含 `edu.cn` 和 `202.204.48.66/32`。`edu.cn` 覆盖北京科技大学的 `jwc.ustb.edu.cn`、`i.ustb.edu.cn` 及其所有路径，`/32` 只匹配这一个 IPv4 地址。旧配置如果从未设置过分流，下次保存或重新生成时也会采用这两个默认值。已经保存过的校园直连列表会保留，包括手动清空的列表。

网站屏蔽可选内置名单、自定义名单或关闭。域名规则包含子域名，同一目标同时命中时优先屏蔽。这两组规则仅在规则模式下匹配。

编辑当前 WARP 配置会应用修改；编辑未选中的 WARP 配置后，下次选用它时生效。新生成的配置仅下载 BanAD 广告规则集。旧默认配置在保存或重新生成时精简；使用自定义规则集依赖的配置保留原定义。关闭网站名单后，独立的 BanAD 广告过滤仍按其规则工作。

同页的 IPv6 检测由用户主动发起，使用当前网络与两个 WARP 接入点建立 TCP 连接。检测结果区分本机缺少可用地址、接入点未应答和 TCP 已连通。实际 MASQUE 隧道使用 UDP，需通过连接验证。

## WARP 出口兼容性

「添加 WARP 出口」支持 SS、SSR、SOCKS5、HTTP、VMess、VLESS、Trojan 和 AnyTLS。混合订阅只将兼容节点放入出口列表，保留可用的策略组。导入时能读取的节点全部不兼容且没有可用的远程提供方时，应用会提示支持的协议；刷新失败保留上一次的配置。远程提供方在内核拉取时过滤，空组拒绝连接。普通订阅的协议范围不变。

## 构建与验证

使用 Flutter 3.50.1、Go 1.27 和 Gradle 声明的 Android NDK。在仓库根目录使用 Bash 运行以下命令。签名身份保存在仓库外，见[开发与签名说明](../../docs/development/README.md)。

```bash
bash scripts/android/build-apk.sh
source scripts/android/env.sh
(cd apps/android/core && go test -timeout=180s ./... && go vet ./...)
(cd apps/android && flutter pub get --enforce-lockfile && flutter analyze --no-pub)
(cd apps/android && flutter test --no-pub test/common/freev6_test.dart test/common/warp_setup_test.dart test/common/release_reset_test.dart test/core/ test/views/dashboard/)
(cd apps/android/android && ./gradlew :app:testDebugUnitTest :service:testDebugUnitTest -Ptarget-platform=android-arm64)
```

版本和构建号取自 [pubspec.yaml](pubspec.yaml)。APK 写入 `dist/android/<版本>-b<build>/Flux6-<版本>-android-arm64.apk`。在相同提交运行 `python3 scripts/android/package-source.py` 生成对应源码。

## 来源与许可证

| 组件 | 来源固定版本 |
| --- | --- |
| FlClash | `chen08209/FlClash` · `deba70d80d2af509171f9c6465de9d14719f0399` |
| Prism UI | `chen08209/prism_ui` · `cae9a43572bddb9b20b9350ef7fde3f434a758c7` |
| Clash.Meta | `chen08209/Clash.Meta` · `fea29264f541cba170bb8b7dda84697aa1dbcc3b` |

Flux6 Android 是修改后的 FlClash 版本，由 Flux6 维护。Android 派生应用按本目录的 GPL-3.0 `LICENSE` 分发；保留上游作者、资源、各组件原有许可证和致谢。根目录 Flux6 原有代码保留根目录 MIT 许可，不将 FlClash 改标为 MIT。APK 分发时一并提供该版本完整对应源码和构建脚本；本地测试签名私钥不属于源码包。
