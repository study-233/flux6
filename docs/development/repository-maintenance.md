# FreeV6 仓库整理进度

本次执行范围为 P0–P4：保存开发基线、分离签名与缓存、统一平台目录、删除已废弃内容、完善开发与 CI。Mac、Android 继续现有开发；Windows 保留现有功能，后续另做自定义 UI 重构。iOS、OpenWrt 只建立说明与待办。

| 阶段 | 状态 | 交付与验证 |
| --- | --- | --- |
| P0 保存基线 | 完成 | `chore/repo-baseline` 分支；签名材料已在仓库外备份并逐文件校验；检查源码与现有测试。 |
| P1 整理产物 | 完成 | Android 签名迁出、分级清理、历史产物整理。 |
| P2 建立结构 | 完成 | 公共资源归位；迁入 `apps/macos`、`apps/android`、`apps/windows`；新增 iOS、OpenWrt 占位。 |
| P3 删除旧内容 | 完成 | 删除旧 SwiftUI 入口、无效平台包装与上游工具；合并当前文档。 |
| P4 完善管理 | 完成 | 统一分支、版本、构建与 CI；干净源码验证；本地主线收敛。 |

## README 首页（2026-11-15）

首页保留官网入口，移除官网源码与预览链接，新增发行版本、下载量徽章。星标图使用 Star History 官方服务，已核对详情链接和深浅主题 SVG。验证时图表仅有一个数据点。徽章及仓库文档链接检查通过。

## 三端流量统计对齐（2026-11-15）

macOS 现有的本月与累计用量作为对照。Android 在核心中采集全部及仅代理的上下行字节，按本地月份保存；从网络速度卡进入详情。Windows Tauri 使用 mihomo 的全局计数器，并将最近一次采到的计数与对应进程编号、月用量和累计用量一起保存。旧版已保存的统计继续使用，此前未记录的用量无法回填。

Android 跨月、重启、仅代理统计和界面入口的回归通过；Flutter 分析、Android arm64 核心编译以及 Windows x64 helper 交叉编译通过。Windows Web 回归覆盖采样间已关闭的连接、纯下载和重开界面。本轮仅验收源码与隔离数据，没有发布安装包或做真机联网验收。

## P0 基线

起点为 `mac` 分支的 `2b5a1c0`。现有未提交业务修改一并保留，分别按公共业务、Mac、Android、Windows 与文档形成基线提交。该快照表示可恢复的开发状态，不表示所有平台已经完成实机验收。

2026-11-10，Android 的 `preview.jks`、密码，以及 Mac 本机签名钥匙串、密码、公钥证书已备份到用户 Library 下的 FreeV6 Development 私有目录；备份不进入 Git 或分发源码。移动签名目录前仍保留原文件。

根忽略规则调整为只忽略根 `.agents/`，使 Android 已引用的项目规则可以随源码保存。测试夹具中的示例证书属于上游测试数据，保留其来源；真实签名材料不进入源码。

## 执行约束

- 不使用 `codex/` 分支；P0–P4 本地整理阶段不推送，后续远端整理按单独授权执行；不发布新的发行版。
- 删除历史源码后由 Git 历史保留，不建立永久 `legacy/` 副本。
- 目录迁移同步更新脚本、模块引用、打包材料和文档；每个平台独立验证。
- 真机联网、系统权限与安装升级不能用编译成功替代，未执行的检查明确记录。

P0 验证：Android 静态检查与 29 项相关测试通过；Swift 执行 193 项测试、19 项因环境条件跳过，其余通过；Windows 模块与图标检查通过。根 `go test ./...` 会进入本地 SDK 缓存，后续统一限定 `./cmd/... ./internal/... ./mobileapi/...`。基线提交只保存现有开发状态，不宣称完成真机验收。

## P1 结果

Android 签名已迁到仓库外私有目录，原钥匙库可读取且文件校验一致；缓存中的旧副本已移除，P0 备份保留。清理工具提供 temporary、compile、toolchains 三组，默认只列清单；执行前拒绝符号链接、签名文件和被进程占用的目标。7 项保护性测试通过。

保存 112 份历史报告后删除 8.42 GiB 旧探针产物及已解压压缩包。工具链和当前构建保留；Mac 0.5.2–0.5.5、Android 0.1.0 的旧包及对应源码移至 `dist/archive/`，当前与上一版留在平台分发目录。Go 源码基线中，公共库和 mobileapi 通过，Windows helper 的 `TestStartProxyBlockedWhenCloudLocked` 在解锁后进入真实 Geo 数据下载并超时；P4 将在解锁后设置明确的本地失败条件，完善测试隔离，不据此修改产品联网行为。

## P2 验证

平台源码与公共资源完成迁移，所有 Swift 测试通过（环境跳过项同 P0）；Mac Flutter 静态检查与 30 项测试通过；Android 静态检查、29 项 Flutter 测试、嵌套 Go 测试与 vet 通过，ARM64 Release APK 编译成功。APK 签名指纹与原 0.1.2 包一致。Windows 模块、图标、发布来源及包资源静态检查通过，Windows 安装包仍需对应系统验证。

Mac 正式本地应用已完成 Flutter/Swift/Go 组合构建、签名和打包校验，产物仍为 `dist/macos/FreeV6.app`；未启动应用或改动系统网络。

## P3 结果

移除旧 SwiftUI 产品、25 个页面/应用文件及专用夹具；删除 Android 附带的桌面 Runner、上游网站、发布脚本、重复工具配置和仅验证这些旧打包器的测试。保留仍供公共 Dart 与主机测试使用的插件、核心及 hooks。合并当前 XPC v6 的资源、配置与会话说明后删除 v2–v5 文档；早期设计与冗长开发日志由 P0 Git 基线保留。

Android 静态检查与 62 项相关 Flutter 测试通过，删除后 ARM64 APK 构建通过；Swift 测试通过，环境跳过项保持明确记录。旧历史记录链接已指向当前验收索引。

## P4 结果

新增统一开发指南、平台版本读取与一致性检查、目录/链接/第三方来源检查；Android APK 与对应源码按版本和 build 存放。完善 Linux/Windows Go、Windows Rust/Web、Android Go/Flutter/Kotlin/APK 和 Mac Swift/Flutter/App CI，iOS/OpenWrt 不添加构建任务。Windows 发布标签新增 `windows-v*`，兼容既有 `v*`。

修正 helper 测试的隔离条件后，根 Go 源码测试与 vet 通过。Android 224 项 Flutter 回归测试和 Kotlin 单元测试通过；维护保护 7 项通过。其中 Kotlin 为 100 项，均无失败。

干净 Git 源码快照发现根 `state/` 忽略规则误排除了 Android 的 7 个业务文件，已改成 `/state/` 并补齐源码；Android 文档忽略也限定到本平台根目录。Gradle wrapper 随源码固定保存；新增源码包输入必须被 Git 跟踪的检查，自动生成的插件注册文件由构建生成、不进入源码包。

最终验证：

| 项目 | 结果 |
| --- | --- |
| 根 Go 源码测试、vet | 通过；干净 Git 源码副本再次通过测试 |
| Android 嵌套 Go 模块 | 干净源码中的 test、vet 通过 |
| Android Flutter | 224 项回归通过；工作区与干净源码静态检查通过 |
| Android Kotlin | app 74 项、service 26 项，通过 |
| Android APK | 原工作区与干净源码副本均完成 ARM64 Release 构建 |
| Android 签名 | 正式测试包仍为 `dev.freev6.mobile`，与原 0.1.2 包证书 SHA256 一致 |
| Swift | 193 项，无失败；9 项需要额外运行环境的测试跳过 |
| Mac Flutter | 干净源码静态检查和 30 项测试通过 |
| Mac App | Flutter/Swift/Go 组合构建、原本机身份签名、打包校验通过 |
| 维护与 Windows 静态检查 | 7 项维护测试、126 个 JS 模块、45 个图标、发布来源、版本、资源路径、源码跟踪、文档链接及工作流 YAML 解析通过 |
| 对应源码 | Android 源码包与 APK 校验文件通过；Mac 源码包与 App 内嵌摘要清单一致 |

Android 本地产物为 `dist/android/0.1.2-b2026111003/`；Mac 应用为 `dist/macos/FreeV6.app`，对应源码为 `dist/macos/0.5.7-b6/`。这次是整理后的本地构建，未升级产品版本、未替换已发布资产。

本地阶段分支顺序合入 `main`，只删除已完全合并的 `mac` 与本次任务分支。所有基线和整理提交仍在主线历史中；不推送、不修改远端。当前主线规则及后续命令见 [开发指南](README.md)。本次独立验证创建的临时源码副本在结束后清除，日志保存在 `build/repository-maintenance/`。

验收边界：未触发远端 GitHub Actions；Windows 原生 Rust/NSIS 构建与安装仍须 Windows runner；Mac 托管 CI 需要 arm64 和 Xcode 27+。未执行管理员服务安装、真实校园网络连接、手机真机 VPN 或 macOS 14 实机测试。Windows 自定义 UI、iOS、OpenWrt 没有启动实现。

## 远端整理（R0–R5）

