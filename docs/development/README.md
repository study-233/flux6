# Flux6 开发与仓库管理

<a id="020-开发入口"></a>

## 0.2.x 开发入口

三端从同一个 FlClash 工程 `apps/android` 构建，Flutter 版本由 `python3 scripts/version.py --flutter-sdk` 统一指定。Android 和 macOS 在 Bash 中执行 `source scripts/android/env.sh`。脚本依次检查显式指定的 `FREEV6_FLUTTER_SDK`、本仓库的 `build/flutter-toolchain/flutter` 和系统 PATH。选中的版本不符会在编译前停止。SDK 放在固定位置，不能依赖临时发布工作树。Windows 构建和 Actions 读取同一版本。

从仓库根目录调用对应平台的入口。

| 平台 | 构建命令 | 产物 |
| --- | --- | --- |
| Android arm64 | `bash scripts/android/build-apk.sh` | `dist/android/<版本>-b<build>/` |
| macOS arm64 | `bash scripts/macos/build-app.sh` | `dist/macos/Flux6.app` |
| Windows x64 | `./scripts/windows/build-flutter.ps1` | `dist/windows/<版本>-unified/` |

工具链、打包和平台检查见 [Android 构建与来源](../../apps/android/FREEV6.md)、[macOS 构建](../../apps/macos/README.md)和 [Windows 构建](../../apps/windows/README.md)。

## 平台与目录

| 目录 | 职责 |
| --- | --- |
| `apps/android/` | 公共 Flutter 应用、嵌套 Go 核心及 Android、macOS、Windows runner |
| `apps/macos/`、`apps/windows/` | 平台版本与发行资源，以及 0.1.x 宿主源码 |
| `apps/flux6/` | 仅保留旧版许可和索引，见[历史源码说明](../../apps/flux6/README.md) |
| `apps/ios/`、`apps/openwrt/` | 预留平台说明 |
| `cmd/`、`internal/`、`mobileapi/`、`shared/` | Go 入口、业务与平台适配、移动接口、协议及跨语言夹具 |
| `assets/branding/`、`third_party/` | 品牌资源、第三方许可与来源索引 |
| `site/`、`scripts/site/` | 官网源码和[静态构建工具](../../site/README.md) |
| `scripts/` | 构建、验证和维护入口 |
| `build/`、`dist/` | 本地工具、构建缓存和发行产物 |

三端的服务职责见[平台边界](../architecture/platforms.md)。

## AI 代理规范与技能

[根 AGENTS.md](../../AGENTS.md) 是统一入口。[技能索引](../../.agents/skills.md) 收录各平台、共享 Go、提交审查和项目发布技能。Android 的架构、命令和编码细则由 `apps/android/.agents/` 维护。来源提交、许可和适配范围见 [借鉴记录](../../.agents/UPSTREAM.md)。

## 分支与提交

从最新 `main` 创建短期分支，例如 `feat/android-onboarding`、`fix/macos-reconnect`、`refactor/windows-ui`、`chore/repository-cleanup`。不使用 `codex/` 前缀，不维护长期 `mac`、`android` 等平台开发分支，不额外建立 `develop`。一个分支处理一个可审查目标；完成检查后合入主线并删除已合并的任务分支。

远端 `main` 禁止删除和强推，合并要求轻量 `checks` 检查通过并与主线同步。仓库规则禁止新建 `codex/` 分支，合并后自动删除任务分支。

使用 Conventional Commits；目录迁移、删除旧内容和功能修改分开提交。多人或多个工作目录同时开发时，每个 worktree 使用独立任务分支，构建产物也留在对应工作目录。删除分支前确认没有未合并提交和活动 worktree。

`origin` 指向自己的发行仓库；`upstream` 保留原作者来源。上游同步使用 `chore/sync-upstream-日期` 临时分支，检查协议、业务、安全修复及许可证，按需合并或摘取。不要用上游版本覆盖本项目 UI。`macos-updates` 如果用于签名更新清单，是部署数据分支，不作为开发分支；仅在启用对应部署功能时创建。

## 版本与发布

运行 `python3 scripts/version.py` 查看各端版本。每个软件版本只创建一个 `v<版本>` 标签和一个 Release，集中提供该版本的各平台附件；平台内部 build 继续独立递增。

版本工具读取 `apps/macos/Resources/Info.plist`、`apps/android/pubspec.yaml` 和 `apps/windows/release.json`。macOS 与 Android 在签名机上打包，Windows 可在 x64 开发机或 Windows 发行工作流构建。发布记录见[变更日志](../../CHANGELOG.md)。

