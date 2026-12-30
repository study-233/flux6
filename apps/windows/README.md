# Flux6 Windows

## 0.2.x 构建

使用干净的 Git 工作树构建。脚本会拒绝暂存、未暂存和未跟踪的改动，`-SkipChecks` 也保留这一检查。构建开始时会记录提交号，生成并校验对应源码 ZIP。编译、安装程序和随包许可都取自这份 ZIP 的独立解压目录。交付的源码 ZIP 保留同一个提交号，可读取 ZIP 归档注释与构建日志比对。

从 [FlClash 派生工程](../android/FREEV6.md) 构建原生 Windows x64 runner、核心和 Flux6HelperService。安装版程序位于 Program Files 下的 Flux6 目录，TUN 服务按需申请系统授权。便携版支持普通用户启动核心和使用系统代理。凭据由当前 Windows 用户的 DPAPI 保护。

在具备 Visual Studio C++、由 `python scripts/version.py --flutter-sdk` 指定的 Flutter SDK、Rust、Go 和 NSIS 的 Windows x64 环境运行 `./scripts/windows/build-flutter.ps1`。产物位于 `dist/windows/<版本>-unified`。

版本与构建号取自 [release.json](release.json)。发布构建会核验安装包和核心摘要，并在临时 Windows 环境验证静默安装与卸载。三段版本还会生成并核验旧客户端可读的更新清单。四段补丁发布时沿用上一个三段版本的 `version.json`，新版安装包由三端签名清单覆盖。[Windows 发行工作流](../../.github/workflows/windows-release.yml)

## 0.1.x 历史实现

旧版 Tauri 窗口、独立 Flutter 宿主、Go helper 和安装兼容的开发说明随原版本保存。[0.1.4 Windows 指南](https://github.com/study-233/flux6/blob/v0.1.4/apps/windows/README.md) · [迁移与验收](../../docs/development/windows-flutter-acceptance.md)