2026-11-10，按后续授权完成远端备份、正常历史合并、旧分支清理、仓库信息与缓存整理。远端只保留 `main`；[PR #1](https://github.com/study-233/free-v6/pull/1) 的 6 项检查全部通过，包括 Mac App、Android APK/Kotlin/对应源码包，以及 Windows runner 上的 Rust 编译检查。删除 13 份过时或已合并任务专属缓存，释放约 5.96 GiB，保留主线有效缓存和运行记录。

主线保护、禁止新建 `codex/` 分支、日志/附件保留周期、备份位置及验证范围见 [远端整理记录](remote-maintenance.md)。上文 P0–P4 的“未推送、未触发远端 Actions”仅描述当时本地阶段；本节为其后续结果。正式发行、Windows 自定义 UI、新平台实现及真实网络验收仍未执行。

## 远端 Actions 精简

后续按用户要求取消重复的远端客户端构建，移除 Mac/Android 完整 CI 和 Windows 标签打包，改为单个 Ubuntu `checks` 任务：始终运行仓库/Web 静态检查，按路径决定是否执行共享 Go test/vet，5 分钟超时。主线门禁相应简化，平台完整验收改在本地执行；历史整合验证结果继续保留。当前配置见 [开发指南](README.md#ci-与验收边界)。

## 本地历史产物二次清理

2026-11-10，按用户追加要求清理 P1 后保留的历史 UI 测试应用、探针工作目录、截图/日志、空临时目录、上游参考克隆和旧版本分发归档，共删除 259 个顶层目标，释放约 3.06 GiB。上游参考克隆的固定版本已保存在正式组件来源记录中，检查确认没有未提交源码修改；生成的 Gradle 缓存随参考克隆一起删除。

`dist` 从约 577 MiB 降到 125 MiB，只保留 `dist/macos/FreeV6.app`、`dist/macos/0.5.7-b6/` 对应源码以及 `dist/android/0.1.2-b2026111003/` 的 APK、对应源码和校验文件。同版本但仍使用旧目录布局的历史产物也已删除。

发现 `build/account-automation/signing-fixture` 中仍有历史签名材料，先迁到仓库外私有备份 `FreeV6/Development/backups/local-cleanup-20261110T063933Z/historical-macos-signing-fixture/`，4 个文件逐一比对摘要，目录权限 0700、文件权限 0600，然后删除工作区旧副本。当前 Mac/Android 正式本地测试签名和原有备份保持原状。

保留当前工具链、依赖与编译缓存、Android 模拟器、设计参考、当前测试使用的固定核心/规则数据及维护记录。删除前复查 Git 跟踪、文件占用和 launchd 引用，没有停止用户进程。删除后保留分发产物的 146 个文件摘要一致，Android APK/源码校验通过，Mac 对应源码 621 个文件与应用内清单一致，仓库结构检查通过。本次未更改产品源码、未重新构建或启动网络。逐项清单与校验记录位于本地 `build/repository-maintenance/local-cleanup-*.json`。

## 上游同步（2026-11-10）

从本地主线 `5cd2fec` 创建 `chore/sync-upstream-20261110`，合并 `evansrrr/free-v6` 的 `bcf3819268fa9a9202111e227e75e01e2338f154`，包含上次共同基线 `c528f26` 之后的 13 条上游提交。使用保留双方历史的合并提交，验证后快进本地主线；本次不推送、不创建发行版。

同步内容包括 Windows helper 动态回环端口、单实例与残留进程识别、失败日志、权限与网络快照的 Win32 调用、分阶段热点/DNS 恢复、停止后的状态竞态修复，以及备用配置 HTTP/1.1 直连、暂时性失败重试、UDP 防直连兜底。

冲突处理与保留范围：

- 将上游 `web/`、`src-tauri/` 的更新落在现有 `apps/windows/`；旧根目录 Tauri 配置保持删除，只将版本更新迁入当前配置。Windows Cargo/Tauri/Web 版本同步到 0.5.3；Mac 0.5.7-b6、Android 0.1.2-b2026111003 保持原版本。
- 保留多平台 README、Mac/Android 源码与 UI、XPC/worker 协议、共享夹具、第三方源码/许可证及来源记录。未实现 iOS 或 OpenWrt。
- 保留 `study-233/free-v6` 的公告、下载与反馈来源、公开 `profiles/` 路径和发行方缓存隔离；`notice.json` 保持备用配置关闭、空公告列表。协议与隐私新增内容按本发行版的公开配置来源和 Mac 脱敏日志策略调整。
- 备用配置网络修复放入 `internal/app`，Windows helper 与 Mac worker 继续共用实现。保留调用方 context 取消、数值 HTTP 状态脱敏和失败不覆盖已有配置；Windows 单独接入本地失败日志，Mac 不落完整入口。UDP 兜底扩展到 Windows，同时保留已有 Mac 规则和校验契约。
- 上游分类测试迁入共享层，新增瞬时失败/响应中断重试、重试次数上限、取消、DNS/证书错误、访问门禁、大小上限、错误脱敏测试。新增 Windows 前端隔离测试覆盖动态端口、旧壳回退、token 更新重试和停止后的过期状态响应。

验证结果（本地日志：`build/upstream-sync-20261110/`）：

| 项目 | 结果 |
| --- | --- |
| 共享 Go | `go test -timeout=180s ./cmd/... ./internal/... ./mobileapi/...`、`go vet` 通过；Mac worker 相关 race 检查通过 |
| Windows Go | windows/amd64 全部根源码测试包交叉编译、vet，以及 helper/CLI 构建通过；未执行 Windows 测试二进制 |
| Linux Go | linux/amd64 根源码范围构建通过 |
| Android Go | 嵌套 `apps/android/core` 的 test/vet 通过；android/arm64 `go build ./mobile` 通过，包含共享业务依赖 |
| Android Flutter | pub get、analyze 无问题；FreeV6、core、本地化与引导相关 224 项回归通过；源码和锁文件无变化 |
| Mac Swift/worker | Swift 共 193 项，0 失败，初次 17 项因夹具/环境跳过；已有固定资源补跑后，其中 4 项集成测试通过，剩余 13 项仍未执行。真实 worker 协议/持久化/退出探针通过，测试子进程全部退出 |
| Windows Web | 4 项 `node --test scripts/windows/test-web-runtime.mjs` 通过；app.js 语法、126 个模块与 45 个图标检查通过 |
| 仓库检查 | 7 项维护测试、版本一致性、目录/文档链接/源码跟踪/第三方来源、发布来源和 Git diff 空白检查通过 |

首轮 Go 检查发现合并新增日志函数缺少 `fmt` 导入，补齐后完整 test/vet 通过。Windows 新依赖 `golang.org/x/sys v0.47.0` 获取后完成交叉编译。

验证边界：当前是 Apple Silicon Mac，未执行 Windows 原生 Rust/Tauri 编译、NSIS 打包、安装和 Win32 运行测试；本机 Rust 工具链也未安装 rustfmt，未将语法解析当作 Rust 编译验证。未重建 APK 或 Mac 分发 App，未做真机 VPN、系统服务安装、真实校园网络、最低系统版本验收，未改动用户网络或停止用户进程。Mac 仍跳过的测试涉及额外进程/服务夹具及临时 Keychain 条件，不将跳过计作通过。

### 后续远端交付

同日按用户追加授权，将同步提交 `f94c1ab` 推送到自有仓库的 `chore/sync-upstream-20261110`，通过 [PR #4](https://github.com/study-233/free-v6/pull/4) 交付。上文“不推送”描述的是此前本地阶段，本节为后续远端操作的记录。

核验 `main-protection` 要求分支与主线同步、GitHub Actions 的 `checks` 成功，禁止删除主线及非快进强推，没有绕过权限。使用普通 merge commit 保留上游和本仓库历史，合并后清理任务分支并同步本地 `main`。PR 检查与合并后主线 CI 均需确认成功，最终合并 SHA、运行链接及检查结果保存在该 PR 与 [CI 运行记录](https://github.com/study-233/free-v6/actions/workflows/ci.yml)。

远端 `checks` 执行仓库/Web 静态检查和本次共享 Go test/vet；其成功不扩大上文平台实机验收范围，不触发安装包或正式发行。GitHub 连接器缺少 PR 写权限，写入操作通过本机已登录的 GitHub CLI 完成，未更改仓库保护或 CI 配置。

## Windows Flutter 重构准备 W0

2026-11-10，用户确认采用 Flutter + Windows 原生宿主替换 Web/Tauri，首期保留 Go helper、网络和权限实现；界面风格与页面结构对齐当前 Mac，保留 Windows 原有功能。用户有 Windows 电脑配合后续验证。

从已同步的 `main`（`81843cb`）建立 `refactor/windows-flutter-plan`，完成 [实施方案](windows-flutter-refactor.md)：功能矩阵、16 条 helper 路径、mihomo 控制器调用、原生宿主职责、WebView 偏好迁移、安装身份兼容、W1–W5 交付条件及 Windows 验收清单。同步 Windows README、开发入口和平台边界说明。

验证：仓库结构/文档链接/版本/来源检查通过；4 项现有前端隔离测试通过；126 个 JS 模块检查、`app.js` 语法和差异空白检查通过。准备阶段只改文档，未创建 Flutter Windows 工程、改产品代码、替换当前 Tauri 构建、升级版本或发布产物，未运行真实网络或停止用户进程。

验证边界：未执行 Windows 原生构建、安装、WebView 数据迁移及系统功能测试；这些属于后续阶段的完成条件。尤其不能将 helper 数据目录保留等同于 WebView 流量历史/壁纸已迁移，也不能将 Tauri NSIS hooks 直接当作 Flutter 安装器使用。

## Windows Flutter W1 源码与本机验证

用户授权按阶段实施，随后明确先在 Mac 写完源码，再由用户推送 GitHub、在 Windows 拉取编译验证。任务分支改为 `refactor/windows-flutter`；W0 文档提交为 `79cba11`。从 Mac 基线原样复制 209 个视觉/第三方文件，保留上游许可及补丁，并在 `b430e70` 单独提交机械复制。

新增固定 Flutter 3.47.6 的 Windows 工程、锁定依赖、独立预览身份、内存演示入口及 C++ 最小桥接。隐藏 `--host-probe` 提供后续 Windows Dart/C++ 往返验证；当前预览不启动 helper、不请求管理员权限、不操作真实用户数据。新增本机/Windows 检查脚本、第三方 SHA256 校验、只读旧安装信息收集脚本，以及带允许清单的界面偏好导出和解码契约。

本机验证：Flutter analyze 无问题，7 项 Dart/组件测试通过（含 1280×800 与 720×480 布局），2 项偏好导出 Node 测试通过，209 个固定来源及 1 项本地主题适配哈希核验通过。测试使用合成数据，Flutter 测试运行器因沙箱回环端口限制在授权环境运行，未启动实际代理。

W1 源码及本机检查完成，Windows C++ 编译、桥接探针、旧安装注册信息和真实 WebView 数据读取仍待用户在 Windows 验证；未将这些待验项计作通过。偏好迁移采用版本化导出/导入契约，W4 接入旧界面导出入口和新客户端导入；自动读取旧 profile 的路线尚未验证。按用户安排继续 W2–W4 代码，不切换正式入口。

## Windows Flutter W2 界面

完成 Mac 风格的侧栏、仪表盘、节点、配置、日志和设置面板，使用 Windows Ctrl 快捷键。页面通过独立 ClientModel 契约操作，演示实现仍只使用内存合成数据；包含热点、F6、自启、核心/WARP、外观、更新及旧界面备份入口。直连选项默认隐藏，开发者模式开放后才展示。

本机 Flutter analyze 通过；页面导航、配置 URL 错误、Windows 设置项和原有基础测试通过。额外生成明亮宽屏及深色紧凑窗口的所有页面与设置图，补齐测试渲染器的中文和图标字体后人工检查；产物保存在 `build/windows-flutter-visual/`，不打包本机系统字体。Windows 字体、DPI、原生窗口和系统功能仍待原生验收；本阶段界面使用演示模型，真实操作在 W3 接入。

核对旧 HTML 后修正准备文档：运行中的退出弹窗仅有“取消/停止并退出”，内部 `quitDirectly` 函数不代表存在可让用户保留连接直接退出的按钮。迁移按实际交互保留。

## Windows Flutter W3 真实接口与原生宿主源码

接入现有 helper 的动态回环端口/Bearer 接口和独立 mihomo 控制器凭据，覆盖连接、IPv6 门禁、启动重试、WARP、设置、热点状态、节点/测速、流量、核心下载、公告和更新。新增带备份恢复的界面偏好存储、导入/导出、动态取色、纯黑、壁纸、原生背景效果和季节反馈。状态代数丢弃跨设置写入、停止和分组切换的过期响应，测速并发上限 6。

新增 `live` flavor 及独立入口：C++ 宿主保留 `freev6-desktop.exe`、生产单实例 mutex、安装根路径、管理员 manifest、StartupApproved 门禁、静默启动、托盘和 F6。helper 使用每次启动随机 token、动态端口和私有环境块；只管理自身创建的子进程。退出/更新等待 helper 确认停止，更新再次校验固定缓存路径及 SHA256。默认演示入口和 `--host-probe` 不启动 helper。

Flutter analyze 与 23 项离线测试通过，包括两种凭据隔离、401 端口/token 刷新、设置保留/回滚、过期状态/节点/测速响应、6 路并发、失败停止阻止退出/更新、备份恢复及页面布局。Windows C++、DWM 背景回退、F6/托盘、管理员启动、安装器执行、真实网络和系统恢复仍待用户原生验证。本机没有运行 helper 或改动网络，也没有修改共享 Go 业务。

## Windows Flutter W4 迁移、打包与源码交付

新增旧 WebView 的独立 JSON 导出入口与复制兜底，只读取允许的 UI 偏好，不初始化另一套应用或访问 helper token。Flutter 接受旧 v1 备份及包含减少动态效果的 v2 备份，重复导入覆盖指定值、不累加流量。界面偏好写入串行化，损坏或缺失主文件时可恢复有效 `.bak`。已发布的旧二进制没有新增导出按钮时，仍需最后一版带导出入口的 Tauri 构建；没有宣称自动解析 WebView profile 或已完成实机迁移。

新增 Windows x64 构建脚本、独立 NSIS 安装器、只读进程占用检查、按本安装路径撤销自启、精确卸载文件清单，以及构建前后源码摘要一致性检查、许可证/Flutter notices/对应源码 ZIP/SHA256SUMS。默认保留 config/state/runtime 和旧 WebView；安装/卸载不会强杀代理。沿用客户端/helper 文件名、HKCU 卸载项及既有安装路径，系统范围旧安装明确停止迁移，留待实机确认。正式版本源和 Tauri 构建入口保留，未执行 W5 或发布候选。

收尾修复包含连续 Ctrl+数字切页的焦点保持、资源刷新/重新注册的过期状态保护、旧流量统计基线、公告链接与未读标记、启动失败后的组件重连、原生资源绝对路径，以及 Flutter 3.47.6 flavor 实际产物目录。视觉回归增加页面内容断言，确认抓到的是各自页面，而非仅检查未溢出。

最终本机验证：

| 检查 | 结果 |
| --- | --- |
| Flutter | analyze 无问题，30 项离线 Dart/界面回归通过 |
| 视觉 | 1280×800 明亮、720×600 深色且 1.3 文本缩放，全部页面与设置截图检查；截图保存在 `build/windows-flutter-visual/` |
| 旧 Windows Web | 4 项原接口测试 + 3 项偏好导出测试通过；127 个 JS 文件与 45 个图标检查通过 |
| 源码打包 | 2 项合成夹具测试通过：允许清单、许可/源码归档及构建后源码变化阻断；不运行夹具二进制 |
| 固定来源 | 209 个来源文件、4 项已登记视觉适配摘要通过；固定源码采用 LF，避免 Windows checkout 换行影响校验 |
| Go helper | `GOOS=windows GOARCH=amd64 CGO_ENABLED=0 go build -trimpath -buildvcs=false` 成功，产物确认为 Windows x86-64 PE；未执行该二进制 |
| 仓库 | 7 项维护测试、结构/文档/版本检查与 Git 差异空白检查通过 |

Windows C++ 编译/宿主探针、PowerShell/NSIS 执行、UAC/托盘/F6/DWM、旧安装/升级/卸载、实际偏好迁移、下载更新和真实校园网络仍待用户在 Windows 验证。Mac 没有 Windows 原生工具链，未把源码审查、Dart mock 或 Go 交叉编译计为这些测试通过。未改共享 Go、Mac、Android 源码，未启动真实 helper/代理，未停止用户进程。用户自己的 `output/` 品牌产物未修改或纳入提交。

交付步骤见 [Windows Flutter 验收手册](windows-flutter-acceptance.md)。本轮仅本地提交；按用户安排由用户随后推送 GitHub、在 Windows 拉取编译。W1–W4 源码与本机检查已完成，W5 正式切换和旧代码删除等待原生验收。

## 2026-11-10 小猫图标统一接入

按用户确认的造型绘制并细修五款 SVG，最终默认改为奶牛猫；其余为橘猫、炫彩猫、四色猫、地球猫。共用身体、前爪、五官和单弧尾巴，保留渐变，修正花纹接缝、耳朵切角、前爪色块台阶和尾根凸起。资源与清单位于 `assets/branding/cats/`；SVG 生成和平台导出脚本位于 `scripts/branding/`，共享 `icon.svg`、PNG 与 ICO 均采用奶牛猫。

Mac 设置增加五款选择，通过现有宿主偏好保存，更新 Dock 图标；Android 主题页增加选择器，通过系统 launcher alias 保存和切换桌面入口，关于页同步显示；Windows Tauri 设置更新窗口、托盘、侧栏及本地选择。Android 仅切换入口别名，不禁用真实 MainActivity，不调用 VPN 生命周期，切换失败保留原有选择。Windows 安装包与快捷方式、Mac Finder 图标保持默认奶牛猫。当前 Windows Flutter 重构在另一个活动分支进行，本分支不修改其尚未提交的界面和后端。

平台资源从 SVG 导出，包括 Mac AppIcon、Android 手机/TV、自适应与单色资源、Windows helper 嵌入图标。Android 自适应图标保留圆形遮罩安全区；Mac/Android 对应源码包包含 SVG 和生成脚本。构建、测试日志位于本地 `build/branding-review/`。本任务临时 worktree 被外部清理后，从已保存 SVG 和本任务操作记录恢复到仓库内 `.worktrees/cat-icon-themes`；任务改动与当前 Windows 重构工作目录隔离。

验证完成：五款 SVG 与用户确认版本逐字节一致；16/32/64/256/512/1024 像素共 30 次渲染的 alpha 轮廓一致且外圈透明；ICO 的 7 档尺寸有效。Mac 与 Android Flutter analyze 无问题；Mac 设置/无障碍 8 项、Swift 默认值/保存/非法值 1 项、Android 图标/本地化/规范/遮罩 34 项、Windows 选择及失败回退 3 项通过。Mac Flutter 原生 Debug 宿主构建通过；Android `compileDebugKotlin` 和 `processDebugResources` 通过，合并 Manifest 的 5 个 alias 均指向保持启用的 `com.follow.clash.MainActivity`。固定 `go-winres v0.3.3` 已重绘 Windows helper 的 `.syso`，Windows/amd64 helper 交叉编译通过。Web 127 个模块、45 个界面图标与发行来源检查通过。

扩大 Android `test/widgets/` 回归时，1035 项通过，旧更新功能 3 项失败；在未修改 Android 的原工作区复现同样的更新包校验和缺失更新按钮失败。两组测试随后均等待未完成的更新夹具，本任务仅中断记录过 PID 的测试进程；关闭测试通道的额外报错不计为产品回归通过或新失败。完整广泛回归未通过，不以本次相关检查替代。

验证边界：未运行 Windows Rust/Tauri 原生编译或 NSIS 打包，未进行 Android 真机桌面图标缓存验收或真实 Mac Dock 点击验收。未创建正式发行版、覆盖已安装应用、启动真实代理或停止用户进程；iOS/OpenWrt 保持占位。当前源码和可构建资源位于独立任务分支 `feat/cat-icon-themes`。

## 2026-11-10 图标分支合入 Windows 重构分支

按用户要求，将 `feat/cat-icon-themes` 的 `0872bce` 合入当前 `refactor/windows-flutter`（合并前 `5a13b42`），保留双方提交历史。维护记录的追加冲突保留双方完整阶段；Web 页面保留旧版偏好导出与新增图标选择入口。同步 Windows Flutter Runner 的 ICO 为共享奶牛猫默认图标，并将品牌生成脚本纳入 Windows 对应源码包。当前 Tauri 的五款选择功能保持生效；Flutter 候选继续遵循原有验收与正式入口切换计划。

合并后验证：仓库结构/版本/来源检查、7 项维护测试、2 项 Windows 源码打包测试、209 个视觉来源及 4 个补丁哈希、128 个 JS 模块、45 个界面图标、发行来源检查均通过；图标选择/旧偏好导出/Web 运行时共 10 项 Node 测试通过，Windows Flutter analyze 无问题。确认默认清单和共享 SVG 均指向奶牛猫，Flutter Runner ICO 与共享 ICO 逐字节一致，Web 中图标选择与偏好导出入口并存。本次未重复未改动的 Mac/Android 平台构建，既有 Windows 原生验收边界继续适用。

## 2026-11-10 GitHub 交付准备

用户追加授权将全部本地代码改动提交到自有 GitHub 仓库，并清理无用分支，替代此前仅本地提交的安排。Windows Flutter W1–W4 与小猫图标已汇入 `refactor/windows-flutter`，保留各阶段提交历史。刷新远端后确认本分支包含最新 `origin/main`，主线要求 GitHub Actions `checks` 成功且分支与主线同步，不绕过保护规则。

唯一未跟踪目录 `output/` 为图标导出与预览副本，现加入忽略列表并原地保留；其中最新五款 SVG、PNG、预览和默认奶牛猫清单均与已跟踪的 `assets/branding/cats/` 逐字节一致，生成脚本也已纳入 `scripts/branding/`。导出 ZIP、旧版预览和构建缓存不重复提交。清理仅针对已经合入主线的任务分支，工作树中的本地构建与验证资料保留。

本次交付不创建正式发行版或切换 Windows 正式构建入口。各平台原生验收边界及 Android 广泛回归的已知失败仍以上述记录为准；推送与主线合并的最终提交、检查结果以 GitHub PR 和 CI 运行记录为准。

## 2026-11-10 首个公开正式版文档准备

用户确认首发范围为 macOS 与 Android，安装验收及 Android 真机验证已经完成；明确 macOS 不进行 Apple 公证，按公开正式版准备，并要求准备完成后先交用户验收，不得擅自发布。以上实机结论来自用户确认，本次没有补做或代填真机测试，历史记录继续保留当时的边界。

从 `main` 的 `6621133` 建立本地 `release/first-public-docs` 分支。README 精简为品牌、界面、安装、致谢、MIT 与 Star History，推荐 macOS Homebrew 并保留 DMG/Android APK 下载入口；首页引用现有 macOS 离线窗口截图，原图来自隔离 QA 宿主，来源在发布准备文档注明，未使用测试测速数值作为性能宣传。没有可核实来源的 Android 真机截图，未用模拟器或上游图片冒充。

新增 [首发准备](../releases/first-public-release.md)，记录用户决定、当前版本与拟用标签、Homebrew 分发要求、About 草稿、两端正式 Release 文案及上线顺序。同步 Mac/Android 开发入口、Mac 验收索引与更新说明：Apple 公证不是本次发布条件，代码签名与完整性校验继续保留，应用内签名更新通道和 Homebrew 分发分别准备。第三方许可证、版权与对应源码要求保持原样。

本轮为文档交付，没有修改产品版本、构建脚本或应用内预览标识，也没有重新构建安装包。现有带 `preview` 文件名的本地产物不作为新正式包；最终构建、发行命名和带真实 DMG SHA256 的 Cask 仍在打包阶段处理。README 中的 Homebrew 命令为发布后入口，需与 Tap 和 Release 就绪后同步公开；About 保存在本地草稿，尚未修改远端。

验证：仓库结构、文档本地链接、平台版本、固定第三方来源与源码打包输入检查通过，Git 差异空白检查通过。文档改动未触发 Go、Swift、Flutter 或 Android 编译测试，未运行真实代理、停止用户进程或覆盖安装。未创建远端标签、Release 或 Homebrew 仓库，未上传发行资产、推送改动或更新签名通道。

## 2026-11-10 首个公开正式版本地打包

用户继续授权准备 macOS DMG、Android APK 与 Homebrew Cask，清理预览版标识，完成后先验收、不发布。沿用 `release/first-public-docs` 本地分支，将 Mac build 递增为 7、Android build 递增为 2026111004，保留两端版本号 0.5.7 / 0.1.2。此前文档阶段的“未生成产物”状态由本节和 [首发交付清单](../releases/first-public-release.md) 更新。

Android 七种 ARB 的简介、首次引导、手动更新提示统一移除测试版文案，通过 `intl_utils` 重新生成翻译代码，关于页改用 `freev6ManualUpdates`。构建显式指定 `APP_ENV=stable`，正式 APK 与源码归档去掉 `preview` 文件名。Mac 随包安装说明改为正式版，移除等待公证的内容；系统 DNS 操作的内部显示名称去掉 preview。隔离开发宿主保留原身份，网络、权限和服务生命周期实现未改变。

Mac 构建脚本新增 `FREEV6_APP_OUTPUT`，正式 App 构建到独立的 `dist/macos/0.5.7-b7/FreeV6.app`，没有替换旧 `dist/macos/FreeV6.app` 或系统安装。DMG 脚本按版本/build 生成 DMG、应用 ZIP、与 App 内摘要严格匹配的完整源码 ZIP 及 SHA256SUMS；两端归档脚本增加同名输出保护。Android 交付目录为 `dist/android/0.1.2-b2026111004/`。

首次签名对比发现当前主机缺少此前记录的私有签名和备份，构建器生成了新身份。用户明确确认“使用新签名作为首个正式版身份”。新 Android 证书 SHA256 为 `f6cbcb4aa014f1c09785a00342cd5a47f9d8bde90e52a11676c14e7fa9d0bf7c`，Mac 证书为 `d04a87b6c995a867aa0f087c09fc7e55692758d1ea52c85228493dfac03e1e70`。两端私有材料备份到仓库外 `~/Library/Application Support/FreeV6/Development/backups/first-public-20261110/`，核验目录 0700、文件 0600；未上传密钥、口令或备份。首发说明明确旧 Android 测试版不能覆盖安装、卸载会清除数据，Mac 旧钥匙串可能重新请求授权；后续发行须复用本次身份。

新增 `packaging/homebrew/Casks/freev6.rb`，版本为 `0.5.7,7`，绑定固定标签 `macos-v0.5.7-b7` 和真实 DMG SHA256，声明 arm64/macOS 14 最低要求，仅安装 App。没有自动关闭 Gatekeeper、清除隔离属性、移除用户配置或执行网络服务操作。Tap 尚未创建，远端 URL 尚未上线。

验证结果：

| 范围 | 结果 |
| --- | --- |
| Swift | 194 项中 175 通过、19 因额外进程/服务/Keychain 夹具条件跳过，0 失败 |
| Android | Flutter analyze 无问题；本地化、动态消息键、FreeV6 业务及引导共 22 项测试通过；ARM64 Release APK 构建成功 |
| Mac 分发 | DMG 只读挂载、拖放副本及 ZIP 解压复验通过；签名、Hardened Runtime、架构、最低系统、服务摘要与生产宿主检查通过 |
| Android 分发 | APK 签名有效，包 ID `dev.freev6.mobile`，versionCode 正确，只有 arm64-v8a 原生库且不可调试 |
| 对应源码 | Mac 667 个输入与 App 内清单/源码 ZIP 逐项一致；Android 2721 个输入构建前后不变且与源码归档一致 |
| Homebrew | Ruby 语法、DSL 解析及离线审计通过；未安装 homebrew/core，排除依赖该目录的 token_conflicts 检查；未运行在线下载、公证或安装检查 |
| 仓库 | 7 项维护保护测试、结构/文档/版本/来源检查、图标、发布来源和差异空白检查通过 |

所有发行摘要已复算，Mac App 内证书与持久签名证书一致。验证报告和日志位于 `build/first-public-release/`；中间生成的非 stable Android 构建保存在该日志目录，不属于交付物。当前 App/安装包是独立的待验收产物，本轮未运行真实代理或 VPN、替换用户应用、安装系统网络服务、停止用户进程或重新执行真机联网验收。未推送提交、创建远端标签/Release、上传资产、上线 Tap、修改 About 或更新签名通道。


## 2026-11-10 首发 macOS 异常启动退出修复

用户在首发验收中反馈关闭按钮及退出入口都会提示“退出前恢复未完成，已有安装文件不完整”。只读进程路径和界面检查确认，当前运行的是 `build/macos-release-runner` 中的 Xcode 中间 App，缺少最终打包时补入的助手、协议与隐私文档；正式 DMG 内的 App 已包含这些文件。此前按同名应用检查界面时未区分中间包与最终产物，后续验收使用明确的最终路径。

根因是 `settleNetwork` 在退出前重新检查服务安装，直接向上传递不完整安装错误，连未持有网络会话的首次启动窗口也被阻止退出。现仅在普通退出、未持有会话且错误明确为安装不完整时放行；保留已有会话的恢复检查、其他服务错误与升级前校验。四项隔离回归在修复前复现同一失败，修复后全部通过，涵盖异常退出、已有会话保护、升级保护和重开时发现遗留会话的恢复。

Mac 递增为 0.5.7 build 8，新的 DMG、应用 ZIP、对应源码与摘要保存于 `dist/macos/0.5.7-b8/`，Cask 与首发文档更新为新版本和实际 DMG 摘要。新增 `FREEV6_RUNNER_WORK` 以独立目录重建，不覆盖当前运行的中间 App；旧 build 7 产物保留。继续复用用户已确认的首发签名身份。Android 产物未改动。

验证：Swift 198 项中 179 通过、19 因额外夹具条件跳过、0 失败；7 项维护测试和仓库结构检查通过。新 DMG 的只读挂载、拖放副本、签名、架构、最低系统、服务摘要和 ZIP 复验通过，668 个源文件与包内清单及源码 ZIP 一致。Homebrew 继续只做离线解析和审计，排除需要本机尚未安装的 homebrew/core 的 token_conflicts 检查。证据位于 `build/first-public-release/macos-b8-*.log` 和更新后的 `verification.json`。

验证边界：本轮没有重新执行真实网络、管理员安装或 Android 真机测试，没有替换已安装 App、停止用户进程或更改现有系统服务；新包的实际关闭与退出交互仍交用户验收。未提交、推送、创建标签或发布版本。


## 2026-11-10 首发版本统一为 0.1.0

按用户要求将 macOS、Android 的首个公开正式版本统一为 `0.1.0`。为保持升级次序，平台内部构建号递增为 Mac `9`、Android `2026111005`；拟用标签为 `macos-v0.1.0-b9` 和 `android-v0.1.0-b2026111005`。Windows 版本及 iOS/OpenWrt 占位不变。保留此前异常安装退出修复、正式包标识与用户确认的首发签名；旧验收包原地保留。

同步权威版本清单、Mac 随包安装说明、平台开发入口、首发 Release 文案和 Homebrew Cask。重新生成两端正式安装包与对应源码，分别位于 `dist/macos/0.1.0-b9/`、`dist/android/0.1.0-b2026111005/`。Mac 构建使用独立 Runner 工作目录，未覆盖已安装或运行中的 App。

验证：两端 Release 构建成功；Android 静态分析无问题，APK 的 `versionName=0.1.0`、`versionCode=2026111005`、正式签名与 ARM64 非调试属性核验通过，2721 个源文件在构建前后与源码包逐项一致。Mac 版本为 `0.1.0 / 9`，协议文件完整，签名身份与已确认的首发证书一致；DMG 只读挂载、拖放副本、ZIP 解包及签名、架构、最低系统和服务摘要校验通过，668 个源文件与包内清单及对应源码一致。4 项退出回归和 7 项维护测试通过；此前 198 项 Swift 回归（179 通过、19 跳过）及 22 项 Android 相关测试的记录保留，本次仅版本元数据调整，没有重复未受影响的完整测试。

Cask 的版本、固定标签 URL 与新 DMG 实际 SHA256 已同步，继续进行 Ruby 语法、Homebrew DSL 解析与离线审计；未安装 homebrew/core，仍排除依赖它的 token_conflicts 检查。检查报告保存在 `build/first-public-release/verification.json`，本轮日志使用 `*-010-*` 文件名。

仍等待用户验收。没有执行公证、真实联网或管理员安装，没有提交、推送、创建远端标签、发布 Release、上线 Tap、修改 About 或启用更新通道。


## 2026-11-10 精简首发 Release 正文

按用户要求将 macOS、Android 的公开 Release 正文分别整理为 `docs/releases/macos-v0.1.0.md` 和 `android-v0.1.0.md`，仅保留版本、系统支持、安装入口及旧 Android 测试版迁移这一必要说明。删除正文中的功能复述、SHA256 展示、附件清单、安全提示和内部发布流程；首发准备页改为链接这两份正文，并移除直接展示的安装包摘要。

本轮仅修改发布文档，安装包、源码包、校验文件和 Cask 的实际摘要均保持原样。文档链接与仓库检查通过；未重新构建或运行无关测试，未发布。


## 2026-11-10 加入 Android 首页实机截图

用户提供 Android 首页实机截图，原样复制为 `docs/images/android-home.jpg`，与现有 macOS 窗口截图在 README 中并列等高展示，点击可查看原图。同步首发准备页的素材来源和完成状态，移除缺少 Android 截图的过时说明。已核对原图与仓库文件逐字节一致、两张图片尺寸及 README 的本地图片链接。

本轮仅修改文档和图片，未改动应用行为、安装包、源码包或 Cask。既有源码包仍保留打包时的 README 快照，与当时的构建输入及 Mac 包内源码清单对应；新增截图在当前仓库首页展示。未发布。


## 2026-11-10 首发发布授权与预检

用户明确要求发布新版本，授权范围为此前确认的 macOS、Android 0.1.0 正式包、对应源码、精简 Release 正文、README 实机截图、仓库 About 及独立 Homebrew Tap。保留平台构建号、首发签名和不进行 Apple 公证的决定，不启用应用内更新通道。

远端 main 基线仍为 `6621133`，没有既有 Release 或冲突标签。主分支规则集要求 `checks` 且严格与 main 同步，按任务分支、CI、合并流程交付。再次核对正式产物及对应源码归档，全部摘要与已验收文件一致；构建后仓库仅增加截图与发布文档，应用代码和构建输入的非文档部分保持一致。归档保留构建时文档快照，发布标签包含后续 README 图片及发行记录。


## 2026-11-10 0.1.0 正式发布完成

退出修复与首发整理分别提交为 `fb8438e`、`a30142b`，通过 [PR #6](https://github.com/study-233/free-v6/pull/6) 合入 main；PR 与合并提交的 `checks` 均通过。两个附注标签 `macos-v0.1.0-b9`、`android-v0.1.0-b2026111005` 均指向 `232f7b73ec6a3a7a9d120eddd4ad335b52358abf`。

[macOS 0.1.0](https://github.com/study-233/free-v6/releases/tag/macos-v0.1.0-b9) 与 [Android 0.1.0](https://github.com/study-233/free-v6/releases/tag/android-v0.1.0-b2026111005) 已公开，`draft=false`、`prerelease=false`；正文采用用户确认的精简内容，不展示 SHA256。两个 Release 共 8 个安装包、源码包与摘要附件，逐项核对 GitHub 返回的大小及摘要与本地一致后才公开。

已创建公开 [Homebrew Tap](https://github.com/study-233/homebrew-tap)，首个提交 `ce46948` 包含经审核的 Cask、安装说明与许可证；线上 Cask 与本地逐字节一致。匿名下载 DMG 的摘要与 Cask 匹配，Android APK 的匿名下载入口返回 HTTP 200。仓库 About 已更新为正式版描述、下载入口及七个主题，README 包含用户提供的 Android 首页截图。

验证资料保存于 `build/first-public-release/publish/`。本轮没有安装或启动产品、修改系统网络、进行 Apple 公证或启用应用内更新通道。发布后的本次提交仅同步文档结果，不移动发行标签或替换已发布附件。


## 2026-11-10 统一每版本一个 Release

用户纠正发布布局：同一软件版本只保留一个 Release，不按平台拆分。0.1.0 统一为 `v0.1.0`、标题 `FreeV6 0.1.0`，沿用原发布提交 `232f7b73ec6a3a7a9d120eddd4ad335b52358abf` 与已验收安装包；macOS build 9、Android build 2026111005 及签名保持不变。八个附件集中到同一页面，精简正文合为一份。旧平台标签作为构建历史保留，重复 Release 在附件完整核验后移除。

版本工具、Mac 更新包 URL、Homebrew Cask 与活动文档统一使用 `v<版本>` 规则；原平台构建号保留在资产文件名内。增加统一标签与更新下载地址的离线回归，连同 7 项维护测试共 9 项通过；仓库、发行来源及 Cask 离线检查通过。此次仅调整发行布局和打包工具，不重新构建或替换已发布安装包；历史源码归档仍对应原构建输入。


## 2026-11-10 精简公开附件与发布文案

按用户要求移除 Release 正文及活动发行清单中的旧 Android 测试版迁移提示。公开安装包统一采用 `FreeV6-0.1.0-macOS.dmg`、`FreeV6-0.1.0-Android.apk`；Mac 应用 ZIP 与两端对应源码也去掉 build 和架构后缀，源码保留 `-source` 标识。Release 不再提供三个 SHA256 校验附件，剩余五个正式附件。同步文档下载链接与 Homebrew Cask 的 DMG 地址。

仅调整现有 GitHub 附件名称和发布展示，不重新构建、重签或修改安装包及源码内容；本地构建目录、校验文件和签名记录保留，Homebrew 使用实际 DMG 摘要。仓库结构、发行来源与 Cask 语法检查用于核验本次文档和链接变更，不重复应用构建、安装或真实网络测试。

## 2026-11-10 Flux6 官网与品牌首页

用户要求借鉴 FlClash 官网并更换项目名，最终选定英文名称 `Flux6`。在 `feat/project-website` 分支新增 `site/` 与 `scripts/site/`，仓库 README 同步使用 Flux6。网页从 FlClash 固定提交 `be84736605527034689c95bf27828ff27d912c5e` 改编，保留上游 GPL-3.0 许可证、各原始文件 Git blob 和本地改动记录；来源入口见 [网站说明](../../site/README.md)及 [来源清单](../../site/UPSTREAM.json)。

沿用参考站的排版、暖灰配色、背景动效、双语与主题切换、下载标签页、更新日志搜索及键盘交互。改用仓库现有猫咪图标、macOS 隔离截图、Android 实机截图和实际功能介绍。公开下载只列 macOS Apple Silicon 与 Android ARM64，五个发行附件的名称、大小、SHA-256 按 GitHub v0.1.0 元数据核对。构建时嵌入发行数据与双语日志，无需浏览器访问 GitHub API；无 JavaScript 时仍保留安装链接及日志。网站构建无外部依赖，产物为 `dist/site/`，预览服务仅绑定 loopback。

官网明确注明当前 0.1.0 安装包仍使用 FreeV6 名称；本轮未改变应用显示名、包 ID、安装路径、签名、配置目录、Homebrew Cask、仓库 URL 或已发布资产，也未重打包客户端。iOS/OpenWrt 继续仅占位，Windows 未列为已发行下载。

验证：静态构建、JavaScript 语法、网站本地资源/链接、仓库结构、9 项维护测试、图标、发行来源、128 个既有 Web 模块和差异空白检查通过。内置及备用 CUA 浏览器连接超时后，用户明确授权 Playwright；在隔离 Chrome 中完成 320/390/768/1024/1440px 检查，无横向溢出、损坏图片或浏览器错误。验证下载 URL、命令/摘要复制、平台标签和键盘切换、搜索匹配/空态/Escape、双语与主题持久化、普通动画模式和禁用 JavaScript 的回退。视觉复查修复平台名在窗口改变后被旧像素宽度裁切的问题，改为字体相对宽度；最终桌面/手机截图与参考站联合对比通过。详见 [设计 QA](../../site/design-qa.md)，本地截图及检查结果位于 `build/site-qa/`。

验证边界：仅网页与文档改动，未重复 Go、Swift、Flutter、Android 或 Windows 构建；未启动实际客户端、代理/VPN，未停止用户进程或修改系统服务。没有提交/推送、创建 PR、注册站点、调整 GitHub Pages 或进行线上发布。

## 2026-11-10 Flux6 全平台品牌与 0.1.0 重打包

用户明确授权统一项目名、重新打包替换 0.1.0、部署 GitHub Pages 并更新 About。界面、菜单、七种语言、安装包、构建脚本、当前文档和发行来源统一为 Flux6；仓库目标名称为 `study-233/flux6`。保留应用 ID、原签名、钥匙串标识、服务名称、加密缓存命名空间及 Windows 数据/注册表路径。历史记录、上游署名与技术内部标识不做破坏性重命名。macOS 登录项补充旧名称识别与迁移，使用安全临时目录完成回归。

新正式包为 macOS 0.1.0 build 10、Android 0.1.0 build 2026111006。两端签名与已发布正式版一致；macOS DMG、应用 ZIP、源码 ZIP 与 Android APK、源码 tar.gz 均构建完成。668 个 macOS 源文件与包内清单及归档一致；2721 个 Android 输入构建前后及归档一致。原发布资产和元数据留存，不覆盖本地旧构建。

共享 Go 与 Android 嵌套模块测试/vet 通过；Swift 199 项中 177 通过、22 按夹具条件跳过、0 失败；Android analyze 及 19 项相关测试、macOS Flutter analyze/31 项测试、Windows Flutter analyze/30 项测试通过。仓库结构、9 项维护测试、45 项图标、发行来源、128 个 Web 模块、2 项 Windows 打包工具测试通过。官网改名后的五档宽度、交互及无 JS 回退复验通过。日志与摘要保存在 `build/flux6-release/`，浏览器记录在 `build/site-qa/`。

本轮仅构建、单元测试、隔离夹具及只读包验证，没有启动产品网络/VPN、执行管理员安装、停止用户进程或更换签名身份。Windows 源码品牌同步，但本机未进行 Windows 原生构建，也不发布 Windows 资产。Pages、Release 和 Tap 的线上结果在后续完成记录中补充。

## 2026-11-10 Flux6 发布与官网部署完成

[PR #10](https://github.com/study-233/flux6/pull/10) 已合入主线 `0a256d7bc28c68341c145318e76a03ad7b373f27`；PR 与主线 `checks` 均成功。仓库已改名为 [study-233/flux6](https://github.com/study-233/flux6)，本地 origin 同步更新。用户授权替换的 `v0.1.0` 标签现指向该合并提交；用原标签对象 `c1052ea3c0512a567f98e32f902d1a687ae71f3d` 的精确 lease 保护远端更新，原提交 `232f7b73ec6a3a7a9d120eddd4ad335b52358abf` 继续保留在历史记录和原平台标签中。

[Flux6 0.1.0](https://github.com/study-233/flux6/releases/tag/v0.1.0) 保持正式版与 Latest，现包含五个 Flux6 名称的新附件。先上传全部新文件并逐项核对 GitHub 返回的大小、SHA-256，再移除旧名称附件。匿名下载 DMG 的实际摘要与本地及 Cask 一致。旧五个文件和发布元数据仍保存在本地旧发行目录及 `build/first-public-release/release-before-flux6.json`，本轮未将私钥或口令上传。

[Homebrew Tap](https://github.com/study-233/homebrew-tap) 已更新至 `52d8f1c`，包含 Flux6 Cask、0.1.0/build 10、新 DMG 摘要、安装说明和 `freev6` → `flux6` 的迁移映射。Ruby 语法与 Homebrew 本地 DSL/离线审计通过；未安装 homebrew/core，排除依赖该目录的 token_conflicts 检查。线上 Cask 和迁移文件与本地逐字节一致，没有运行 brew install/upgrade 或更改用户安装。

[GitHub Pages 部署](https://github.com/study-233/flux6/actions/runs/42836218561) 已成功，官网为 https://study-233.github.io/flux6/，启用 HTTPS。仓库 About 与 Tap 官网链接均指向该地址，主题中的旧品牌已替换为 flux6。线上页面在隔离 Playwright/Chrome 中完成 320、390、768、1024、1440px 验证：无横向溢出、损坏图片或控制台错误；下载链接、双语/主题持久化、复制、键盘操作、日志搜索与无 JS 回退通过，线上 release.json 与本地已验证附件元数据完全一致。截图和记录位于 `build/flux6-release/site-live/`。

另外通过 Windows Go helper 的 amd64 交叉编译；这不等于 Windows 原生安装或运行验证。所有既有测试边界继续有效：本轮未执行实际 VPN/代理联网、管理员安装、真机覆盖安装、Apple 公证，也未停止用户进程。后续维护记录提交不改动签名产物、对应源码或发行标签。

## 2026-11-10 统一代理规范与仓库技能

借鉴 FlClash v0.9.3 的 `AGENTS.md` 和五个技能，固定来源为 `be84736605527034689c95bf27828ff27d912c5e`。根入口增加按平台阅读导航、任务范围、生命周期归属、生成代码、隔离验证和检查结果报告要求，保留 Flux6 原有分支、签名、联网、第三方来源及预留平台约束。来源文件映射、本地适配与 GPL-3.0 许可见 [代理规范来源](../../.agents/UPSTREAM.md)。

按用户要求，删除 Android 内的五个技能及旧索引，在根 `.agents/skills/` 维护 `localization`、`ui-work`、`core-platform`、`ui-performance`、`pre-commit-quality-review`，名称不加前缀。Android 的架构、命令、设置归属、界面与编码参考保留，入口改为引用 [统一技能索引](../../.agents/skills.md)。根忽略规则仅开放这套技能、索引和来源许可，本地代理状态继续忽略。技能按 Mac Swift/XPC、Android ServiceState、Windows Go helper 和各端实际文案机制适配，未引入上游 hooks、子代理配置或发布流程。

验证：五个技能通过 `skill-creator` 的 `quick_validate.py`；根仓库检查通过；新增及修改的代理文档本地链接、代码路径、技能名称唯一性、Android 技能目录移除、GPL 原文一致性、文案扫描命令和 Git 忽略边界均已核对；`git diff --check` 通过。校验依赖只安装到临时目录。此次为代理文档与配置整理，没有修改应用代码或构建/源码打包脚本，因此没有重复平台编译、安装、签名或真实联网验收；现有验证结论不因此扩大。

用户随后要求提交全部本地遗漏改动，本轮将独立工作树中的该组改动提交，并与最新 Flux6 主线合并；保留完整的官网、重打包和发布记录。新增代理文档中的项目名同步为 Flux6。按 pre-commit-quality-review 的文档整理分流跳过结构审查；复核五个技能格式、71 个本地链接、许可一致性、忽略边界及仓库检查。当前已发布 0.1.0 安装包和对应源码归档保持原发布快照，不因代理文档更新而重打包。

## 2026-11-11 macOS 缺失服务启动配置恢复

用户从 DMG 和 Homebrew 安装 0.1.0 后均遇到“已有安装文件不完整”。本机确认旧服务仍运行，服务程序、恢复工具及登记文件存在，但 `/Library/LaunchDaemons/dev.freev6.network-service.plist` 缺失。原安装器要求四份文件同时存在或同时不存在，而无事务记录时恢复操作直接返回，因而无法继续修复。经管理员授权，本机核对锁、事务、会话和代码身份后补回固定配置，再用已发布 App 的安装器更新旧服务并登记当前 App；界面确认“服务已就绪、未连接”。该单次处置与后续源码修复的验证分别记录。

源码新增受限恢复：在安装锁和网络锁内先完成已有事务恢复，仅当 plist 缺失且其他三份文件通过安全读取、代码签名、运行保护及登记身份校验时，原子重建固定 launchd 配置。单独恢复不启停服务；安装、升级及卸载在保存回滚快照前重建，以便升级失败后仍可启动旧服务。现有文件、其他不完整安装、不可信代码、网络会话和未完成事务继续受到原有保护。App 内维护改为使用当前随包安装器，使升级用户可以获得新的恢复逻辑；root 副本仍支持误删 App 后的独立维护。安装协议、UI、签名身份及版本未改变。

验证：三项故障回归先在原实现上复现失败；新增八项安装器测试和一项维护工具选择测试，并扩展多用户登记回归。完整 Swift 共 208 项，186 项通过、22 项因未提供额外集成夹具跳过，0 失败。受限环境内的既有进程、Unix socket 及 ACL 夹具失败后，在普通用户环境复验通过。独立 Release App 构建、签名与打包校验通过；首次打包因 PATH 缺少 Go 停止，指定现有 Go 工具链后完成。真实签名安装载荷的五项非管理员探针通过，包括错误摘要、放宽保护客户端及非 root 安装拒绝。仓库结构和差异空白检查通过，日志位于本地 `build/macos-service-repair/`。按 pre-commit-quality-review 的局部修复分流跳过结构审查，已核对实际改动、身份边界与回滚路径。

验证边界：源码修复使用隔离目录和模拟服务控制器验证，独立签名产物未执行管理员安装、系统重启、卸载或真实 VPN 联网；不把此前本机单次恢复记为新实现的实机验收。此次只提交修复源码和文档，不覆盖已发布附件、移动发行标签或改变 Apple 公证状态。Flutter、共享 Go、Android 和 Windows 源码未改动，未重复其专属测试。

## 2026-11-11 macOS 与 Android 应用内更新本地准备

按用户要求接入两端正式更新通道，随后明确要求“先不要发布”。使用独立 `feat/app-updates` 工作目录，保留原目录中另一项 macOS 服务修复。候选版本为 macOS 0.1.1 / build 11、Android 0.1.1 / build 2026111101；没有提交、推送、创建标签或 Release，没有部署 `macos-updates` 分支，也没有更改官网、Homebrew 或已发布的 0.1.0。

macOS 构建默认嵌入 Flux6 的 HTTPS 更新地址和公开 Ed25519 公钥，支持已有环境变量覆盖；正式更新身份由 Sparkle 工具生成，私钥位于仓库外私有目录、专用钥匙串及私有备份中。更新包重新签名时显式使用原代码签名钥匙串。DMG 从已经签名的更新 ZIP 解包产物制作，确保两种安装方式提供同一 App。

Android 恢复关于页“检查更新”和首次引导结束后的自动检查，沿用现有偏好、下载进度、SHA256 校验及系统安装确认。查询和下载使用强制 TLS 验证的 Flux6 自有源，GitHub API 限流时只接受同一仓库的正式版本跳转。ARM64 APK 名称与准备的发布附件一致；未发布的 Android 架构使用网页下载回退。上游来源和贡献者链接保留。手动检查增加重复请求保护，复用已有七种语言文案，没有修改 ARB 或手工修改生成文件。

验证：Swift 199 项中 177 通过、22 因外部夹具条件跳过、0 失败；六项隔离原生更新探针通过，覆盖实际升级、坏包签名、未签名清单、取消安装、取消下载和安装许可前宿主退出。macOS Release 构建、签名清单与 ZIP 验签、DMG 只读挂载和拖放副本检查通过，669 个归档源码与 App 内清单及当前文件一致。Android analyze、42 项更新相关测试及 27 项 UI 规范测试通过；含 390/900 dp、明暗主题的关于页交互检查。Android Release APK 构建和 2716 个源码归档文件核对通过。两端公开证书摘要均与 0.1.0 一致；仓库链接/版本/来源检查、9 项维护测试及差异空白检查通过。

本地交付物位于该工作目录的 `dist/release/0.1.1/`：macOS DMG、签名更新 ZIP、签名 appcast、Android APK、两端对应源码和统一 `SHA256SUMS`。验证报告位于 `build/app-updates-validation/validation.json`，发布步骤和密钥保管见[应用内更新准备](../releases/in-app-updates.md)。0.1.0 两端均需手动安装一次带通道的新版本。

验证边界：没有部署公开更新源、替换已安装应用、执行管理员系统服务升级、启动真实代理/VPN、进行 Android 真机覆盖安装或 Apple 公证。隔离升级通过不等同于以上验收完成。macOS 正式清单尚未上线，候选当前访问该公开地址会失败，不能把本地准备描述为线上更新已开放。

## 2026-11-12 0.1.1 提交与发布准备

macOS 与 Android 的更新候选基于主线 `83b212f`。已整理[用户发行说明](../releases/v0.1.1.md)，核对两个平台对应源码、六份候选文件的 SHA256 和签名清单引用的 ZIP 名称与大小。发布来源检查覆盖 Android 更新仓库、macOS 公钥及清单地址，仍支持仅检出 Windows 的工作目录。

应用源代码与上一轮签名构建一致，沿用上述本地构建和测试结果。Android 真机覆盖安装与 macOS 公开源升级仍待验收。

## 2026-11-12 上游更新准备

本地准备分支 `chore/sync-upstream-20261112` 基于 Flux6 远端主线 `be1bef5`。上次同步点 `bcf3819` 到上游主线 `68d93c3` 共 7 个提交、12 个文件。源码标签 `v0.5.4` 位于 `8e99541`，之后一个提交只改上游说明和公告。核查时 GitHub 的最新正式 Release 为 `v0.5.3`，按 `v0.5.4` 查询公开 Release 返回 404。动态 helper 端口和残留进程处理已在上次同步中纳入。本轮差异没有修改跨平台协议、依赖版本或许可证。[上游提交差异](https://github.com/evansrrr/free-v6/compare/bcf3819...68d93c3) · [上游源码标签](https://github.com/evansrrr/free-v6/tree/v0.5.4)

| 上游提交 | Flux6 接入建议 | 验证要点 |
| --- | --- | --- |
| `822e507` 启停按钮 | 优先移植到 Windows Web。启动成功或停止返回时使在途状态查询失效。Windows Flutter 候选已有忙碌标志和操作完成时的代数校验。 | 在现有 Web 回归里补上“发出停止 → 发出轮询 → 停止完成 → 旧轮询返回”，以及启动时的对称时序。后续轮询应能反映真实变化。 |
| `73193fa` 停止时恢复 DNS | 分开评估减少 `netsh` 命令和异步恢复。当前快照只记录服务器地址，无法区分静态配置与 DHCP 下发的地址。上游在后台恢复期间可删除快照并返回成功，新启动可能与旧恢复并行，退出 helper 也可能中断恢复。首轮建议保留 helper 等待恢复结束的顺序。 | 用空地址、单协议、双协议和旧快照验证命令及顺序。Windows 上核对 DHCP/静态配置、快速重启和停止后立即退出，再评估耗时。 |
| `e2d49c7`、`96482c2` 刷新 | 上游最终实现会重载 WebView。Flux6 的 `autoRun.startupHandled` 只存于页面内存，重载可再次触发启动时自动连接。建议保留当前数据刷新，增加可见的刷新反馈。 | 开启自动连接、手动停止、点击刷新后仍应停止。核对节点和公告确实更新。 |
| `870875a` 流量环 | 可独立移植对数绘制，图例和详情继续展示实际字节数。 | 验证零流量、单方向流量和上下行差距悬殊的样例。 |
| `8e99541`、`68d93c3` 版本与文案 | 保留 Flux6 的 README、公告源及版本策略。上游版本作为来源记录，Windows 是否升版留到其发行准备时决定。 | Flux6 基线为 Windows 0.5.3、macOS/Android 0.1.1。 |

`git merge-tree` 预演得到 5 个冲突路径。根 `README.md` 与 `notice.json` 沿用本项目内容。Windows 的 `apps/windows/src-tauri/Cargo.toml` 与 `apps/windows/web/index.html` 涉及版本和品牌，旧根路径 `src-tauri/tauri.conf.json` 涉及删除与修改冲突。当前配置位于 `apps/windows/src-tauri/`，选取修复时需同时核对自动合并的 `Cargo.lock`、`CHANGELOG.md` 与配置中的版本。

现有主线的 4 项 Windows Web 测试、128 个本地 JS 模块、9 项维护测试、仓库检查和 macOS 主机上的 `go test ./internal/network ./cmd/freev6-helper` 通过。helper 的回环测试夹具在沙箱中被拒绝绑定端口，在普通用户环境重跑通过。额外的 Node VM 探针模拟了停止期间发起的轮询：主线收到过期响应后回到运行中，相同输入下预演树的 Web 代码保持已停止。另一组内存夹具验证了自动连接开关打开时的手动停止场景：在原页面刷新状态排队 0 次，重新创建页面后排队启动 1 次。此次仅完成差异评估与基线验证；Windows 原生构建、系统 DNS 恢复和停止耗时仍待实际接入后验证。

## 2026-11-12 接入上游修复并重新准备 0.1.1

从 Flux6 主线 `be1bef5` 接入上游至 `68d93c3`。Windows Web 在启停成功后丢弃旧状态响应，覆盖定时轮询和手动刷新。刷新保留当前页面、自动连接会话及焦点，在数据请求结束后解除忙碌状态。流量环对上传、下载使用对数权重，图例保留实际字节数。

Windows helper 在恢复 DNS 前只读枚举网卡，按接口名、索引及协议族比对有序服务器列表。相同配置跳过 `netsh`，列表变化、接口缺失或枚举失败时沿用已有恢复命令和顺序。停止路径在 helper 的原有锁内等待恢复结束。Windows 工程保留独立版本 0.5.3，生产入口仍为 Tauri。

本地 0.1.1 发行候选重新签名构建为 macOS build 12、Android build 2026111201。两端沿用原证书。六份附件及统一校验文件位于本工作树的 `dist/release/0.1.1/`。清单文件自身的 SHA-256 为 `41e52897e3ba4a2da5fb8496d7942dd4a50ecc94d152aeada32e6e35f168eb56`。安装和早期试用者升级步骤见[发行说明](../releases/v0.1.1.md)。

| 验证范围 | 本轮结果 |
| --- | --- |
| Windows 与共享 Go | 根模块和 Android 嵌套核心的 test/vet 通过。Windows/amd64 的根模块测试包交叉编译、vet 和 helper 构建通过。DNS 夹具覆盖地址相同、单协议变化、地址优先级变化、恢复 DHCP 与无当前快照时的回退。 |
| Windows Web | 8 项运行时回归通过。隔离 Chrome 用浅色 720×520 和深色 1080×760 验证流量环、字节图例、连续点击刷新、忙碌状态和减少动画。 |
| macOS | DMG 只读挂载和拖放副本、Sparkle 更新 ZIP 与清单验签、原代码签名证书、669 项源码与 App 内清单均通过。带独立身份的 build 11 测试宿主通过本地签名清单安装并重启 build 12 候选副本，确认新进程加载 Flutter 和 App 框架。 |
| Android | APK 的签名、应用 ID、版本、ARM64 架构及 2716 份对应源码核对通过。隔离 Android 15 模拟器从旧 0.1.1 APK 覆盖安装到新 build，首次安装时间一致。公开更新检查使用软件版本号，同为 0.1.1 的早期 APK 需手动覆盖安装。 |

日志及截图位于本地 `build/release-validation/`。Windows 原生安装、真实 DNS 还原及性能数据、macOS 管理员服务升级、Apple 公证和 Android 实体手机仍待相应环境验证。独立修复分支 `fix/macos-missing-launchdaemon` 上的 `d30d15b` 不在该候选基线中。

## 2026-11-12 Flux6 0.1.1 正式发布

[发行 PR #15](https://github.com/study-233/flux6/pull/15) 合入主线 `1774308`，文件树与签名构建使用的 `40c58d0` 一致。标签 `v0.1.1` 指向合并提交。[PR 检查](https://github.com/study-233/flux6/actions/runs/43239351926)和[主线检查](https://github.com/study-233/flux6/actions/runs/43239610303)均通过。

[Flux6 0.1.1](https://github.com/study-233/flux6/releases/tag/v0.1.1) 于新加坡时间 2026-11-12 22:47 公开并设为 Latest，面向 macOS Apple Silicon build 12 及 Android ARM64 build 2026111201。草稿中的旧 build 11 更新 ZIP 已移除。发布前逐项核对了七个附件的名称、大小与 SHA-256，包含 DMG、更新 ZIP、签名清单、APK、两端对应源码和统一校验文件。Windows 只更新源码。隔离升级、签名证书、安装与测试边界见[本轮候选记录](#2026-11-12-接入上游修复并重新准备-011)。

匿名下载的 macOS DMG 和更新 ZIP 与签名发行包逐字节一致。[正式 Sparkle 清单](https://raw.githubusercontent.com/study-233/flux6/macos-updates/appcast-arm64.xml)（提交 `7d5600d`）和 [Homebrew Cask](https://github.com/study-233/homebrew-tap/blob/4050e6b9346c972b6cb40b86cd9ad5dcdf1b4b8c/Casks/flux6.rb) 均已从公开地址取回复核。官网使用同一 Release 的实际附件与发布时间，隔离浏览器验证了 macOS 与 Android 下载入口及校验文件链接。

## 2026-11-13 原版 Windows Tauri 本机编译与离线预览

基于 Flux6 主线 `8e9e202`，复核原作者的 `e5b5b64`。自上次同步点以来，上游仅变更 README 和变更日志。沿用原版 Web/Tauri 和 Go helper，修正迁入单仓后的构建钩子工作目录、安装卸载提示和连接日志中的品牌名。Windows 仓库检查使用与 Git 一致的路径分隔符。Flutter 工作暂缓。

本机编译 x64 MSVC Release 和 NSIS 安装包，沿用仓库 Windows 版本 0.5.3。独立身份的 Tauri 离线预览加载同一套 HTML、CSS、JavaScript，普通用户权限运行。已在 WebView2 窗口查看仪表盘、接入点和设置并截取实际仪表盘。预览使用合成流量和节点，直属子进程只观察到 WebView2。Web 和偏好回归 12 项通过，128 个本地 JS 模块检查通过；Go 单元测试与 vet、仓库维护检查、发行来源和字形检查通过。真实连接、DNS/热点恢复、签名、安装升级不在本次预览验收范围内。


## 2026-11-13 原版 Windows 节点下载测速

原版 Web/Tauri 接入 Windows Go helper 的节点下载测速。接入点或链式分组支持单节点、整组串行、取消和按速度排序；失败节点后继续，切换会话时清除旧结果。沿用 macOS 的固定 Cloudflare HTTPS 目标、单节点 10 秒和 32 MiB 限制、首字节后的平均 MB/s。原有延迟测试继续单独显示。每次启动核心建立独立认证的回环入站和隐藏选择组，测速前后核对端口所属 PID，结束时复位 REJECT。升级前已在运行的核心需要重新连接一次以创建测速通道。

本机 x64 MSVC Release、离线预览和 NSIS 构建成功。全部根模块 Go 测试和 vet 通过。固定 Windows mihomo v1.19.31 的归档和程序均核对仓库 SHA256；在无 TUN、无 DNS 的独立回环夹具验证未认证入站返回 407，完整下载和中途取消均经过指定的 B 节点（A 0 次、B 2 次），当前节点仍为 A、隐藏组复位 REJECT。另测零字节、超限、错误响应和限时部分采样。15 项 Web 回归与 128 个本地 JS 模块检查通过。在独立 WebView2 预览操作单节点、整组、取消、延迟与按下载速度排序，截图使用合成数据。没有执行安装升级或真实校园网下载。

## 2026-11-13 Windows 接入点测速与排序界面

接入点工具栏使用原版 Material Web 排序菜单，收起时显示当前排序，展开时列出完整方向。整组延迟和下载测试并排。卡片分别显示当前节点、延迟、下载速度和单节点测速操作。

Web 回归 16 项通过，覆盖三种排序、未测速与失败节点的位置以及排序后保留节点选择。128 个本地 JS 模块、图标字形检查通过。独立 WebView2 预览使用合成数据验证单节点重测、取消、整组测速、按速度排序与选中态。仓库源码清单检查在实际索引中提示两个新增 Go 测速文件尚未跟踪，通过独立的临时 Git 索引纳入二者后检查通过。

## 2026-11-13 Windows 本地测速历史与自动优选

Windows helper 按上游网络与代理分组保存时间、延迟、下载速度、失败状态和手动固定选择。后台每轮串行抽测当前节点与一个候选，单节点最多 1 MiB，按两轮比较和冷却期为新连接选点。历史文件采用临时文件替换，重新连接后可恢复固定节点，断开时可查看最近使用的分组历史。

根 Go 模块测试及 vet、Windows Web 回归、字形和模块检查通过。固定版本 mihomo 回环夹具核对了手动固定、读取持久化数据后恢复选择、返回自动、连续两轮速度样本触发实际核心切换和手动选择优先。WebView2 离线预览验证固定 B、延迟和下载历史、返回自动模式。Windows x64 NSIS 安装包通过完整性检查；解包后的 helper 与本机 Release 构建一致，桌面程序除 Tauri 的 NSIS 标识外逐字节一致。本次未安装覆盖已有软件或启动真实校园网连接，实际速度收益留待寝室网络测试。

## 2026-11-13 Windows 核心控制端口回退

原版 Windows 安装版会在 9090 绑定失败时请求系统分配一个可用的 IPv4 回环端口。helper 在核心启动前保留该端口，启动后核对监听进程，并将实际端口随启动和状态响应返回。流量、节点列表、延迟、下载测速和优选使用本次会话的控制端口。未声明动态端口能力的旧客户端继续使用固定端口约定。

Windows 独占套接字回归和占用 9090 的真实 mihomo 回环夹具通过。夹具关闭 TUN 和 DNS，验证新端口上的测速、固定、自动切换、端口恢复和 PID 校验。18 项 Web 回归、128 个 JS 模块检查、根 Go 测试和 vet 通过。生成 x64 NSIS 修复包并完成完整性验证。未在报错的寝室电脑安装或连接校园网。

## 2026-11-13 Windows 稳定下载优选与切换记录

Windows helper 通过单连接测速的持续时间、时间片速度下四分位和下载成功率比较节点。它轮换历史候选和未测候选，独立目标确认故障，限额延长采样，并在核心确认后保存逐次切换原因。手动单连接与 4 连接共享 32 MiB 单节点上限、分别显示结果。延迟采用三次探测的成功样本中位数并记录超时数。

根模块 Go 测试和 vet、20 项 Windows Web 回归、128 个 JS 模块及仓库检查（临时索引）通过。固定 mihomo 的回环夹具验证四路下载、动态端口、冷却期内故障切换和重读历史；独立 WebView2 预览在深浅主题及不同窗口宽度下验证了测速选项、手动固定和切换记录。正式 x64 NSIS 测试安装包通过完整性检查并与本次 host/helper 构建逐字节核对（host 含 NSIS 标识）。升级安装、校园网实效和整晚稳定性由寝室电脑验证。

## 2026-11-13 Windows 多接入点分流

Windows Web/Tauri 客户端启用内置 WARP 接入点并发分流。28 个接入点均可候选，默认 4 路，界面可即时选择 2、4 或 8 路。Go helper 按当前网络恢复选择，在内存中观察持续下载的连接并复测掉速及恢复。核心通过轮询组和可更换成员的选择组处理新连接。链式出口、校园备用配置和旧客户端保留已有选点路径。

根 Go 测试、vet、21 项 Windows Web 测试、128 个 JS 模块及仓库检查（临时索引）通过。固定版本 Mihomo 的 28 节点回环夹具验证三档分流、真实连接的节点归属、测速复核、恢复、固定和偏好保存。独立 WebView2 预览验证默认 4 路、切换 8/2 路、手动固定再恢复自动，以及深浅主题和窄宽窗口。生成本地 x64 NSIS 测试安装包。回环节点使用合成代理，真实校园网吞吐、WARP 并发稳定性与升级安装有待实际环境验证。

## 2026-11-15 Windows helper 改名

Tauri 和 Flutter 均打包并启动 `flux6-helper.exe`。共用构建脚本校验产物的文件描述 `Flux6 Helper` 和原始文件名。两套 NSIS 安装器在新文件就位后迁移指向本安装目录的旧 helper 自启动项，再清理旧文件。任务管理器的自启动开关沿用原有注册表值。

macOS 上已通过根 Go 测试和 vet、Windows x64 helper 和测试包交叉编译、Windows helper vet、11 项 Web 测试、Flutter 分析和 30 项测试，以及源码打包检查。从 x64 EXE 提取的文件描述和原始文件名均符合预期，从对应源码包重新生成的资源对象与入库版本逐字节一致。NSIS 3.13 使用合成负载编译了 Flutter 安装脚本，并在测试模板中编译了 Tauri 的安装与卸载钩子。完整 Windows 客户端构建、安装升级与卸载、注册表迁移和任务管理器显示仍待 Windows 实机验证。

## 2026-11-15 Windows Tauri 0.1.1 补发与 macOS 启动检查

Windows x64 与 macOS、Android 共用正式版本号 0.1.1。Windows 安装包从 `911f28d` 构建，已追加到 [v0.1.1](https://github.com/study-233/flux6/releases/tag/v0.1.1)。Windows runner 运行 Web 和 Go 更新回归、构建 Tauri NSIS 安装器并静默安装，核对主程序版本、helper 与 GeoSite 文件。源码归档记录了构建提交。已匿名取回 [Latest 清单](https://github.com/study-233/flux6/releases/latest/download/version.json) 和其中的安装包，核对安装包 SHA256 为 `c2620aac25299b1d2ba3d156b9828813bd46110af49bad7bfb2413dc2f74a9da`。本次 Windows 验证覆盖全新安装，旧开发版迁移和真实代理连接尚未经实机验证。[Windows 构建记录](https://github.com/study-233/flux6/actions/runs/43686886905)

macOS 下一版在用户同意首次使用协议后默认每次启动检查一次，可在设置中关闭。安装仍需用户确认。三项独立签名包测试覆盖无新版、拒绝安装后保留旧版、同意安装后重启进入新 build。Swift 共 200 项，178 项通过，22 项因缺少可选集成夹具跳过。Flutter 分析、31 项测试、本地 Release 构建及临时签名的完整性检查通过。公开的 macOS 0.1.1 build 12 仍使用手动检查。

## 2026-11-15 项目发布技能

新增 [release](../../.agents/skills/release/SKILL.md)，统一发行说明、公开附件和更新通道的发布顺序。新 Release 只写用户可见变化和必要的升级操作，省略 SHA-256 校验附件。已对照 `v0.1.1` 源码记录 Android 旧版应用内升级对该附件的依赖。

技能格式、索引与链接、Git 忽略规则、仓库检查、发行来源和 9 项维护测试通过。本次仅修改技能及仓库指引，未构建客户端或执行发布。

## 2026-11-15 远端分支整理

[桌面更新渠道 #17](https://github.com/study-233/flux6/pull/17)、[流量统计与 Android 图表 #18](https://github.com/study-233/flux6/pull/18)、[macOS 服务恢复 #13](https://github.com/study-233/flux6/pull/13) 和 [Windows Tauri 整合 #19](https://github.com/study-233/flux6/pull/19) 已合入主线。Windows 使用会话的动态控制端口获取内核累计流量，安装器可迁移旧 helper。macOS 的签名更新清单继续由 `macos-updates` 分支提供。

旧 Windows FlClash 原型可从标签 `archive/windows-flclash-prototype-20261115` 恢复。macOS build 11 的旧分发草稿保存在 `archive/distribution-build11-20261115`，已发布的 0.1.1 使用 build 12。

macOS 服务安装与修复的 25 项 Swift 测试通过。Windows 的 19 项 Web 与离线预览测试及 2 项源码打包测试通过。[Windows Actions](https://github.com/study-233/flux6/actions/runs/43691981527) 从整合提交构建了 x64 NSIS 安装包，在干净的 runner 上静默安装并核对了版本与 helper。旧版覆盖升级与真实网络仍属设备验收范围，本次没有发布新安装包。

## 2026-11-15 Android 直接下载更新 APK

Android 更新从正式 Release 直接下载 APK，由 PackageInstaller 核验包名与签名。已发布的 0.1.1 需手动覆盖安装一次才能使用新流程。发布技能精简为三步，保留简短文案和省略校验附件的规则。

Flutter 分析和 6 个相关测试文件的 58 项测试通过，覆盖无校验附件的 APK 下载、失败、取消和保留的桌面校验。测试使用模拟下载服务，未执行真机安装或发布。

## 2026-11-15 上游同步与 Flux6 0.1.2 候选

已合并上游 `68d93c3..e5b5b64` 的两笔文档更新，补全上游赞助者致谢并删除重复的更新记录。三端统一准备 0.1.2，macOS build 为 13，Android build 为 2026111501，Windows 继续使用 Tauri x64。正式更新清单在发布时切换。升级操作见[发行说明](../releases/v0.1.2.md)。

候选源码为 [0906f3e](https://github.com/study-233/flux6/commit/0906f3eb34dd59a7f88e987fdcc50ba785e4e1b8)。macOS 更新 ZIP 和清单通过 Sparkle 验签，DMG 从同一份已签名 App 打包并通过只读挂载和复制检查。Android APK 沿用原签名，安装包内的应用 ID、版本和 arm64 架构均与发布配置一致。[Windows x64 构建与静默安装记录](https://github.com/study-233/flux6/actions/runs/43694197279)对应同一提交。本轮未做 Android 真机覆盖安装、Windows 旧版覆盖升级或 macOS 公证。

## 2026-11-15 正式发布 Flux6 0.1.2

[Flux6 0.1.2](https://github.com/study-233/flux6/releases/tag/v0.1.2) 已设为 Latest，标签指向候选构建提交 `0906f3e`。三端共九项附件。Windows 的公开 Latest 地址已返回本次 x64 安装器清单。匿名下载的 macOS ZIP 与候选包一致，随后将[原签名清单](https://github.com/study-233/flux6/commit/8dfe09117dfbdf1875448d2bc7d46bab20772b47)部署至 `macos-updates`。已从客户端的公开地址取回同一份清单，版本为 0.1.2、build 13。本轮验证覆盖公开分发链路，设备安装范围见上节候选验收记录。

## 2026-11-15 Homebrew 发布 Flux6 0.1.2

[正式 Tap](https://github.com/study-233/homebrew-tap/commit/609aa8613149b211a448c14b6d7a3fbfc84a166c) 的 Cask 使用 0.1.2 build 13 的 Apple Silicon DMG，摘要取自已发布的 GitHub 附件。刷新该 Tap 后，本机 Homebrew 的 `brew upgrade --cask --dry-run study-233/tap/flux6` 列出 `0.1.1,12 -> 0.1.2,13`。本次验证覆盖升级识别，未执行应用替换。

## 2026-11-20 本地缓存与任务分支清理

维护脚本清理了 68.8 MiB 安装测试产物和 12.80 GiB 编译缓存，复查两组清单均为空。README 分支 `chore/readme-badges` 和 `fix/readme-star-history` 已分别随 PR #28、#29 合入主线，本地分支和失效的远端跟踪引用已移除。仓库检查和 9 项维护测试通过。本次验证未涉及客户端构建或设备安装。

Windows FlClash 原型保存在本地分支 `feat/desktop-update-channels` 和归档标签 `archive/windows-flclash-prototype-20261115`，两者均指向 `9290f22`。旧发行草稿分支 `release/0.1.1-distribution` 已在本地删除，其末端提交 `d4d6426` 可从标签 `archive/distribution-build11-20261115` 恢复。

## 2026-11-20 统一客户端基线盘点

已将 FlClash v0.9.3 标签检出并核对为 `be847366`，对照主线 Android 和归档 Windows 原型的 Git 文件对象，记录[来源、功能映射和迁移进度](unified-client.md)。远端分支与开放 PR 已核对，维护者确认以 GitHub 可见代码为准，选定固定上游与主线 Android 派生源码作为共同基线。

本机使用已有合成夹具运行了根 Go 配置与移动接口专项、Android 嵌套 Go 核心的 MASQUE 解析测试，以及 Mac 的 3 项 DesktopNodeCatalogTests，均通过。覆盖业务配置、28 个接入点的嵌入核心解析和 Mac 节点目录；统一工程构建、Windows 本机编译、安装升级和真实连接仍待验收。

阶段二已建立[三端候选工程的组装与构建入口](../../apps/flux6/README.md)。Flutter 固定锁依赖解析、全工程分析和节点分组切换组件测试通过。Mac 已构建 arm64 独立预览并核对应用标识和深度签名；Android 调试 APK 已核对 arm64 ABI、独立包名和启动 Activity，并检查清单没有 VPN/代理服务。Windows x64 的测试与编译脚本已落地，原生结果待验。以上范围为隔离预览，未安装正式客户端或启动网络核心。

## 2026-11-20 统一预览 Windows x64 验证

在 Windows 11 25H2 x64（26200.9711）验证 `refactor/unified-client-baseline` 的 `7eb2e9b`。使用 Flutter 3.47.6、Go 1.27.3、Rust 1.99.0 编译。当前用户创建插件符号链接时权限不足，`scripts/unified/check-windows.ps1` 在首次依赖准备阶段停止。随后在同一临时工程按 Flutter 的插件清单创建 17 个目录联接，以 `flutter pub get --offline --enforce-lockfile` 复核依赖，确认锁文件与源工程的 SHA256 一致。为本次进程选用含 Windows MSVC 目标的 Rust 工具链，并设置 `NO_PROXY=127.0.0.1,localhost,::1` 供测试器连接本机。

`flutter analyze --no-pub --no-fatal-infos`、`flutter test --no-pub test/unified_node_groups_test.dart`（1 项）和 `flutter build windows --release --no-pub` 均通过。已核对 EXE 的 AMD64 标识，包内 7 个分组的名称和成员顺序与共享夹具一致。启动后可见独立窗口和分组首屏。

窗口退出验收失败。两次对本次启动的预览窗口发送 `WM_CLOSE`，进程均以 `0xC000041D` 异常退出，其中一次全程未截图。具体出错模块待定位。本轮仅覆盖统一客户端的合成数据预览，安装升级、系统集成和真实网络仍待验证。

Windows 关闭故障的候选修复将离线预览引擎的销毁移到消息循环返回之后，先释放 Flutter 和插件，再结束 COM。验证脚本增加普通用户的插件目录联接回退和 `-CheckWindowExit`，只操作本次启动的预览进程。具体崩溃模块尚未从 Windows 调用栈确认，关闭修复等待同机复测。

## 2026-11-20 统一客户端的 WARP 配置准备

[Android 完整客户端候选](../../apps/flux6/README.md)沿用既有 Flutter 设置页和 Android 服务。arm64 调试构建通过，APK 清单含 `com.follow.clash.service.VpnService`，包名为 `dev.flux6.unified.client.dev`，版本为 0.1.2（2026111501）。候选 Flutter 分析通过，Android app 与 service 共 100 项 JVM 测试通过。尚待真机安装、VPN 授权和连接验证。

Mac 上通过 22 项 Flutter 测试，覆盖配置准备、设置页、核心服务及预览。新增测试用隔离的桌面进程和本机 IPC 生成 WARP 配置，检查校园规则及 28 个代理的解析与顺序，再关闭该核心。注册接口复用共享 Go 的设备校验，保留 Android 原有设备名和凭据格式。根项目指定包和 Android 嵌套核心的 Go 测试及 vet 均通过。Windows 验证脚本已包含同一 IPC 测试，原生结果待验。本次使用合成凭据，未注册账户或接管设备流量。

## 2026-11-20 Windows 统一预览退出与配置复测

同一台 Windows 11 25H2 x64 开发机拉取至 `5a7bb61`，包含退出修复 `2d35a3b`。执行 `scripts/unified/check-windows.ps1 -CheckWindowExit`，脚本自动为 17 个插件建立目录联接并离线复核依赖锁。Flutter 分析、节点分组组件测试和 x64 Release 构建均通过。已核对 PE 架构为 AMD64，包内 7 个分组的名称及成员顺序与合成夹具一致。

窗口退出仍失败。脚本调用 `CloseMainWindow()` 后等待 15 秒超时。另行启动两次预览，按本次 PID、窗口类 `FLUX6_UNIFIED_PREVIEW_WINDOW` 和标题 `Flux6 Preview` 找到可见首屏窗口，再发送 `WM_CLOSE`，两次均以 `0xC0000005` 退出。上一版同机结果为 `0xC000041D`。具体故障模块尚未定位。

脚本因关闭超时而中断后，在同一候选目录执行 `flutter test --no-pub test/unified_desktop_profile_test.dart`，使用本次构建的 Rust DLL 和 Go 核心，通过 Windows 命名管道验证合成凭据配置准备、28 个节点的解析和顺序、校园绕过规则以及停止后返回空闲状态。安装升级与真实网络连接未测。

根 Go 模块指定包的测试和 vet 均通过。Android 嵌套 Go 模块在 Windows 上的 vet 和 28 节点专项通过，全套测试有两项失败。配置测试清理临时目录时 `cache.db` 仍被占用，代理校验测试期望错误路径包含 `/outside` 而 Windows 返回反斜杠。已在旧提交 `7eb2e9b` 和本次提交单独复现这两项。

## 2026-11-20 Windows 托盘插件退出修复

同机原生调用栈显示，Flutter 销毁视图控制器时进入 `tray_plugin.dll`，随后在 `FlutterDesktopViewGetHWND` 发生访问冲突。托盘插件析构时调用 `Hide()`，即使从未显示图标，也会为取消恢复定时器去查询已失效的 Flutter 视图。插件现在在显示图标时保存所属窗口句柄，使用该句柄管理定时器、图标和菜单。隐藏后到达的旧定时器消息会被忽略。

关闭探针按本次启动的 PID 和独立窗口类等待可见窗口，发送 `WM_CLOSE` 并检查退出码。全新候选的 `check-windows.ps1 -CheckWindowExit` 从锁定依赖、分析、节点测试和 x64 Release 构建，到关闭窗口和后续命名管道配置测试均通过。另行连续关闭三次普通预览，退出码均为 0。临时夹具实际调用原生托盘显示接口后，分别保持图标和先隐藏图标再关闭，两次退出码也均为 0。PowerShell 5.1 和 7 的关闭探针均通过。

Windows 托盘、菜单、管理器及生命周期相关的 31 项 Flutter 回归通过。全插件测试额外暴露了三项旧的宿主兼容问题：两个 Linux 图标测试使用正斜杠断言，一个 macOS 源码断言依赖 LF 换行；这三项均在未修复的 `7eb2e9b` 候选上复现。安装升级和真实联网未测。

## Windows 完整界面开发交接

本分支在当前 Android 派生的 FlClash 源码上恢复归档 Windows 业务接入，复用现有 Windows LiveModel、Go helper 和原生 HostBridge。完整候选的入口、语言生成与验证命令见[候选工程](../../apps/flux6/README.md)。Windows 原生编译和真实会话验收由 Windows 开发分支继续。

## 2026-11-21 Android 与 macOS 统一应用

Windows 完整候选已在单独的 `feat/unified-windows-client` 分支交接，Mac 上的 28 项 Windows 离线回归通过。Android 与 macOS 的[统一工程](../../apps/flux6/README.md)在同一入口选择平台宿主。Android 沿用 FlClash 的设置与 VPN 服务。Mac 使用共享的 FlClash 导航和节点分组控件，保留现有账户、设置与网络宿主。从已记录的 Mac Prism 来源复用侧栏按钮的无障碍标签。签名升级候选显式校验五个预期框架并固定相应签名散列。

Mac 隔离宿主的命令探针验证选点、连接、过期会话请求拒绝、断开、退出与重新打开。它替换 QA 副本的 Dart 驱动；公共界面另由组件测试验证。用已发布的 Mac 0.1.2 build 13 与候选在专用目录测试设置、六个加密链式节点和流量历史，回退后旧 worker 能读取候选写入的变更。Android 在 API 35 arm64 专用模拟器的飞行模式下完成正式 0.1.2、同签名统一候选、正式 0.1.2 的三次启动及合成文件保留检查。

统一工程的 23 项 Flutter 回归覆盖 WARP 准备、节点分组、菜单导航和节点页的原生设置入口。Mac 原有 Flutter 测试 31 项通过。使用临时钥匙串和本地 Sparkle 更新夹具验证了合成凭据的升级访问。Android 与 Mac 的对应源码包均已在无 Git 元数据的目录重新组装。

验证覆盖隔离会话、安装兼容性和本地签名包。实际设备的 Android VPN 授权与撤销、锁屏重连，Mac 的钥匙串首次授权、特权服务升级与真实路由恢复，以及公开更新仍待验收。

## 2026-11-21 Windows 统一客户端原生接入

基于 `feat/unified-windows-client` 的交接提交 `9215fbe`，Windows Flutter 模型在启动时向现有 helper 请求动态控制端口，并在状态刷新时读取当前端口和凭据。端口或凭据变化会清除旧的节点和采样状态；旧 helper 省略端口字段时继续使用 9090。显式返回无效端口时暂停控制请求，保留 helper 报告的连接状态。

[Windows 完整候选检查](../../apps/flux6/README.md#windows-完整界面候选)包含离线业务回归、预览宿主探针与 live x64 构建，并为 live 目录配齐 Go helper 和 GeoSite。Windows 本机的 Flutter 分析、22 项统一客户端业务测试和 31 项 Windows 模型与组件测试通过。合成夹具覆盖非默认端口上的节点、流量、测速，控制端口变更时迟到的旧响应，以及旧 helper 兼容。

在 Windows 11 25H2 x64（26200.9711）上修复宿主的 MSVC 编译错误和 live 清单链接冲突。preview 和 live 均完成 Release 构建，隐藏探针通过，完整合成预览显示窗口后正常退出。已从 EXE 提取清单核对 preview 的 `asInvoker` 和 live 的 `requireAdministrator`，并检查 live 程序和 helper 的 AMD64 架构、helper 版本资源与 GeoSite 文件散列。检查使用按上游 SHA256 核对的本地 SQLite 缓存。实际 UAC 交互、安装升级、热点及真实网络恢复仍待专用测试环境验收。

## 2026-11-21 统一候选打包与隔离验收

Android arm64 离线运行 53 项服务状态机测试，通过 VPN 撤权时终止活动服务、Flutter 仍附着时撤权及未运行时忽略撤权的用例。Mac 已用用户域的临时 launchd 服务验证 XPC 双方身份、服务重启与客户端身份轮换。对现有签名统一候选验证了已签服务载荷、散列或签名异常的拒绝路径和普通用户的安装权限边界。真机 Android 网络切换和 macOS 特权安装、钥匙串交互及真实路由恢复仍待验收。

Windows 统一候选使用 `scripts/windows/build-flutter.ps1 -Unified` 复用已通过 Windows x64 验证的 live 构建。可生成安装包、便携包、对应源码和散列。对应源码包含 FlClash 应用、Windows 适配补丁、翻译输入、宿主、helper 和打包脚本。归档绑定构建前的清单，生成 ZIP 时复核每个文件的 SHA256。

本轮在 Mac 使用 PowerShell、NSIS 3.13 和合成载荷执行打包入口，核对便携包内容、安装器编译结果、源码清单及全部产物的 SHA256，并验证构建失败时保留上一套产物。源码 ZIP 在无 Git 元数据的目录里重新组装后，锁定依赖、本地化生成、Flutter 分析和 22 项离线业务回归通过。Windows 旧偏好导出的 3 项测试及客户端模型与基础组件的 25 项测试通过。真实 live 候选须在 Windows 生成并验证 UAC、安装升级、回退和联网恢复。

## 2026-11-21 Windows x64 统一候选打包验证

Windows 11 25H2 x64（26200.9711）从 `279eb30` 执行 `scripts/windows/build-flutter.ps1 -Unified`，使用 Flutter 3.47.6、Go 1.27.3 和 NSIS 3.13。Windows 模型与组件 31 项、统一界面 22 项测试以及两套 Flutter 分析通过。helper 和相关 Go 包的 test、vet 通过，另外运行的 3 项打包回归及 3 项旧偏好导出测试均通过。隐藏宿主探针通过，单独启动的离线预览显示窗口后以退出码 0 关闭。

安装包、便携 ZIP 和对应源码 ZIP 均通过 SHA256 校验。分别解开 NSIS 和便携 ZIP，逐文件核对其中 94 个应用文件与候选目录一致。客户端和 helper 均为 AMD64，安装器与客户端的嵌入清单为 `requireAdministrator`，helper 为 `asInvoker`。源码 ZIP 中 3,246 个源码文件的散列与构建前清单及工作树一致。

将交付的源码 ZIP 解压到没有自身 Git 元数据的目录，复用依赖缓存与 GeoSite，再次执行完整打包命令。helper 版本资源从源码生成，两次构建的源码 ZIP 具有相同的 SHA256（`1f6a4e9ecc406a8541a13ff7b17751f221e3e44eab14f9796cc1bd36fcc57c74`）。重建的便携包与安装器各自通过散列校验，其二进制散列与首次构建不同。

本机 Go 编译线程曾在同步盘组件中等待，构建进程使用 `GODEBUG=asyncpreemptoff=1` 后完成。实际 UAC 确认与取消、旧版覆盖安装、偏好迁移、回退及真实联网恢复仍待隔离设备验收。

## 2026-11-21 Windows 本机旧版升级验收

Windows 11 x64 开发机原先没有 Flux6 安装登记。从普通权限会话将正式版 Tauri 0.1.2 静默安装到含中文和空格的专用目录，退出码为 0。旧包的 SHA256 为 `cd503e98d844f51889f43ecbe2150084c7a0894d9dfa0352b1405a8a378d70da`，与发行清单一致。统一候选的 SHA256 为 `bbb884537be0fa8acb7e1b4d895cf836c50cf714a67859241cd82d397aa649f8`。

**旧安装目录自动识别未通过。** 安装后从 HKCU 的 32 位和 64 位视图均能读到 `Software\Microsoft\Windows\CurrentVersion\Uninstall\Flux6` 下的版本 0.1.2 和带引号的实际安装路径，两种视图均没有 `FreeV6` 项。候选安装器的 `.onInit` 只查询 `FreeV6`，会漏掉上述自定义路径。统一客户端在安装目录下读取配置，升级时需要沿用旧目录。复验应检查安装路径、卸载项唯一性以及客户端读回的配置值。[候选安装器](../../apps/windows/installer/flutter.nsi)

**离线偏好读回通过。** 用合成 Web Storage 调用正式版源码的导出函数，将深色主题、纯黑模式、公告已读和包含月度计数的流量历史导出为 v1 JSON。用候选源码的解码器和文件存储写盘，再用独立 Dart 进程读取，四项值均与导出内容一致。Flutter 的重复导入与无效字段回归也通过。此项覆盖导出格式和持久化；已安装 WebView 的原始偏好与回退后的界面读回仍需实测。

**UAC 同意启动已验证。** 从中等完整性会话启动候选安装器后，同一登录会话出现 Windows 的 `consent.exe`，系统启用了安全桌面。用户操作后，Windows 向调用方返回候选安装器的进程 ID。安装器退出后，旧版仍登记在测试目录，候选的默认安装目录尚未创建。此次启动没有收到取消返回码 1223。

**手动指定旧目录覆盖安装通过，卸载项唯一性未通过。** 在普通权限会话中对候选使用 `/S /D=<旧目录>`，同意 UAC 后安装器退出码为 0。安装后的 94 个程序文件逐一匹配候选便携包。旧目录中的合成 `config/settings.json`、`state/qa-state.txt`、`runtime/qa-runtime.txt` 均与覆盖前的 SHA256 一致。此时 HKCU 同时有 `Flux6` 和 `FreeV6` 两个产品项，均指向同一个卸载器。

**无自启动值时，默认保留数据卸载失败。** 在上述测试目录写入并读回四项合成 Flutter 偏好后，对候选卸载器执行 `/S _?=<旧目录>`，返回 20。复查时 94 个候选文件及三份样本仍与原散列一致。本机没有 `FreeV6 Autostart` 任务，也没有 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 下的 `FreeV6` 值。用安装器调用的 32 位 Windows PowerShell 复验，在已有 Run 键中查询这个缺失的值时，`Get-ItemPropertyValue` 抛出 `PSArgumentException`，卸载脚本随即返回 20。[自启动清理脚本](../../apps/windows/installer/remove-autostart.ps1)

**UAC 取消卸载已验证。** 为区分自启动值缺失和其余卸载步骤，复测时临时加入空字符串。Windows 在启动卸载器时返回“操作已被用户取消”，调用方随后清除了临时值。取消后再次核对 94 个候选文件、三份样本和四项已写盘的偏好，均保持一致。

**有自启动空值时，同目录回退通过。** 重新加入测试空值并同意 UAC 后，同一卸载器使用默认保留数据选项退出，退出码为 0。候选主程序、helper 和 Flutter DLL 已移除，三份数据样本及四项合成偏好均保留。临时自启动值已清除。随后将同一官方 Tauri 0.1.2 安装包重装到原目录，退出码为 0。恢复后的主程序 SHA256 与首次安装完全一致；三份数据样本仍与覆盖前一致，独立 Dart 进程也从原目录的 `state/flutter-ui.json` 读回了四项偏好。测试保留了已回退的旧版。旧 WebView 界面中的偏好展示和真实联网未实测。

**UAC 取消安装已验证。** 回退后从普通权限会话再次启动统一候选，选择“否”，调用方收到 Win32 错误 1223。复查时旧版主程序、三份数据样本、四项偏好均保持一致，候选的 `FreeV6` 卸载项未创建。

## Windows 旧版升级与卸载修复

统一安装器沿用 Tauri 的 `Flux6` 卸载项。升级时检查两个产品名的安装目录和版本，在新卸载器及其登记写入成功后清理同目录的 `FreeV6` 项。卸载时，缺少可选的自启动值会跳过 Run 项清理。旧版盘点脚本也可以列出正式版登记。

在 Windows 11 x64 使用 NSIS 3.13 和上轮统一候选的同一套程序文件重新编译安装器。Windows 打包测试 3 项通过；在 Run 键存在、`FreeV6` 值缺失的原始条件下，32 位和 64 位 Windows PowerShell 的清理脚本均返回 0。

### 2026-11-21 本机安装与回退复验

修复提交为 `356d784`，实测安装器的 SHA256 为 `7c3a9d8a18b56645a69ba3c5985ba5f1d0492f67448c2b6deff00c63ba54dcd1`。在本机 Windows 11 x64 同意验收脚本的 UAC 提示后，以官方 Tauri 0.1.2 的中文带空格安装目录为起点执行以下检查。

| 场景 | 实测结果 |
| --- | --- |
| 自动覆盖旧版 | 仅传 `/S`，安装器退出码为 0。原目录的主程序已升级，只有 `Flux6` 卸载项。 |
| 卸载项冲突与合并 | 额外的 `FreeV6` 项指向另一目录、或在原目录登记了更高版本时，安装器分别返回 2，均保留原登记。同目录同版本时返回 0，升级后仅保留 `Flux6`。 |
| 默认卸载 | 在原先触发错误 20 的条件下运行卸载器，Run 键中没有 `FreeV6` 值。卸载返回 0，主程序和卸载项已移除，三份合成数据样本及偏好文件的散列保持一致。 |
| 原目录回退 | 官方旧版重装返回 0。主程序 SHA256 与首次安装一致，`config`、`state`、`runtime` 中的样本均与覆盖前一致。32/64 位注册表视图均仅有指向原目录的 `Flux6` 0.1.2 登记。 |

测试目录保留了回退后的旧版。用独立 Dart 进程从原目录的 `state/flutter-ui.json` 读回深色主题、纯黑模式、公告已读和流量历史，四项均与导出样本一致。旧版 WebView 界面展示和真实联网未在本轮复验。

## 2026-11-22 三端升级与恢复验收进展

- Windows 11 x64 的五个提交已同步至 `6d6ea22`。全量构建及对应源码重建基于 `279eb30`。安装器修复 `356d784` 复用同一套程序文件重新编译，原机已通过覆盖安装、默认保留数据卸载及同目录回退。三个数据目录的样本及四项合成偏好都保留。详见[原机复验记录](#2026-11-21-本机安装与回退复验)。
- macOS arm64 使用候选包的 worker、用户域 launchd/XPC、回环会话和独立 DNS 存储完成 26 个隔离场景。签名 Sparkle 测试更新在核心退出且 DNS 恢复后安装并重启至 v2。注入恢复故障时保留 v1，解除故障后能重试。崩溃、租约过期和服务重启均覆盖。系统特权服务及实际网络路由仍待设备验收。
- Android API 35 离线模拟器从正式 arm64 APK 覆盖升级后，在应用界面读回旧版期间写入的中文偏好；回退后在旧版界面读回候选期间写入的日文偏好。测试向模拟器沙箱的真实偏好字段写入样本，以应用显示的声明标题和操作按钮核对结果。

阶段六使用 `6d6ea22` 的客户端源码重新打包。Android arm64 APK 与正式 0.1.2 的签名证书 SHA256 相同，新 APK 在独立模拟器上再次通过上述升级、语言读回和回退检查。Mac arm64 的 DMG 挂载、包内应用签名和更新 ZIP 解包检查通过。APK、DMG、更新 ZIP 及两个源码包的 SHA256 清单全部通过。将两个源码包分别解到 Git 工作区外，逐个比对 Android 的 3,025 个文件和 Mac 的 3,278 个文件，并从每份源码组装出相同的 Flutter 主入口、原 Android 应用 ID 和 Mac 原生宿主。本轮产物仅供本地验收，沿用旧构建号；正式切换仍需实机验收、确定新构建号，并从含 Windows 修复的同一提交生成整套发行产物。

## 2026-11-22 Android 与 macOS 实机验收

验收使用 `6d6ea22` 的 arm64 候选。两端沿用原版本号，使用安装后的 APK SHA256 或 App CDHash 核对候选身份。

- Android 17（API 37）：手机原 APK 与正式 0.1.2 相同。覆盖安装后 APK 与候选相同，既有 VPN 授权保留。测试 Wi-Fi 有 IPv6 地址和默认路由。连接后锁屏再解锁，VPN 服务在休眠及唤醒采样时都存在，操作者确认网页在锁屏前后均能访问。
- macOS 27.2.1（Apple Silicon）：升级前系统服务与已装 0.1.2 所带服务一致，旧 App 回退副本通过签名校验。覆盖安装并从「应用程序」启动后，特权服务更新为候选包内二进制，launchd 显示运行中，系统登记与当前用户的新客户端和服务 CDHash 相符。候选能直接读取已有 WARP 凭据，本机未触发钥匙串弹窗。
- Android 关闭 Wi-Fi 后 VPN 服务自动停止；Wi-Fi 恢复后，手动连接可再次启动服务并访问网页。按用户选择跳过系统撤权及重新授权。
- Mac 开启现有代理时，首页提示「不支持网段」。本轮保留代理，真实连接、断开和系统路由及 DNS 恢复留待合适网络环境。

## 2026-11-22 准备 Flux6 0.1.3

统一客户端候选基于 `1113aa7`，包含 Windows 安装器修复和三端既有验收记录。macOS 的构建号从 13 升至 14，Android 从 2026111501 升至 2026112201，Windows 使用 0.1.3。正式更新通道当前指向 0.1.2。[发行说明草稿](../releases/v0.1.3.md)。

三端从同一发布提交使用[统一客户端打包入口](../../apps/flux6/README.md)。Android APK 需沿用正式签名，macOS 的 DMG、更新 ZIP 和签名清单需在 Apple Silicon 签名机生成。Windows 使用统一客户端安装包计算 `version.json` 中的 SHA256。前述实机记录对应旧构建号的候选，覆盖范围见[统一客户端验收记录](unified-client.md#各平台的验证范围)。

## 2026-11-24 macOS 本地代理端口

macOS 网络服务的 mixed 入站改为 `127.0.0.1:17890`，配置策略升至 3。配置组装测试覆盖新端口，客户端测试覆盖旧策略回复的拒绝路径。

在 Apple Silicon Mac 上基于 v0.1.3 构建并签名，以本地修复版覆盖安装原 0.1.2（build 13）验收包。修复版沿用 0.1.3（build 14）。已验证回退副本签名、安装后的 App 身份、系统服务与包内服务的一致性、客户端和服务登记以及 launchd 运行状态。209 项 Swift 测试通过，含单独补跑的临时钥匙串测试。本次未主动建立真实代理连接。

### 本机历史构建清理

2026-11-24 在安装端口修复版后清理了历史编译输出、5 个临时模拟器磁盘、17 个测试 App 副本、测试偏好与更新缓存，以及下载目录中的两个 0.1.0 安装包。按清理清单统计共 41.68 GiB。主工作区的 `build/` 从 72.93 GiB 降至 32.13 GiB。保留 SDK、已有工作区、当前构建引用、发行包和升级前的回退副本。3 个 QA 容器因 macOS 拒绝访问而保留。

清理后通过仓库检查及 9 项维护测试。已安装 0.1.3（build 14）与回退 0.1.2（build 13）的应用签名校验通过，系统服务与包内服务一致，launchd 显示服务运行中。未测试真实代理流量。

### 0.1.3 本地候选检查

三端打包使用源码提交 `c4df703`。仓库、图标、发布来源与 Web 模块检查通过。9 项维护测试在 Ubuntu 22.04 WSL 通过，其中 3 项依赖原生 Windows Python 缺少的 POSIX 接口或当前账户没有的符号链接权限。

- Windows x64 从该提交生成统一客户端的安装包、便携包和对应源码。两套 Flutter 分析和 31 + 22 项测试、helper 与共享 Go 包的 test/vet、3 项打包回归、3 项旧版偏好导出测试及隔离宿主探针通过。本机构建使用 Windows SDK 10.0.26100.0 的头文件和 UCRT 库。
- 解开安装器后，94 个载荷文件与便携包逐字节一致，3,246 个源码文件的散列与程序内清单一致。客户端和 helper 均为 AMD64，文件版本分别为 `0.1.3+0` 和 `0.1.3.0`。本地候选 `version.json` 绑定安装包 `Flux6-0.1.3-windows-x64-setup.exe`，SHA256 为 `b1004ba4ce011f3f0cb9eed3210ef24766542f96de062ae479ca2ca815c7a0b2`。这次只做解包校验，0.1.3 安装升级及真实网络验收待完成。
- Android 统一源码包内 3,025 个文件的内容和执行权限已与候选源码核对，正式包名为 `dev.freev6.mobile`。此工作站缺少已发布 APK 的签名身份，也没有 macOS 原生签名构建环境。Android 签名 APK、macOS 安装与更新文件及对应源码待从上述提交生成并验收。

## 2026-11-24 Windows 0.1.3 发布准备

GitHub 的 `v0.1.3` 草稿指向打包提交 `c4df703`。Windows x64 安装包、对应源码 ZIP 和 `version.json` 已上传，GitHub 返回的三个文件摘要均与本地文件一致。

在全新的 Windows Server 2022 runner 上，从 GitHub 下载正式版 0.1.2 安装器和草稿中的 0.1.3 安装器。核对更新清单的版本、目标 URL 和安装包摘要后，将旧版装入含中文及空格的目录，再执行静默覆盖升级。安装后的卸载登记指向原目录，主程序版本为 `0.1.3+0`，helper 为 `0.1.3.0`。默认卸载清除了主程序和卸载登记，重装 0.1.2 后主程序散列与升级前一致。升级、卸载和回退后，`config`、`state`、`runtime` 三个目录中的合成样本均保持一致。[GitHub Actions 安装验收](https://github.com/study-233/flux6/actions/runs/45339458509)

这次验收覆盖安装与数据保留。Windows 真实联网、热点和系统网络恢复仍待设备验证。按三端同步发布安排，GitHub Latest 继续指向 0.1.2，待 Android 和 macOS 正式签名产物齐备后再公开 0.1.3。

## 2026-11-24 macOS 与 Android 0.1.3 发布准备

两个 arm64 安装包均从草稿指定的提交 `c4df703` 构建。升级对照使用正式 0.1.2 APK 和 macOS 更新 ZIP，两份旧包的 SHA256 均与 GitHub 发行附件一致。

- Android 0.1.3 的应用 ID 为 `dev.freev6.mobile`，构建号为 `2026112201`。APK 验签通过，签名证书与正式 0.1.2 一致。API 35 离线模拟器从 0.1.2 覆盖升级后启动了新版，界面读回旧版保存的中文偏好。草稿已有 Android 源码包的 3,025 个源文件及索引与本地对应源码包逐项比对，内容和可执行权限一致。
- macOS 0.1.3 使用 build 14，代码签名证书与正式 0.1.2 一致。更新 ZIP 及 arm64 appcast 均通过 Sparkle 验签。清单沿用此前的最低来源 build 10，最高来源更新到 13。DMG 由本次更新 ZIP 解出的 App 制作，只读挂载后拖放副本通过签名、架构和服务摘要检查。源码 ZIP 的 3,278 个文件与签名 App 内清单及源码工作树逐项相符。
- 本轮覆盖签名、打包和 Android 离线升级。Android 实机和 macOS 系统特权服务的既有验收使用旧构建号的候选，详见[实机记录](#2026-11-22-android-与-macos-实机验收)。本轮未重跑真机联网、macOS 实际更新安装和系统路由、DNS 恢复，macOS 沿用本机签名，未做 Apple 公证。

已将 Android APK、macOS DMG、更新 ZIP 和对应 macOS 源码补入现有 `v0.1.3` 草稿。GitHub 返回的八个附件摘要均与本地产物或既有草稿记录相符，草稿目标仍为 `c4df703`。签名 appcast 已在本地备好，待公开后核对更新 ZIP 的匿名下载再部署。此时 Latest 为 `v0.1.2`。

## 2026-11-24 三端发布 0.1.3

新加坡时间 14:54，三端共用的 [Flux6 0.1.3](https://github.com/study-233/flux6/releases/tag/v0.1.3) 公开并设为 Latest。`v0.1.3` 指向打包提交 `c4df703`。九份附件的 SHA256 与已核验文件一致。Android arm64 APK 通过 v2 签名验证，证书与历史正式版一致，包名为 `dev.freev6.mobile`，build 为 `2026112201`。Windows 更新清单绑定上节已完成升级与回退验收的安装包。

使用 0.1.2 客户端的公钥验证了 macOS 清单和更新 ZIP 的 Ed25519 签名。清单指向 0.1.3 build 14，兼容来源 build 10 至 13，兼容信息与包内记录一致。确认公开 ZIP 可下载并复核其 SHA256 后，已部署[签名清单](https://github.com/study-233/flux6/commit/3ebd73ef95f5d2c27347b92f0a2a5ce90c7c722e)。公开更新地址返回的清单与发行附件逐字节一致。本次上线核验覆盖签名、附件和公网更新入口，安装与联网的实机覆盖范围见前述各平台验收记录。

## 2026-11-27 Windows FlClash 功能恢复

从正式 0.1.3 的发布分支（`971a0fe`，产品打包提交 `c4df703`）建立独立 `fix/windows-flclash-experience` 工作树。恢复连接详情、最近请求、DNS 主动诊断、核心日志及内存组件；接通 helper 的自动/固定选点、并发接入点、下载测速取消与历史。延迟测试按三次中位数记录，累计流量改读核心总计数。布局及节点显示偏好保存在原 `state/flutter-ui.json` 中，退出和导出等待写入。DNS/TUN/日志级别通过 Windows helper 的允许字段覆盖保存，重连应用。Android/macOS 的业务和 UI 源码无差异。

Windows 版本源改为 `apps/windows/release.json`（候选 0.1.4 build 1），默认打包及 Windows 工作流改为统一 Flutter。旧 Tauri 源码保留。测试范围按用户要求收敛为 0.1.3 升级和实际改动，不重复 0.1.2 迁移、全新安装、卸载、回退矩阵。

已通过两套 Flutter 分析、21 项后端/升级回归、23 项统一界面回归、3 项 helper 定向测试及 vet、2 项版本来源测试、3 项源码打包回归。使用临时视觉探针检查合成连接的仪表盘、节点、请求、DNS、设置，以及 1280×800 和 720×480 的测速面板；探针留在 build 中，不加入产品测试集。live x64 原生构建已通过。

本机测试使用专用 TEMP 和 localhost 代理绕过；Flutter 测试运行器需要沙箱外的本机通信。原生编译使用 Windows SDK 10.0.26100.0 的 UCRT，首次失败缓存中的安装前缀改为本次构建目录后成功。源码固定散列检查遇到 Windows 检出换行差异，只在 LF 内容与既定散列完全一致时恢复本地换行，未改变上游内容。

验证界限：DNS 页面仅记录主动查询，最近请求来自活动连接采样；不是全量 DNS/请求审计。0.1.3 文件兼容回归不等于实际覆盖安装。本轮尚未在真实校园网络验证 DNS/TUN、吞吐、热点及停止后的系统恢复，也没有覆盖用户安装或发布候选。当前精简验收范围见[Windows 验收](windows-flutter-acceptance.md)。

用户界面检查后，继续补回三项遗漏：设置中的端口表单（Mixed/HTTP/SOCKS/DNS）、状态卡原有出口 IP 与质量详情/刷新、服务状态卡及完整检测列表。端口以持久化配置驱动生成和占用检查；Windows 回环与通配监听均检查。诊断使用当前运行配置的 Mixed 端口，停止时取消，路由变化丢弃旧结果；服务判定沿用固定 Android 来源，来源哈希和适配记录保存在 `cmd/freev6-helper/PROBE_SOURCES.md`。未修改 Android/macOS 源文件。

本次补修通过 24 项统一界面回归（只新增一项覆盖上述点击与保存路径）、Windows helper 全套现有单元测试及 vet。离线视觉检查覆盖出口详情、服务列表、端口表单的宽窗口和深色 720×480 窗口；未连接时不再持续显示出口加载动画。原生预览继续使用独立身份和合成 IP/服务结果，候选包重建日志为 `build/windows-restored-build.log`，包体与源码校验记录为 `build/candidate-verification.json`。这些本机输出不进入源码。外部服务的实时可用性、真实联网与安装升级仍未验收。共享基础代码尚不代表三端功能完全对齐，其余适配范围见 `apps/flux6/windows_client/README.md`。

## 2026-11-28 Windows 手动切换节点修复

0.1.4 离线包实测反馈无法手动选择节点。通过真实 `IoTransport` 和仅监听回环地址的 HTTP 夹具复现：固定节点请求携带中文和图标分组名，`HttpClientRequest.write` 默认采用 Latin-1，在请求发出前抛出字符编码异常。Windows HTTP 传输统一写入 UTF-8 字节，helper、选点策略和 Android/macOS 源码不变。

只新增一项真实 HTTP 回归，覆盖接入点和链式代理的固定选择、中文/图标节点名称、控制器请求路径及各自鉴权。原实现复现失败，修复后后端/升级套件 22 项全部通过，锁定依赖及 Flutter 分析通过，仓库检查通过。此前模拟 Transport 绕过了 HTTP 编码，不能替代此次检查。

原生重编译在本机 C++ 编译器探测时因 `ucrtd.lib` 链接失败而未完成，记录在 `build/windows-node-fix-build.log`。用户随后要求不生成离线包，本轮仅保留源码与回归，版本/构建号不变，未生成新包。未连接真实校园网或改动系统网络，实机选点及网络效果尚未验收。

### 自动优选交互与启动页

去掉节点页外加的操作文字栏，自动优选改为原生卡片网格内的一个选择；测速入口并入现有工具栏，面板按优选策略、下载测速和历史记录分栏。手动固定时隐藏仅对自动策略有效的并发接入点设置。选点等待 helper 确认后更新，禁止重复提交并丢弃旧轮询，失败保留原选择。自动卡片仅用于界面，不传给核心测速接口。Windows 独立补丁及本地化词条承载这些调整，Android/macOS 源码未改动。

用户报告的白底红字「连接后台服务」来自真实入口缺少 Prism Surface，正式构建也会继承未设置文字样式的回退外观。启动页补齐正常主题、加载状态及失败后的重试入口，不改变宿主/helper 的生命周期所有权。

锁定依赖准备和本地化生成完成；受影响 Dart 分析、仓库检查和补丁组装核对通过。23 项后端/升级回归、26 项统一界面回归通过（重用无关套件结果，修复后复跑受影响用例）。新增回归只覆盖选点并发/旧响应、自动与手动交互、启动失败重试。临时合成视觉探针检查 1280×800 浅色节点/优选/测速面板，以及 720×480 深色节点/手动策略、浅深色启动页。未执行原生重编译、安装或真实网络验收；遵照用户要求未生成离线包。

## 2026-11-28 Windows 0.1.4 发布

用户授权发布小版本，并确认仅发布 Windows、不设为 Latest。新加坡时间 10:40，[Flux6 0.1.4](https://github.com/study-233/flux6/releases/tag/v0.1.4) 公开，标签指向源码提交 `09feb58ca98199e28faf3e0d80e999312c2dac74`。仅上传正式安装器、对应源码和 `version.json`；不生成便携/离线包，不上传校验文件。Latest 继续为 0.1.3，既有附件的 ID 和摘要保持一致，Android/macOS 更新入口未变。

提交前检查了 Windows UI 适配、状态轮询、helper 诊断与配置边界，未发现需要阻断发布的结构问题；启停所有权保留在现有宿主/helper。复用上节有效的 Dart 回归与视觉结果，版本来源及 3 项源码打包保护测试通过；[发布提交 CI](https://github.com/study-233/flux6/actions/runs/46098466458) 的仓库检查、共享 Go 测试及 vet 全部通过。

本机 preview/live x64 原生构建、独立预览宿主探针和 NSIS 打包通过。初次编译因本机 UCRT 注册路径指向不存在的目录失败，在当前构建进程显式设置正确的 SDK 根后完成；未改动系统 SDK 或注册表。安装器解包后的 94 个文件与构建目录逐字节一致，对应源码的 3,270 个文件与程序内清单一致。客户端为 `0.1.4+1`，helper 为 `0.1.4.1`，均为 AMD64。草稿中三个附件的 GitHub 摘要与本地验证值一致，随后公开发布。公开下载的 `version.json` 与本地逐字节一致，清单中的安装器下载地址返回 HTTP 200。

本轮没有覆盖用户安装，也未进行真实校园网验证；0.1.3 原目录覆盖升级、实网选点及网络恢复仍以设备验收为准。本机记录在 `build/release014-build.log` 和 `build/release014-verification.json`，不进入发行源码。

## 2026-11-28 合并主线与本机清理

[PR #32](https://github.com/study-233/flux6/pull/32) 以合并提交 `d1bda63` 将统一客户端、0.1.3 发布历史和 Windows 0.1.4 修复合入 `main`，保留原提交关系。Windows 预览 CI 首次因 Python 默认 CP1252 无法读取中文夹具失败；仅在该任务设置 `PYTHONUTF8=1` 后，[Windows 原生预览检查](https://github.com/study-233/flux6/actions/runs/46101057791) 通过，[合并后的主线 CI](https://github.com/study-233/flux6/actions/runs/46102103204) 通过。该修复不改变客户端行为。

核对提交归属后，删除本地及远端的 `feat/unified-windows-client`、`refactor/unified-client-baseline`、`release/0.1.3` 和 `fix/windows-flclash-experience`。用户确认不再需要的 `chore/verify-0.1.3-windows` 临时验收分支也已删除，未另建归档标签；其验收结论保留在上文。远端开发主线仅保留 `main`，部署数据分支 `macos-updates`、上游来源和发布标签不变。

在原生 PowerShell 中逐项核验清理路径、活动进程、运行数据及符号链接，移除四个旧工作树和过期构建、原型、重复候选缓存，共 48 个目标、约 21.10 GiB 文件。`build/uw` 改为 detached HEAD，保留已登记安装的 0.1.2 验收应用及其原目录；36 个验收与安装文件的 SHA256 清理前后一致。正在运行的独立预览、工具链、上游参考及签名和运行配置保留，未停止用户进程或卸载应用。

已有 0.1.3 和 0.1.4 正式安装包及对应源码移至 `dist/release/v0.1.3/` 和 `dist/release/v0.1.4/`，七个保留文件逐一通过 SHA256 校验。0.1.4 发布与视觉证据保留在 `build/retained-evidence/0.1.4/`。本轮未生成新安装包、便携包或离线包，未修改 GitHub Release、Latest 或更新清单。维护记录为纯文档变更，跳过结构审查，使用仓库与链接检查；既有原生检查结果继续有效，不扩大安装或真实网络验收范围。

## 2026-11-28 Mac 工作站本地清理

本机 `main` 已快进至 `6840ab2`。删除已合并的 `feat/unified-windows-client`、`refactor/unified-client-baseline` 本地分支，以及已有归档标签的 `feat/desktop-update-channels`；后者的完整历史仍可从 `archive/windows-flclash-prototype-20261115`（`9290f22`）恢复。刷新 `origin` 时清除了四个已失效的本地远端跟踪引用，未删除远端分支。

`build/fix-macos-proxy-port` 有四个未提交文件，`build/release-src-0.1.3` 有一份未提交维护记录，两处 worktree 及其分支均保留。本次记录位于短期分支 `chore/local-cleanup-20261128`。

核对 Git 跟踪状态、生成入口、符号链接、签名材料及本机文件占用后，清理 25 个生成的统一客户端或源码验收临时工程，以及安装探针、Go/Swift/Flutter/Gradle/Python 缓存和四个失效的候选路径文件，共 44 项、约 8.47 GiB。14 份日志、探针结果及路径记录先复制并验证 SHA256，保存在 `build/retained-evidence/local-cleanup-20261128/`，同目录记录逐项清单和删除结果。临时工程及缓存可从受版本控制的源码和保留的工具链重新生成。

保留工具链、模拟器、所有 `dist/` 发行文件及对应源码、签名目录、既有验收资料和含运行配置或凭据夹具的探针。清理前后共 841 项文件或工作区状态摘要一致，覆盖发行目录、仓库内历史签名目录和两处未提交改动。未停止用户进程、替换已安装应用或启动真实联网。仓库与文档链接检查、9 项维护保护测试及差异格式检查通过；本轮仅修改维护记录，未执行应用构建、签名或实网验收。

## 2026-11-28 · 0.2.0 三端统一

0.2.0 使用 FlClash v0.9.5 的固定源码和内置 MASQUE 核心。Android 使用 ServiceState，两端桌面使用 FlClash 自带服务。首次启动先清理旧版应用数据，在用户同意后准备 WARP 配置。仪表盘展示本次、本月和累计用量。旧服务的系统网络恢复数据仍由原服务管理。

本机已完成根 Go 和嵌套 Go 的测试及 vet、Flutter 分析与全套回归、Android 宿主与服务的 Gradle 单元测试、Windows Rust 服务交叉类型检查。macOS 用合成凭据经本地 IPC 校验 28 个 MASQUE 接入点、初始用量和核心正常退出。真实账户注册、校园或蜂窝链路、系统 VPN 授权与真实套餐计费未测试。Windows 原生构建和安装器验证使用 Windows 工作流的运行结果。

## 2026-11-28 · Windows 发布构建缓存

`release/0.2.0` 的 Windows 发布任务缓存 Flutter 3.50.1 SDK。Pub 按锁文件获取依赖，本次直接获取用时 21 秒，单独恢复 Pub 缓存用时 38 秒。上传安装器和 ZIP 时关闭外层压缩，上传从 6 秒降到 3 秒。

| 配置 | Flutter 准备 | 触发到完成 |
| --- | ---: | ---: |
| 改动前三次中位数（[第一次](https://github.com/study-233/flux6/actions/runs/46130127573)、[第二次](https://github.com/study-233/flux6/actions/runs/46132294253)、[第三次](https://github.com/study-233/flux6/actions/runs/46136484275)） | 1 分 31 秒 | 12 分 49 秒 |
| [首次写入 SDK 和 Pub 缓存](https://github.com/study-233/flux6/actions/runs/46138478106) | 1 分 14 秒 | 10 分 39 秒 |
| [SDK 和 Pub 均命中](https://github.com/study-233/flux6/actions/runs/46139440856) | 1 分 40 秒 | 12 分 34 秒 |
| [最终配置，仅恢复 SDK](https://github.com/study-233/flux6/actions/runs/46140639689) | 1 分 07 秒 | 12 分 42 秒 |

总耗时包含排队和作业收尾。三轮实验的测试、编译与打包步骤用时 7 分 03 秒至 9 分 37 秒，最终配置的单次结果比基线中位数快 7 秒。三个任务均通过静态分析、Flutter 测试、桌面原生冒烟测试、安装和卸载验证，并上传 Actions 附件。验证范围限于 GitHub 托管的 Windows x64 runner。

## 2026-11-28 · Flux6 0.2.0 正式发布

GitHub Latest 已指向 [v0.2.0](https://github.com/study-233/flux6/releases/tag/v0.2.0)，标签对应提交 `5a83930`。七个附件的 SHA-256 已与本地产物核对。Mac 与 Android 构建号为 2026112803，Windows 为 3。Flutter 回归通过 5359 项，跳过 2 项。Mac 签名核心通过离线 IPC 测试，Windows 安装和卸载由[原生构建](https://github.com/study-233/flux6/actions/runs/46136484275)验证。macOS 从旧版通过 DMG 手动覆盖安装，本次未进行 Apple 公证。


## Windows 0.1.3 更新至 0.2.0

0.2.0 的 Windows 更新清单补齐了旧版要求的完整安装包下载地址。Windows 打包工作流现在用旧版解析器读取实际生成的清单，核对安装包的 SHA-256 后才上传构建产物。

在 Mac 上用 0.1.3 的解析代码复现了旧清单报错，并验证修正版和公开下载的安装包。其余六个发行附件的 GitHub ID 和摘要已复核。此次验证覆盖更新检查与下载文件校验，未在 Windows 桌面上操作安装向导。

## 2026-11-28 · 退役 Windows 迁移期工作流

0.2.0 正式客户端从 `apps/android` 构建。旧节点分组原型的 Windows 预览工作流已移除，需要复查原型时可按[本地预览说明](../../apps/flux6/README.md)运行。0.1.3 暂存安装包的一次性校验已完成，临时分支已删除，GitHub 上的工作流也已停用。历史日志见[原型预览](https://github.com/study-233/flux6/actions/runs/46101057791)和[安装包校验](https://github.com/study-233/flux6/actions/runs/45339458509)。

现行入口为 [CI](../../.github/workflows/ci.yml)、[官网部署](../../.github/workflows/pages.yml)和 [Windows 发布构建](../../.github/workflows/windows-release.yml)。主分支的必需检查为 `checks`，正式 Windows 任务负责构建并验证安装器。

## 2026-11-28 · 精简项目首页

[首页](../../README.md)删去了与[发行说明](../releases/v0.2.0.md)重复的操作细节，简化了下载表和许可证索引。四个下载文件名已与 GitHub 0.2.0 正式版附件核对。本次仅调整文档，验证范围为仓库结构、文档链接和截图路径。

## 0.2.0 主线与本机旧候选清理

核对了三端正式构建脚本与官网资源清单。旧候选的组装、安装与回退步骤现在指向对应版本，活动开发指南使用 0.2.0 的 runner、版本源与打包入口。旧宿主、对应源码打包输入和上游许可继续保留。

`docs/compose/audits/` 下 6 组早期 macOS 验收材料及旧首页图片 `docs/images/android-home.jpg` 共 147 个文件，移出工作树前逐一核对了 `v0.1.4` 的 Git 对象和文件内容。可在该标签原路径读取全部文件。[验收索引](../releases/macos-validation.md) · [旧 Android 首页原图](https://github.com/study-233/flux6/blob/v0.1.4/docs/images/android-home.jpg)

旧 macOS 视觉和性能探针分别输出到忽略目录 `build/p5-visual/visual/`、`build/flutter-perf/results/`。使用归档中的 36 份性能样本重算，两个 CSV 的全部记录均与原报告一致。官网静态构建使用的两张 0.2.0 截图也与源图逐字节一致。

Mac 工作站将 6 套旧候选产物、86 份日志和 5 份辅助文件原样移至主检出目录的 `build/retained-evidence/candidates-0.1.x/`。同目录 `inventory.json` 记录原路径和摘要，97 项在移动后均已复核。清理的 3 个文件共 171,745,478 字节，包括可从干净提交 `7eb2e9b` 重建的 Windows 核心、保留了 Swift 源码的窗口探针，以及与本地解包目录 761 个条目逐项核对的 PowerShell 下载包。另清理 11 个空目录或空目录树。候选归档与删除前均检查了文件占用。

仓库与文档检查、6 个仓库技能校验、9 项维护测试、图标、发布来源、Web 模块、官网构建与差异格式检查通过。本轮仅整理资料、本机产物和探针输出路径，验证范围未涉及应用构建、安装、原生窗口采样或真实网络。

## 2026-11-28 · Windows 0.2.x 直播自动选点

Windows 0.2.0 默认 WARP 配置使用 50 毫秒的自动选点容差。在固定版本的 Clash.Meta 核心中复现了首个节点仍然健康、候选只快 10 毫秒时发生的切换。本地补丁让列表中每个健康节点都参与容差比较，并修正了高延迟值相加溢出的问题。改动位于各端共用的核心，已有配置重新使用更新后的核心即可生效。

选点回归覆盖容差边界、明显改善、探测失败和高延迟。核心 Go 测试、选点包测试、vet 及 Windows x64 核心交叉编译通过。

在 Mac 上用已安装的 Flux6 0.2.0 核心启动独立的回环监听，固定使用 WARP 接入点 `[2606:4700:103::1]:443`，外层连接绑定 en0。Cloudflare 返回 `warp=on`、`colo=HKG`。房间 1883358196 的接口显示正在直播，超清 HLS 请求返回 HTTP 403，FLV 请求约 5 秒结束，收到 0 个视频字节。随后用隔离的 Chrome 经同一路径打开官方播放器，房间页和播放信息均返回 200，两分钟内未观测到起播。

同一接入点到 Cloudflare 测速端点的对照采样每 5 秒请求 1 MB，每次新建 HTTPS 连接。12 次全部完成，中位耗时 0.608 秒。首次为 4.749 秒，后续 11 次为 0.536–0.694 秒。该样本覆盖已发布核心的固定节点传输。Windows 真机的播放卡顿次数、缓冲时长及自动选点补丁的播放效果仍待验证。

同一工作区随后补了自动组启动时的缓存回归。若首次选择发生在测速完成前，而首选和更快的候选在下一次访问前都完成了测速，旧逻辑会把首选视为已测节点，继续沿用最长 10 秒的缓存。核心现在保存作出选择时是否已有测量结果，临时选择满 1 秒后可在下次访问时按最新数据重算。已建立的媒体连接继续使用原有通道。回归用 900 和 100 毫秒的两个节点复现了旧行为。桌面参数下的 Go 核心测试、自动组测试、vet 和 Windows x64 核心交叉编译均通过。

在 macOS 的独立 Flux6 实例上使用 28 个 WARP 自动节点，验证了 HKG 出口。原房间 1883358196 已无可用直播流，因此在房间 545068 测了 HEVC、清晰度 250 的完整 HTTP/2 fMP4 分片，每轮约 3 分钟。慢分片指从发请求到读完的时间超过该片的播放时长。同一 CDN 主机、相同序列号、时长和字节数的样本用于配对。

| 对照 | 共同分片 | 首字节中位数（前 → 后） | 首字节 P95（前 → 后） | 慢分片（前 → 后） |
| --- | ---: | ---: | ---: | ---: |
| 已安装 0.2.0 与补丁核心 | 117 | 774 → 735 毫秒 | 1,443 → 1,800 毫秒 | 56 → 39 |
| 同源码分别构建原逻辑和补丁，共用一份官方清单 | 159 | 633 → 726 毫秒 | 931 → 1,870 毫秒 | 25 → 43 |

另一次同源码对照由 B 站分配到不同 CDN 主机，各读完 148 片，慢分片分别为 58、62 片。共用清单的对照中，两边的媒体连接均走 103-1-443。结果只验证了启动选点的行为修复，未验证持续播放的慢分片比例下降。Windows 原生播放仍待实机验证。

同一补丁构建还对照了现有的 TCP 并发开关。关闭时，自动组选到 104-1-500，约 186 秒内完整接收 180 个分片，首字节中位数 649 毫秒，P95 为 872 毫秒，7 片下载超过播放时长。开启时，实际媒体连接走 103-1-443，连到了同一 CDN 域名下的另一个地址，只完整接收 1 片，另有 3 次到达 12 秒时限仍未读完。两侧实际路径不同，这一轮没有证明开关本身的效果。测试实例均已退出。

### 固定节点及 CDN 的直播长连接对照

在 macOS 上将隔离的 Flux6 核心固定到 104-1-500，并将房间 545068 的官方媒体域名固定到先前通过该节点实际连到的 IPv4 地址 117.162.47.163。保留 HTTPS 证书校验，定期读取核心连接表核对节点和地址。原房间 1883358196 当时未提供直播流。每个实例的完整 HEVC 分片均复用同一条 HTTP/2 连接。

默认 MIPS 栈的单独基线约 186 秒，共 141 片，首字节中位数 667 毫秒、P95 为 2,337 毫秒，51 片下载超过播放时长。51 个慢分片从请求发出到交给 MASQUE 的中位数为 0.19 毫秒，从此处到收到覆盖请求的 TCP 确认为 42 毫秒，从确认到第一批响应数据进入隧道为 1,033 毫秒。独立的 2 分钟探测在分片等待响应头时通过同一 TLS 连接发出 32 次 HTTP/2 PING，31 次在 2 秒内得到应答，应答往返中位数为 658 毫秒；同期本机到 WARP 的 QUIC 平滑往返中位数为 41 毫秒。这是客户端所见的时间，无法单独识别出口后的线路拥塞和 CDN 内部等待。

| 默认 MIPS 与候选 gVisor | 每侧用于比较的完整分片 | 首字节 P95（毫秒） | 慢分片数 |
| --- | ---: | ---: | ---: |
| 同时取相同分片，第一轮 | 122 | 1,624 → 1,543 | 49 → 41 |
| 交换实例启动顺序后取相同分片 | 139 | 1,480 → 1,230 | 41 → 33 |
| 每对相邻新分片随机分给两侧，均为 CDN MISS | 84 | 1,320 → 2,013 | 34 → 48 |

同片样本按序列号、时长及完整内容 SHA-256 配对。第二轮默认栈另有一片在 12 秒超时。最后一轮避免两侧相互预热同一片缓存后，候选配置的慢分片比例由 40.5% 上升至 57.1%。此次只在测试实例中更改了内层 TCP 栈，保留产品默认设置。Windows 原生长连接仍缺少同路径样本。

## 2026-11-28 · 三端仪表盘接入北科大校园网用量

三端统一仪表盘新增「北科大校园网用量」独立卡片，与本机「流量统计」同时显示。桌面把两张卡片并排展示，手机布局支持调整卡片顺序。卡片自动读取用量，也可手动刷新。核心向校方门户确认本设备的认证状态，读取门户返回的 IPv4、IPv6 MB 数值及可用余额。账号留在当次核心请求内。切换网络或刷新时会重新查询，未登录与读取失败各有提示。

在已认证设备上只读核对了学校成功页采用的字段和单位。离线回归使用合成账号，嵌套 Go 模块测试、vet 和 Flutter 分析通过。独立卡片通过 399 项相关回归和 2 项离线界面渲染检查，覆盖自动查询、刷新、失败后清除旧值，以及桌面并排和手机堆叠布局。macOS arm64 Release 应用与 Android arm64 Debug APK 构建成功，已核对包内核心包含新方法。Windows x64 核心交叉编译成功。Windows 原生界面构建、三端安装及实际客户端联网对照仍待实机验收。

## 2026-11-28 · 三端仪表盘卡片编辑

两列和四列布局读取与手机相同的本机卡片顺序。顶部连接和网络控制固定，下方支持跨行拖动、移除和加回。桌面网格与手机列表共用编辑晃动、抬起和增删动画。拖动时显示原卡，邻卡提前让位，放开后再保存。取消手势恢复原顺序，系统减少动态效果设置作用于编辑器。

Flutter 分析通过。379 项相关回归和离线渲染检查覆盖三端鼠标或触摸手势、提交前的让位、取消回位、增删过渡、隐藏后的查询释放，以及恢复本机设置后的单列、两列和四列布局。macOS 独立预览使用合成数据。Windows 原生运行和 Android 真机手势仍待设备验收。

## 2026-11-28 WARP 校园直连、网站屏蔽与 IPv6 诊断

统一客户端可从配置页编辑 WARP 的校园直连和网站屏蔽规则，并手动检测两个 WARP 接入点的 IPv6 TCP 连通性。新配置预填 `edu.cn`，远程规则集精简为 BanAD。旧版默认配置在保存或重新生成时迁移，保留用户自定义规则集及其依赖。操作步骤见[使用说明](../../apps/android/FREEV6.md#warp-分流)。

Flutter 静态分析和 483 项相关测试通过。共享 Go 和嵌套核心通过测试与 vet，合成配置覆盖屏蔽优先级、校园直连及默认路由。macOS Release 应用和 Android ARM64 Debug 包构建成功，Android 宿主与服务单元测试通过。Windows x64 仅交叉编译了 Go 核心。此次未验证 Windows 原生客户端、系统安装或真实校园网和 MASQUE 隧道连通性。

新建 WARP 配置的校园直连随后补入 `202.204.48.66/32`。原有的 `edu.cn` 已覆盖 `jwc.ustb.edu.cn` 和 `i.ustb.edu.cn`。Flutter 分析与 7 项相关测试通过。使用实际核心离线匹配三个目标均得到 DIRECT，相邻的 `202.204.48.65` 和 `202.204.48.67` 仍走默认路由。

三端的「WARP 分流」页精简了七种语言的文案。模式提示仅在全局或直连模式下出现，IPv6 检测在用户操作后显示进度和结果。Flutter 静态分析和 252 项相关测试通过，中文窄屏与英文宽屏的页面回归均通过。macOS 使用独立离线预览核对中文首屏。

## 2026-11-28 · Flux6 0.2.1 候选

从发行主线 `314a798` 整合三端仪表盘、北科大用量、WARP 分流与诊断、流量详情和致谢页修改。[发行说明](../releases/v0.2.1.md)列出本版的用户可见变化。macOS 与 Android 构建号为 2026112804，Windows 为 4。Windows 安装验收从版本清单读取预期版本。

整合后的共享 Go 和嵌套核心通过测试与 vet，Windows x64 核心交叉编译成功。按七种语言的 ARB 重新生成界面文本，Flutter 分析和 304 项相关测试通过，覆盖卡片增删与排序、校园网用量、升级配置、分流规则优先级及 IPv6 检测结果。测试使用隔离数据，真实校园网及 MASQUE 隧道连通性留待设备验收。

## 2026-11-28 · Flux6 0.2.1 正式发布

[发行 PR #41](https://github.com/study-233/flux6/pull/41) 已合入主线，合并提交 `bf8184a` 与验收提交 `5dc8d24` 的源码树一致。三端共用的 [v0.2.1](https://github.com/study-233/flux6/releases/tag/v0.2.1) 标签指向验收提交。七份公开附件的文件名、大小和 SHA-256 均与本地交付文件一致，Windows 清单中的下载地址和摘要与本次安装包相符。

Flutter 全量回归通过 5,371 项，跳过 2 项。macOS 签名核心另行通过离线 IPC 回归，Android 应用与服务通过 Gradle 单元测试。macOS 和 Android 包的签名证书均与 0.2.0 一致。[Windows x64 构建](https://github.com/study-233/flux6/actions/runs/46154790342) 已验证安装、核心摘要和卸载。真实校园网和 WARP 隧道未在本次发布中进行设备验证。

## 2026-11-29 · Windows 托盘、桌面快捷方式与默认仪表盘

核对 0.2.1 发行包后，确认主程序的七个尺寸均为 Flux6 图标，通知区域仍加载 FlClash 状态图标。Windows 托盘现从默认奶牛猫 SVG 生成四种状态图标，分别对应停止、运行、TUN 和安全模式。安装器在公共桌面创建指向主程序的 Flux6 快捷方式，卸载时删除。

Windows 默认仪表盘将「北科大校园网用量」和「流量统计」放在首排可编辑卡片。沿用 0.2.1 默认顺序的安装在升级时采用新排列，用户调整过的顺序和移除记录继续保留。

在 macOS 上，Flutter 分析和 346 项相关回归通过，覆盖 Windows 两列和四列首排布局、校园用量卡片及卡片编辑。检查了四种托盘状态的 28 帧 ICO，并在深浅背景核对了 16 和 32 像素的显示效果。NSIS 使用合成文件编译通过。Windows 原生构建、交互式安装、卸载和任务栏显示待实机确认；Windows 发行工作流已增加桌面快捷方式目标和卸载清理检查。

## 2026-11-29 本地分支合并与清理

本地 `main` 从 `fc193e0` 整合了 Windows 托盘和桌面快捷方式、默认仪表盘、发布构建缓存、旧版 macOS 代理端口及两份历史维护记录。两处工作树里的修复也已提交。`9bf56a4` 修正自动选点的延迟容差和首次测速后的重选，`4c20bb7` 让从未设置分流的旧 WARP 配置在下次保存或重新生成时采用校园直连默认值。已保存的自定义列表、显式清空的列表和手写直连规则均予以保留。

逐一核对提交可达性后删除了 17 个本地分支。16 个关联工作树停在各分支的最终提交，保留各自的构建缓存、安装包和验收资料。`chore/retire-old-candidates` 单独保留。该分支拟移除的 147 个历史文件已逐一与 `v0.1.4` 比对，Git 对象完全一致。

两项新增选点回归在原逻辑上复现问题，在修复后通过。合并后的嵌套 Go 核心和选点包通过测试与 vet，Windows x64 核心交叉编译成功。macOS 服务配置的 5 项 Swift 测试、Flutter 静态分析和 346 项相关回归通过。验证范围限于本机自动化检查，未进行 Windows 原生安装或实网播放验收。

## 2026-11-30 合并历史验收归档

已将 `chore/retire-old-candidates`（`8dbea8a`）合入本地 `main`。移出的 147 个文件均与 `v0.1.4` 同路径的 Git 对象及文件模式一致，可从该标签按原路径取回。[历史验收索引](../releases/macos-validation.md)

归档链接的 16 个目标均可在该标签中读取。用 36 份归档样本重算性能报告，两个 CSV 的全部记录与原版一致。仓库和文档检查、6 个技能校验、9 项维护测试及官网构建通过。本次验证使用历史样本，未重新采集原生窗口性能或构建客户端。

## 2026-12-01 · Flux6 0.2.2 桌面最终验收候选

从当前功能分支接入单行路径、独立 WARP 入口选择和订阅策略组目录。发行源码与隔离验收窗口使用同一套页面及配置组合逻辑。离线订阅包含 176 个节点、12 个策略组，WARP 包含 28 个接入点。用内嵌 Mihomo 解析生成的配置并分别切换 WARP、规则出口和全局出口，通过。Flutter 静态分析、366 项相关回归、独立客户端交互测试及根 Go 和嵌套核心的测试与 vet 通过。

已打开 macOS 最终验收窗口。读屏标签通过 Flutter 测试，原生窗口启动时仍报告 AXTree 更新错误，VoiceOver 实机行为待核实。此次仅验证离线配置和交互。17 个历史工作树均干净，提交已包含在本地 main。随后用正式的离线 WARP 模板核对了未添加订阅时的仪表盘、代理分组和首个订阅导入。用户确认界面后，进入 GitHub 主线合并和三端安装包准备阶段。

## 2026-12-01 · Flux6 0.2.2 安装包验收

三端安装包使用提交 `95751a4`，与主线合并提交 `f58aa95` 的源码树一致。已清理此次功能分支和 Windows 构建分支。候选附件已在本地备齐，公开版本仍为 0.2.1。[发行 PR #43](https://github.com/study-233/flux6/pull/43)

macOS 和 Android 构建号为 2026120101，两端签名证书均与 0.2.1 相同。macOS DMG 挂载及更新 ZIP 解包校验通过，包内签名核心通过本地 IPC 读取和验证了 28 个样本节点。Android ARM64 APK 验签通过，应用与服务的 Gradle 单元测试通过。Flutter 全量回归通过 5,386 项，默认跳过 2 项，其中桌面 IPC 集成用例已单独启用并通过。真实校园网、WARP 链路及 macOS VoiceOver 仍待设备验证。

Windows x64 构建号为 5。原生运行器验证了安装、桌面快捷方式目标和卸载清理。本地核对了更新清单的安装包地址和 SHA-256、便携包内的核心摘要及发行源码对应的提交。[Windows 原生构建与安装验收](https://github.com/study-233/flux6/actions/runs/46628925986)

## 2026-12-01 · Flux6 0.2.2 正式发布

GitHub Latest 已切换到 0.2.2。公开标签指向验收提交 `95751a4`，七份公开附件的名称、大小及 SHA-256 均与验收包一致。草稿阶段从 GitHub 下载的 Windows 更新清单与本地文件逐字节相同，清单中的地址和摘要对应正式安装程序。[Flux6 0.2.2](https://github.com/study-233/flux6/releases/tag/v0.2.2)

README 的 DONE 已说明订阅出口的添加入口、两跳节点的切换、卡片排列及校园网用量。官网使用此次公开附件的元数据生成下载链接，并提供中英文更新日志。macOS 0.2.x 客户端从 GitHub Release 获取 DMG，0.1.x 的 Sparkle 通道继续服务旧宿主。[README 更新](https://github.com/study-233/flux6/pull/45)

## 2026-12-02 · 主工作区编译缓存清理

按[开发指南](README.md#签名和缓存)预览并清理 `compile` 组。5 个目录共占 15.40 GiB，包括 Go 编译缓存、macOS 构建和模块缓存，以及公共 Flutter 工程的 `build` 和 `.dart_tool`。清理后再次预览为 0 项。按目录占用扣除本地归档，估算净减少 14.98 GiB。

仪表盘验收脚本、截图、日志、Gradle 测试报告及发行调试符号已归档到 `build/retained-evidence/local-cleanup-20261202/build-evidence.tar.gz`。归档保留仓库相对路径，329 个普通文件的 SHA-256 和 34 个符号链接的目标均与原件一致。同目录的 `contents.json` 和 `compile.json` 分别记录文件摘要与清理清单。保留 17 个历史工作树、工具链，以及含运行配置或凭据夹具的探针。

清理前后，本地 0.2.2 的 7 个发行附件均与[发布清单](../../site/release.json)的大小和 SHA-256 相符。本次只验证本地清理与发行文件完整性，未重新构建客户端或进行实机验收。

## 2026-12-04 · 流量历史损坏恢复

Windows 的 `save traffic usage: invalid character '\x00' looking for beginning of value` 已用合成文件复现。旧核心在关闭临时文件后立即替换流量历史，缺少显式刷盘。系统故障可能使缓存中的数据丢失，现场日志只能证明 JSON 解码遇到了空字节。[Windows 文件缓存](https://learn.microsoft.com/en-us/windows/win32/fileio/file-caching)

共享核心在替换流量历史前同步文件，并在保存后更新同目录的 `traffic-usage.json.last-good`。读取损坏历史时，核心先逐字节备份到 `traffic-usage.json.corrupt-<SHA256>.bak`，再按月份、统计模式和上下行方向恢复完整数值。与快照重叠的计数取较大值。全零且没有快照时会重新开始统计，备份失败则保留原件和内存里的增量供重试。

嵌套 Go 核心全量测试及 vet 通过。macOS arm64 核心通过隔离 IPC 验证首次读取和重启后的本月、累计及仅代理读数。Windows x64 核心和测试程序、Android arm64 Go 移动包均已交叉编译。Windows 实机运行、断电场景和安装包验收仍待验证。

## 2026-12-12 · WARP 自动恢复、流量历史与北科大用量

基于 `da1fa8a`（含 [#47](https://github.com/study-233/flux6/pull/47)）。在固定版本 Clash.Meta 的 [URLTest](../../apps/android/core/Clash.Meta/adapter/outboundgroup/urltest.go) 增加[自动恢复补丁](../../apps/android/core/Clash.Meta/adapter/outboundgroup/warp_recovery.go)。内置自动选择组的当前 MASQUE 入口在一分钟内连续三次建连失败后，下一次选点优先避开该入口一分钟。没有可用候选时限制健康检查频率。手动指定的入口保持不变。流量历史在只读启动时也会将恢复出的计数写回快照，覆盖未启动会话即退出后主文件再次损坏的情况。

三端共用的 `freev6.campusUsage` 响应增加账号摘要，Flutter 按本机加盐标识隔离当前账号的采样。北科大卡片支持前台刷新、每日和每月增量、7 天和 30 天门户读数、套餐额度和卡片提醒。周期、缺测和计数回退的处理见[客户端说明](../../apps/android/FREEV6.md)。七种语言的 ARB 已用工程的 `flutter gen-l10n` 重新生成。

嵌套 Go 核心和选点包的测试、vet、选点并发检测通过。Windows x64 核心和测试程序、Android arm64 移动包交叉编译通过。Flutter 3.50.1 离线锁定依赖、静态分析和 503 项相关测试通过，其中包含 macOS 隔离桌面 IPC 测试。校园网详情页用圆环表示已用比例，柱状图支持点击和横向拖动选日，用量提醒移到工具栏。用合成数据检查了窄屏、大字体、紧凑卡片、明暗主题、7 天和 30 天趋势、缺测、首条采样及提醒表单。未运行真实校园网或 WARP 链路，也未进行签名、安装、断电或移动设备后台验收。

Flutter 全量套件通过 5,389 项，默认跳过 2 项（桌面 IPC 已单独启用，另一个用例依赖着色器支持），1 项失败。`test/providers/action_test.dart` 中的远程更新失败用例在读取缓存目录时缺少 Flutter 绑定或 path_provider 插件。在未修改的 `da1fa8a` 源码上单独运行该文件也复现了绑定初始化失败。本次未改动配置更新逻辑或该测试。

## 2026-12-12 · 跟进 FreeV6 0.5.7 的高优先级改动

基于 Flux6 `da1fa8a` 对照[原作者上游变更](https://github.com/evansrrr/free-v6/compare/e5b5b64...dbf58df)，在 0.2.x 的 Flutter 应用和现有 Windows 服务中分别接入。未合并上游历史，未换用 f6-core，也未修改旧版宿主。

- [更新清单](../releases/in-app-updates.md)使用已有 Flux6 Ed25519 公钥校验标签和安装包摘要，下载只跟随允许的 HTTPS 跳转。Android 改为应用内下载。Windows 和 Android 在安装前复核文件，macOS 校验后只读挂载 DMG。签名工具仅用临时测试密钥验证。
- Windows 服务在启动核心前、确认退出后和异常退出回收时，按 Flux6 默认网卡 GUID、别名、断开状态和路由属性清理残留项。清理失败保留会话以便重试。无法确认归属时跳过，不改用户网卡 DNS。
- [WARP 出口](../../apps/android/FREEV6.md)过滤不兼容的节点和失效分组，普通导入保留原有协议范围。主线也能复现普通订阅刷新失败测试意外初始化桌面路径插件的问题，现用模拟核心隔离并校验实际下载异常。

Flutter 3.50.1 锁定依赖与分析通过，全套 5395 项通过、2 项按环境跳过。单独指定本次生成的 Rust 动态库目录后，macOS 离线 IPC 测试通过，另一项依赖当前测试后端不支持的着色器。Rust 服务 42 项测试、格式检查、Windows x64 MSVC 目标 cargo check 与 Clippy、仓库与发布来源检查、9 项维护测试通过。未用正式私钥签名，未发布或安装应用。实际 Windows 残留路由清理、三端升级和真实网络连接尚未实机验证。

## 2026-12-12 · Flux6 0.2.3 本地合并与发布准备

以本地 `main` 的 `da1fa8a` 为基线。合并提交 `b935b6d` 收录了 `feat/recovery-campus-usage`、`fix/upstream-high-priority` 和 `chore/local-cleanup-20261202` 的工作区快照。三个原工作区的文件及暂存状态保持不变。已核对两份功能改动共同涉及的 17 个文件，七种语言按合并后的 ARB 重新生成，产物与合并结果一致。

Flutter 首轮全量测试中，模拟下载失败时缓存的 HTTP 客户端使同一测试进程内 5 个图标集用例收到 HTTP 400。改为在创建客户端前模拟离线后，原分组和独立用例共 189 项通过。Flutter 3.50.1 锁定依赖与静态分析通过，全量复测 5,400 项通过、2 项跳过。macOS 桌面 IPC 用例已用离线夹具单独启用并通过，剩余用例需要当前测试后端不支持的着色器。

根 Go 模块、嵌套核心及选点包的测试与 vet、选点竞态检测、Android arm64 移动包与 Windows x64 核心和测试程序交叉编译均通过。Android 应用和服务共 102 项单元测试、Rust 服务 42 项测试、Windows x64 MSVC 目标检查与 Clippy 通过。仓库、文档链接、维护测试、图标、发布来源、Web 模块及官网静态构建通过。

[0.2.3 发行说明](../releases/v0.2.3.md)已备好。macOS 与 Android 构建号为 2026121201，Windows 为 6。发布前需用同一提交构建并验收安装包和源码，生成[签名更新清单](../releases/in-app-updates.md)并保留 Windows 的 `version.json`。本次没有签名打包、实机安装升级或真实网络验收，官网仍指向 0.2.2。

## 2026-12-12 · Flux6 0.2.3 正式发布

[发行 PR #48](https://github.com/study-233/flux6/pull/48) 合入主线后，`0e1c682` 与三端打包提交 `961bc6c` 的源码树一致。Windows 首轮在解压 Flutter SDK 时因运行器缺少 unzip 中断。工作流增加了缺失时安装该工具的步骤，随后从同一修复提交重新构建三端。macOS 与 Windows 生成的源码归档均指向该提交，4,770 个条目除文本换行外一致。

macOS 和 Android 构建号为 2026121201，签名证书与 0.2.2 相同。DMG 只读挂载、更新 ZIP 解包和签名验证通过，包内核心经离线 IPC 校验了 28 个样本节点。Android APK 已验证签名、包名、版本与 arm64 架构。[Windows x64 构建 6](https://github.com/study-233/flux6/actions/runs/48939421666) 已在临时原生运行器验证安装、快捷方式、版本、核心摘要、更新清单及卸载。便携 ZIP 中的核心摘要也通过了本地复核。

[Flux6 0.2.3](https://github.com/study-233/flux6/releases/tag/v0.2.3) 已设为 GitHub Latest，标签指向 `961bc6c`。公开的 8 份附件均已核对大小与 SHA-256。三端签名更新清单覆盖 APK、DMG 和 EXE，已用客户端公钥独立验签。两份公开更新清单与本地文件逐字节相同，Windows 的 `version.json` 指向本版安装程序。0.2.x 的 macOS 客户端使用 DMG，旧版 Sparkle 通道保持不变。未做 Apple 公证、真实设备覆盖升级、Windows 异常掉线或真实网络验收。

## 2026-12-19 · 流量统计和订阅刷新

在 Flux6 `67413ca` 上，参考 [FlClash v0.9.6 的统计界面](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/views/usage/usage_summary.dart)和[上游订阅刷新修复](https://github.com/concord-net/FlClash/commit/7e648b0c8ed3f076196c27e9ece674f0d52134aa)分别适配。保留 FlClash v0.9.5 导出基线、Go 核心和三端原有服务管理方式，未引入 Concord，也未更改发布版本。

- [仪表盘与详情](../../apps/android/FREEV6.md)增加近七天趋势、日周月切换、逐小时或逐日查询和代理占比。已有月总量继续参与月统计与累计读数，缺失的分时明细不回填。Go 核心在原有历史文件和快照中保存最近两个自然月的分时计数，未指定时段的 `traffic.usage` 请求仍返回原格式。
- 排行仅在查看当前时段时按活跃连接生成，按应用、域名或节点显示前五名。名称不写入统计文件。切换时段或仅代理设置后，丢弃旧请求，更新失败时保留上一次读数并允许重试。
- 订阅下载在校验后、替换文件前再次核对当前配置。修改地址、手动保存、删除或发起新刷新后，过期下载不能回写。启动时补下载缺失的订阅沿用同一校验流程。

Flutter 3.50.1 锁定依赖、七种语言资源及 Provider 生成、静态分析通过。补齐订阅校验失败时的节点转换模拟后，全量测试 5,407 项通过、2 项按环境跳过。重新编译 macOS arm64 核心后，单独启用的离线 IPC 测试通过，覆盖原有总量查询及四种统计范围。另一项需要测试后端不支持的着色器。中文明暗主题、窄屏和大字号使用合成数据检查。

嵌套 Go 核心测试与 vet、统计和代理过滤竞态检测、Android arm64 移动包及 Windows x64 核心交叉编译、仓库检查和 9 项维护测试通过。未签名、安装或发布客户端，未开启真实隧道，尚未做三端实机联网验收。

## 2026-12-19 · 历史排行、连接详情和切网稳定性

继续适配 [FlClash v0.9.6](https://github.com/concord-net/FlClash/releases/tag/v0.9.6) 的[流量统计](https://github.com/concord-net/FlClash/commit/58bf395f2ee34bb9876c8e5fb2e2ecc8940a8b08)和[仪表盘](https://github.com/concord-net/FlClash/commit/c7b27778f697ad6e8dc24eeeba2bb1334b0c4824)。上段的活跃连接排行仍为默认行为。三端继续使用 Flux6 的 Go 核心、WARP 分流和现有服务管理。

- 流量统计记住上次查看的周期。新增可选的[本机历史排行](../../apps/android/FREEV6.md)，按天分别累计应用、域名和节点流量，可保留 7 天或 30 天。支持搜索、分页、查看单项趋势和清除。开启或清除时对正在传输的连接重新取基准，排除内部拨号。每类每天最多记录 1,000 个名称，同时最多跟踪 16,384 条连接。排行使用独立文件，写入间隔约一分钟，异常退出可能损失最近尚未落盘的增量。关闭后删除排行，保留流量总量。
- 内存卡片与详情共用最近 60 个有效样本，显示趋势和峰值。释放内存前发出的旧请求不能覆盖新读数。出口 IP 评分使用已有查询结果，仅在代理、VPN、Tor 标志齐全时显示分数，无新增网络请求。
- 节点搜索和筛选后的测速共用名称、类型及提供者匹配。连接详情显示目标地址和端口，支持按目标端口、ASN 和地区筛选。拒绝没有可导入内容的自定义配置，保存时防止重复提交，关闭保存确认框后保留草稿。
- 参考上游 [Android 网络监听](https://github.com/concord-net/FlClash/commit/b5842971e56a81ea4b0d5887364933b449ac05ac)和[安装权限处理](https://github.com/concord-net/FlClash/commit/e95fa3b853a997552e5ceef522472748422fdb42)，按系统版本选择网络回调，过滤旧网络迟到的 DNS 和断开事件。安装权限不足时提示打开设置，取消安装后可复用已下载的包。Windows 网络监听忽略 [Teredo 地址增删](https://github.com/concord-net/FlClash/commit/250ac34443a41bacb0489e3f6c8094e5e6852edd)。

Flutter 3.50.1 离线锁定依赖、生成代码、格式化检查和静态分析通过。全量测试独立运行 5,414 项通过、2 项按环境跳过。其中 macOS arm64 核心离线 IPC 已单独启用并通过，覆盖排行开关、查询与清除。另一项依赖测试渲染后端不支持的着色器。中文日、周、月视图、保留期设置和窄屏大字使用合成数据检查。

Android 应用及服务 JVM 单元测试 103 项、嵌套 Go 核心测试与 vet、统计竞态检测、Android arm64 移动包和 Windows x64 Go 核心交叉编译、Rust 网络测试 12 项、仓库检查和维护测试 9 项通过。macOS 缺少 Windows C 运行库头文件，完整 Rust 插件的 Windows 交叉检查在第三方依赖处受阻。使用真实 Windows API 绑定和临时 Flutter 消息接口替身，单独对网络监听模块做了 Windows x64 目标类型检查并通过。

未移植依赖 Concord 的抓包扩展、隧道致命错误回调和内存分配诊断，未增加跨维度访问轨迹。未进行原生客户端打包、签名、安装、真实联网、切网或升级验收，未修改发布版本。

## 2026-12-19 · GitHub Actions 复验与规则集缓存清理

提交 `7a81a5e` 在 [CI](https://github.com/study-233/flux6/actions/runs/50488129598)、[Windows x64 构建和安装卸载](https://github.com/study-233/flux6/actions/runs/50488123368)、[Windows 原生 Rust 网络测试](https://github.com/study-233/flux6/actions/runs/50488365047/job/155785334274)和[嵌套 Go 测试与竞态检测](https://github.com/study-233/flux6/actions/runs/50488365047/job/155785334565)中通过验证。Windows 日志确认了应用、核心和安装包构建，离线 IPC、更新清单、快捷方式及核心摘要检查。Android 临时工作流改用 `platforms;android-37.0` 并在 NDK 28.2.13676358 环境生效后开始构建。[ARM64 调试 APK 及 103 项应用和服务单元测试](https://github.com/study-233/flux6/actions/runs/50489482817)通过。以上均使用 GitHub 临时机器，未发布新版本。

[macOS 首轮全量测试](https://github.com/study-233/flux6/actions/runs/50488365047/job/155785334599)发现规则集下载期间更改地址后，刷新返回时旧缓存可能还在。调整测试，让更改发生在模拟编译开始后，刷新返回后立即检查源文件及编译缓存，在本地复现了清理未完成的问题。现在刷新会等待过期文件清理完毕，保留新地址的文件。生成代码和静态分析通过，规则集、订阅、导入与仪表盘共 91 项本地测试通过。真实隧道、手机切网及覆盖升级仍需实机验收。

## 2026-12-19 · 合并统计与稳定性修复，准备 Flux6 0.2.4

[PR #50](https://github.com/study-233/flux6/pull/50) 以 `1e1d244` 合入主线，文件树与验证通过的 `8ef5576` 一致。[主线 CI](https://github.com/study-233/flux6/actions/runs/50493482355) 通过。

[跨平台复验](https://github.com/study-233/flux6/actions/runs/50490853258)覆盖规则集改址和缓存清理。Flutter 全量测试通过 5,415 项、2 项按环境跳过，macOS arm64 构建、离线 IPC 和 342 项重点测试通过。Android arm64 调试包构建和 103 项单元测试、Windows 原生 Rust 网络测试、嵌套 Go 测试、vet 与竞态检测均通过。[Windows 安装包验证](https://github.com/study-233/flux6/actions/runs/50490860368)覆盖离线 IPC、更新清单、安装、快捷方式、核心摘要与卸载。一次性验证工作流未并入主线。

[0.2.4 发行说明](../releases/v0.2.4.md)和三端版本元数据已准备。macOS 与 Android 构建号为 2026121901，Windows 为 7。正式安装包须从本次候选提交构建，并与源码、签名更新清单和兼容旧版 Windows 的清单一起核对。未做真实隧道、手机切网及覆盖升级验收。正式发布前保留 0.2.3 的公开下载入口。

## 2026-12-20 · 正式发布 Flux6 0.2.4

[版本 PR #51](https://github.com/study-233/flux6/pull/51) 合入 `main` 后，[主线 CI](https://github.com/study-233/flux6/actions/runs/50515726753) 通过。合并提交 `c93a96f` 的文件与构建提交 `154cbd4` 一致。[v0.2.4](https://github.com/study-233/flux6/releases/tag/v0.2.4) 指向构建提交，已设为 Latest。官网和发行日志沿用 GitHub 的 UTC 发布日期 2026-12-19。

macOS 和 Android 的签名证书与 0.2.3 一致。macOS 验证了 DMG、模拟拖拽副本、ZIP 解包和成品核心的离线 IPC。Android 验证了 APK 签名、包名、架构和构建号。[Windows 发行工作流](https://github.com/study-233/flux6/actions/runs/50493821004) 在临时环境验证了安装、快捷方式、版本、核心摘要、旧版更新清单和卸载。

客户端验签代码核验了三端安装包。GitHub 公开的 8 个附件大小和 SHA-256 均与本地一致。两份公开清单已完整下载比对，其余附件已比对首段。官网按公开元数据同步下载入口、双语日志和升级提示。0.2.x 使用签名更新清单，保留 0.1.x 的 Sparkle 通道。

未做 Apple 公证、真实联网或真机覆盖升级。旧版 Windows 源码重建脚本的补丁测试在 0.2.3 和 0.2.4 均失败，当前统一客户端打包流程不调用这套脚本。

## 2026-12-20 · 独立流量统计页

三端公共 Flutter 界面按 [FlClash v0.9.6 的导航](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/views/navigation.dart)增加桌面侧栏和手机「工具」入口。仪表盘保留可移除的七日摘要，点按进入同一页面。移植了该版本的[页面与分组排行](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/views/usage/usage.dart)、[用量卡片和图表](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/views/usage/usage_summary.dart)、[占比环](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/ui/percent_ring.dart)、[图例](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/widgets/record.dart)及配套的七种语言文案，沿用上游 GPL-3.0 许可。

[统计页](../../apps/android/lib/views/usage/usage.dart)继续从 Flux6 核心读取数据，保留时段筛选、横向拖动、历史排行自愿开启和页尾总量。未修改计量、存储、连接服务或发布版本。

Flutter 3.50.1 离线锁定依赖、`flutter gen-l10n`、静态分析和 398 项相关测试通过。测试覆盖移除卡片后的入口、返回、隐藏页面暂停刷新、分栏及选中日期的排行查询。使用模拟数据检查了中文明暗主题、窄屏大字、加载、空数据和错误状态。未做原生打包、安装或真机联网验收。

## 2026-12-20 · 准备 Flux6 0.2.4.1

[独立流量统计页补丁](../releases/v0.2.4.1.md)使用四段版本号。macOS 和 Android 构建号为 2026122001，Windows 为 8。Flutter 使用兼容 Pub 的三段版本和 `-patch.1` 后缀，正式包、标签和签名清单使用 0.2.4.1。客户端按数字比较第四段，保留原有预发布版的排序和命名规则。

Flutter 3.50.1 锁定依赖、静态分析和 146 项更新、统计页及规范测试通过。已发布的 0.2.4 不识别四段标签，用户需手动安装。旧版 Windows 的 `version.json` 继续指向 0.2.4，正式包需在发布前另行核对。尚未验证真机升级和真实联网。

## 2026-12-20 · 正式发布 Flux6 0.2.4.1

[发布 PR #53](https://github.com/study-233/flux6/pull/53) 在 [CI](https://github.com/study-233/flux6/actions/runs/50580370386) 和 [Windows 打包、安装与卸载验证](https://github.com/study-233/flux6/actions/runs/50580177626)通过后合入主线。[主线 CI](https://github.com/study-233/flux6/actions/runs/50581651679)通过，合并提交 `e9485fe` 与构建提交 `180fa5c` 的文件树相同。[v0.2.4.1](https://github.com/study-233/flux6/releases/tag/v0.2.4.1) 指向构建提交，已设为 Latest。

Flutter 静态分析和候选提交的 489 项测试通过。macOS 与 Android 复用 0.2.4 的签名身份。macOS 验证了 DMG、拖放副本、应用 ZIP 及成品核心的离线流量统计 IPC。Android 核对了 APK 包名、架构、版本和签名，Gradle 复用了应用和服务模块的单元测试结果。Windows 验证了安装版、桌面快捷方式、便携版、版本及核心摘要。两端源码归档的内容只存在换行符差异。

客户端验签逻辑核对了三个安装包。旧版 Windows 清单沿用 0.2.4，已用对应安装包通过旧 helper 的校验。GitHub 公开的 8 个附件大小和 SHA-256 与本地一致，两份清单已完整下载比对，其他文件核对了前 1 KiB。官网按公开元数据同步下载入口和双语升级提示。

Swift 测试 187 项通过，22 项因未配置旧宿主夹具或需显式启用而跳过。未做 Apple 公证、真实联网或真机覆盖升级。

## 2026-12-20 · 准备 Flux6 0.2.5

[0.2.5](../releases/v0.2.5.md) 使用旧版更新器可识别的三段版本号重新发布独立流量统计页。保留 0.2.4.1 的客户端代码和已发布附件，macOS 和 Android 的构建号递增至 2026122002，Windows 递增至 9。三端需重新构建并核验对应安装包、签名清单和旧版 Windows 的 `version.json`。

## 2026-12-20 · 正式发布 Flux6 0.2.5

[发布 PR #55](https://github.com/study-233/flux6/pull/55) 通过[候选 CI](https://github.com/study-233/flux6/actions/runs/50586606263)和 [Windows 发行工作流](https://github.com/study-233/flux6/actions/runs/50586506130)后合入主线。[主线 CI](https://github.com/study-233/flux6/actions/runs/50587996102)通过，合并提交 `a982159` 的文件树与构建提交 `55c16d7` 相同。[v0.2.5](https://github.com/study-233/flux6/releases/tag/v0.2.5) 指向构建提交，已设为 Latest。保留 0.2.4.1 及其附件。

从 v0.2.4 标签提取的旧客户端在离线测试中跳过了四段标签。使用 GitHub 的实际 Latest 响应、公开签名清单和本地安装包进行回放，0.2.4 和 0.2.4.1 都能发现 0.2.5，并验证 APK、DMG 和 EXE。模拟 API 限流后的跳转测试通过，公开跳转地址也已核对。旧版 Windows 的固定入口返回 0.2.5 的 `version.json`，已用对应 EXE 通过旧 helper 的校验。

Flutter 3.50.1 静态分析和 489 项测试通过。macOS 和 Android 签名证书与上一版一致。验证了 DMG、拖放副本、ZIP、成品核心的离线 IPC 以及 APK 包名、版本和架构。Android 原生单元测试复用 Gradle 缓存。Windows 临时环境验证了安装、卸载、快捷方式、版本与核心摘要，本地核对了便携版和源码归档。GitHub 公开的 8 个附件大小和 SHA-256 与本地一致，两份清单完整下载比对，其他附件核对前 1 KiB。没有进行 Apple 公证、真实隧道或真机覆盖安装。

## 2026-12-20 · 恢复流量统计中的应用排行

参照 FlClash v0.9.6 的[进程查找策略](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/models/clash_config.dart#L2715)和[常规设置](https://github.com/concord-net/FlClash/blob/dc3f620159197a3bfeb99f6d70185266d314de42/lib/views/config/general.dart#L53-L77)，共享客户端默认开启「流量统计」。加载配置和运行中切换时，核心都按 `always` 查找新连接所属的进程。关闭后恢复原有偏好。此前按需查找时，缺少进程名的连接无法计入应用排行，页面又隐藏了空分组。现在[统计页](../../apps/android/lib/views/usage/usage_details.dart)在排行可用时保留「应用」栏，识别到新应用后自动刷新。历史排行仍须单独开启。

Flutter 3.50.1 静态分析、641 项相关测试和嵌套 Go 核心的 7 项离线测试通过。使用模拟数据核对了宽窄屏、明暗主题、应用名缺失和新连接出现后的排行。未进行原生打包、安装、真实隧道或各系统的进程权限验证，未发布新版本。

## 2026-12-22 · 发布兼容性和上游界面移植检查

在[发布技能](../../.agents/skills/release/SKILL.md)中加入旧版更新器回放，在[界面技能](../../.agents/skills/ui-work/SKILL.md)中补充数据来源、开关联动和空状态检查。离线使用两个历史标签的 Dart 解析器，确认 0.2.4 跳过 0.2.4.1，两者都识别 0.2.5。临时副本中 16 项 Flutter 定向测试通过，覆盖版本识别、进程查找和应用排行。未发版，未连接真实网络服务，未执行真机覆盖安装。

## 2026-12-26 · 应用排行提交与 Windows 源码包

将应用排行、工具链整理、650 份退役文件和技能周检分开记录。清理后的文件树与 12 月 20 日三端验证快照相同。共享客户端在隔离副本中通过 Flutter 3.50.1 静态分析和 252 项相关测试。定向测试使用系统 SQLite，关闭测试副本的原生构建钩子，未验证真机进程权限或真实网络。

Windows 打包固定构建开始时的提交，从随包源码 ZIP 解压编译，安装器、许可和版本清单也从同一快照读取。校验覆盖暂存、工作区修改、删除、未跟踪输入、缺失文件、忽略的本地配置和构建期间提交变化。本轮未进行 Windows 原生编译、签名、安装或发布。

## 2026-12-30 · 菜单栏品牌、校园网用量与出口检测

[PR #57](https://github.com/study-233/flux6/pull/57) 的应用排行、工具链和 Windows 源码打包在原提交上通过 CI 和 Windows 构建安装检查后合入。此后的修复从合并提交 `33ca493` 开始。

macOS 菜单栏的单色模板和彩色状态图统一由默认奶牛猫 SVG 生成。停止、代理、TUN 和安全模式共 24 份 PNG，覆盖 1 至 4 倍缩放。可从仓库根目录运行 `node scripts/branding/export-icons.cjs --macos-tray` 单独更新，需提供 Sharp。其他平台保留原托盘资源。

读取北科大门户时兼容普通 JSON、带字节序标记或空白的指定回调 JSONP 和数字账号，余额缺失时仍读取双栈用量。仅查询当前设备的认证会话，继续禁止跳转。卡片在前台有限复查未登录或读取失败的结果。WARP 出口检测失败时提供 IPv6 检查入口，自动复查沿用现有前台调度。MASQUE 出口只在本次查询的同一路径、同一路由版本内优先显示 IPv6，未改变隧道或分流规则。[使用说明](../../apps/android/FREEV6.md)

Flutter 3.50.1 离线锁定依赖、生成和静态分析通过。194 项定向检查包含使用合成凭据的 macOS 核心 IPC。将可选 IPC 与默认测试合在同一进程时，编辑器重复初始化 Rust 库，测试器隔离重跑该文件的 16 项用例通过。Android 应用和服务的 103 项 Gradle 单元测试、嵌套 Go 核心测试及 vet、相关探测的竞态检测、Android arm64 移动包与 Windows x64 核心交叉编译通过。macOS arm64 本机签名包通过签名验证，逐字节核对了包内 24 份托盘资源。

门户和双栈出口只用模拟响应与本机回环验证，未接入用户网络、启动 VPN 或验证计费。未替换已安装的应用，未验收实机菜单栏、Windows 原生新包或 Android 真机，未做公证或发布。

## 2026-12-30 · 合并后回归

从 `67ec2bd` 复测。北科大门户返回的状态和用量字符串可带空白，缺项、异常单位和非有限值仍按读取失败处理。详情页和卡片的手动刷新都会重新开启有限重试。换网后旧请求不能覆盖新账号的用量历史。出口检测接受缺少地区的有效 Cloudflare 地址。配置加载期间切换流量统计后，核心按最新偏好识别进程。

在固定版本 Clash.Meta 的 [控制器](../../apps/android/core/Clash.Meta/hub/route/server.go) 修复了连续重载时监听地址竞争和旧订阅未结束的问题。用回环地址验证了快速重载、旧订阅关闭和跨协议端口复用，未变更隧道、分流或凭据存储。

Flutter 静态分析、5,432 项默认测试、Android 应用与服务 103 项单元测试、桌面辅助程序 42 项测试通过。默认套件跳过可选桌面 IPC 和依赖着色器的绘制对比。用合成数据检查了校园网超时、切换账号、排行保留范围和菜单栏状态。未连接真实校园网、启动 VPN、覆盖已安装应用或发布新版本。

## 2026-12-30 · Flux6 0.2.6

[正式版](https://github.com/study-233/flux6/releases/tag/v0.2.6) 和 [PR #63](https://github.com/study-233/flux6/pull/63) 的构建提交为 `72da38f`。macOS 和 Android 的构建号为 2026123001，Windows 为 10。[Windows 原生构建](https://github.com/study-233/flux6/actions/runs/52673997670)通过安装、卸载、快捷方式、核心摘要和更新清单检查。源码 ZIP 的归档注释与构建日志一致，按 Windows 换行规则逐项比对了 Git 归档。

Flutter 静态分析和 5,432 项默认测试通过，另用签名 App 内核心和 Impeller 分别补测了 IPC 与着色器绘制。Android 103 项单元测试通过。APK 和 macOS 应用沿用 0.2.5 的签名身份，核对了 DMG 拖放副本、应用 ZIP、菜单栏图标和对应源码。

发布后检查了 Latest 和八个公开附件，回读两份更新清单。用 0.2.0 至 0.2.5 的七个更新器离线验证三端选包和下载校验，另用 Windows 0.1.3 的更新器验证安装程序摘要。旧版限流处理见[应用内更新](../releases/in-app-updates.md)。未进行 Apple 公证、真机覆盖安装或真实校园网验收。

## 2027-01-02 · macOS 本地应用副本清理

保留已安装的 Flux6 0.2.6。7 份旧应用与现有 ZIP 逐项匹配。另将 5 份历史构建和 3 份仅含 `Info.plist` 的安装器测试样本按仓库相对路径压缩，解压后核对文件摘要、权限和符号链接。归档、原路径清单和校验文件保存在本地 `build/retained-evidence/macos-apps-20270102/`。

确认文件未被占用后，移除上述 15 个目录及 14 份预览、评审和签名前的中间产物。按文件占用估算净减少 1.73 GiB。Spotlight 复查仅返回 `/Applications/Flux6.app`，安装版文件摘要保持一致，本机签名验证通过。未启动或停止应用，未重建、安装或进行联网验收。