用同一提交生成安装包和对应源码，核验摘要后发布。保留的本地安装包应配对保存源码与校验记录。已发布附件不可覆盖，旧本地产物确认不再用于回归或回滚后可清理。

## 签名和缓存

Android 默认签名位于 macOS 的 `~/Library/Application Support/FreeV6/Development/android-signing/`；Linux 位于 `${XDG_DATA_HOME:-~/.local/share}/FreeV6/Development/android-signing/`。构建器复用原有身份；目录不完整或迁移冲突时停止，不自动轮换密钥。可用 `FREEV6_SIGNING_DIR` 指定其他仓库外目录，或通过 `FREEV6_KEYSTORE` 与对应口令环境变量指定现有签名。

Mac 本机签名保持 `~/Library/Application Support/dev.freev6.build-signing/`，正式证书可由 `FREEV6_CODESIGN_IDENTITY` 指定。本机签名不是 Apple 公证。两个平台的身份备份都在仓库外 `~/Library/Application Support/FreeV6/Development/backups/repo-baseline-20261110/`，不要随源码或产物分发。

缓存分级清理：

```bash
python3 scripts/maintenance/clean.py --help
python3 scripts/maintenance/clean.py --group temporary
python3 scripts/maintenance/clean.py --group compile
python3 scripts/maintenance/clean.py --group temporary --apply
```

默认只预览；`--apply` 才删除。工具检查允许清单、签名文件、符号链接和文件占用。`toolchains` 组需要后续重新下载 SDK，通常保留。清理前停止自己的构建任务，不使用无差别的 `git clean -fdx`，签名及用户运行配置不属于可删缓存。

## 日常检查

以下从仓库根目录运行。Go 范围显式列出，避免 `go test ./...` 扫进本机 `build/` 下的 SDK 示例。嵌套 Android Go 模块必须独立验证。

```bash
python3 scripts/maintenance/check-repository.py
python3 scripts/maintenance/test_maintenance.py
python3 scripts/windows/test-packaging.py
python3 scripts/check-icons.py
python3 scripts/check-publisher.py
node --experimental-vm-modules scripts/check-web-modules.mjs
go test -timeout=180s ./cmd/... ./internal/... ./mobileapi/...
go vet ./cmd/... ./internal/... ./mobileapi/...
```

在 `apps/android` 执行 `flutter pub get --enforce-lockfile`。修改翻译后执行 `flutter gen-l10n`，修改模型、数据库或 Provider 后执行 `dart run build_runner build`。先运行 `flutter analyze --no-pub --no-fatal-infos` 和相关测试，再运行 `dart run tool/test.dart -- --no-pub`。同一工作目录内串行运行 Flutter 测试与打包，避免覆盖共享资源。

公共 Flutter 和嵌套 Go 核心的测试从 `apps/android` 及 `apps/android/core` 分别运行。锁文件、分析、受影响的 Flutter 套件、Go 与 Gradle 命令见[构建与验证](../../apps/android/FREEV6.md#构建与验证)。平台原生改动按对应 runner 验证。

## CI 与验收边界

日常 PR 在 `.github/workflows/ci.yml` 运行一个 Ubuntu `checks` 任务，5 分钟超时。同一分支的新提交取消过时运行；任务分支由 PR 触发，合入 `main` 后再做轻量检查。

| 检查 | 远端执行条件 |
| --- | --- |
| 目录、文档链接、版本、第三方来源、源码包输入跟踪 | 每次执行 |
| 维护保护测试、图标、发布来源、Web 模块引用、官网静态构建 | 每次执行 |
| 共享 Go test/vet | `cmd/`、`internal/`、`mobileapi/`、根 Go 依赖或 CI 配置变化；手动运行时也执行 |

只改文档、UI 或平台文件时不安装 Go 工具链、不跑 Go 编译；共享业务变更才增加 Go 验证。使用单一稳定的 `checks` 门禁，避免按路径跳过整个工作流使合并永远等待。

Windows 发行工作流在 Windows x64 runner 构建 Flutter 客户端和 NSIS 安装包，检查旧版更新清单兼容性并验证安装和卸载。日常 PR 的 `checks` 覆盖范围见上表。平台发布另行记录打包、签名、安装和实机验收结果。[CI 配置](../../.github/workflows/ci.yml) · [Windows 发行工作流](../../.github/workflows/windows-release.yml)
