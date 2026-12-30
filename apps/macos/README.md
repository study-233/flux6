# Flux6 macOS

<a id="构建"></a>

## 0.2.x 构建

正式应用使用 [FlClash 派生工程](../android/FREEV6.md)的 macOS runner 和内置核心。在 Apple Silicon Mac 上准备 Xcode 和 由 `python3 scripts/version.py --flutter-sdk` 指定的 Flutter SDK。在仓库根目录执行以下命令。

```bash
bash scripts/macos/build-app.sh
python3 scripts/macos/build-dmg.py --from-app dist/macos/Flux6.app
```

第一步生成签名的 `dist/macos/Flux6.app`。第二步打包 DMG、应用 ZIP 和对应源码，源码取自当前 Git 提交。签名和缓存位置见[开发指南](../../docs/development/README.md#签名和缓存)。

## 安装

下载 Apple Silicon 版 DMG，将 Flux6 拖入「应用程序」。版本与签名说明见[下载安装](../../README.md#下载安装)。

## 开发与验证

0.1.x 由 Swift/AppKit 宿主、XPC 服务和 Go worker 提供系统能力。维护该版本时使用[旧版构建与分发说明](https://github.com/study-233/flux6/blob/v0.1.4/apps/macos/README.md#构建)、[业务与服务手册](DEVELOPMENT.md)和[历史验收索引](../../docs/releases/macos-validation.md)。
