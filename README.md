> **本项目仅供学习与技术交流。请遵守相关法律法规和所在学校的校园网管理规定。**
>
> **如发现侵权、违规或其他问题，请通过 [GitHub Issues](https://github.com/study-233/flux6/issues) 反馈。我们会尽快核实，确认问题后及时下架相关内容。**

<div align="center">
  <img src="assets/branding/icon.svg" alt="Flux6" width="100" height="100" />
  <h1>Flux6</h1>
  <p>教育网通用 IPv6 免流客户端，支持 macOS、Android 和 Windows。</p>
  <p>
    <a href="https://github.com/study-233/flux6/releases/latest"><img src="https://img.shields.io/github/v/release/study-233/flux6?logo=github" alt="最新版本" /></a>
    <a href="https://github.com/study-233/flux6/releases"><img src="https://img.shields.io/github/downloads/study-233/flux6/total" alt="发行附件总下载量" /></a>
  </p>

[🌐 官网](https://study-233.github.io/flux6/) · [↓ 下载](#下载安装) · [发行说明](CHANGELOG.md) · [💬 反馈](https://github.com/study-233/flux6/issues) · [📖 开发文档](docs/development/README.md)

</div>

## 界面

<p align="center">
  <a href="https://study-233.github.io/flux6/assets/macos.png"><img src="https://study-233.github.io/flux6/assets/macos.png" alt="Flux6 桌面仪表盘" width="65%" /></a>
  <a href="https://study-233.github.io/flux6/assets/android.png"><img src="https://study-233.github.io/flux6/assets/android.png" alt="Flux6 Android 仪表盘" width="23%" /></a>
</p>

## 下载安装

| 平台 | [Flux6 0.2.6](https://github.com/study-233/flux6/releases/tag/v0.2.6) |
| --- | --- |
| macOS 14 及以上 · Apple Silicon | [DMG](https://github.com/study-233/flux6/releases/download/v0.2.6/Flux6-0.2.6-macos-arm64.dmg)（项目签名，未经 Apple 公证） |
| Android 7.0 及以上 · ARM64 | [APK](https://github.com/study-233/flux6/releases/download/v0.2.6/Flux6-0.2.6-android-arm64.apk) |
| Windows x64 | [安装程序](https://github.com/study-233/flux6/releases/download/v0.2.6/Flux6-0.2.6-windows-amd64-setup.exe) · [便携 ZIP](https://github.com/study-233/flux6/releases/download/v0.2.6/Flux6-0.2.6-windows-amd64.zip)（完整解压后运行） |

从 0.2.x 升级会保留配置、凭据和用量历史。从 0.1.x 升级会清空旧数据，请先断开连接并退出旧版。详见[应用内更新](docs/releases/in-app-updates.md)。

## DONE

- 内置 WARP 需要可用的 IPv6 网络。首次启动时同意注册设备，配置完成后点「连接」
- 内置 28 个 WARP 接入点，可批量测速、自动优选，也可手动指定入口
- 支持从订阅链接或本地文件导入代理配置。在「配置 → ＋ → 添加 WARP 出口」粘贴订阅或节点分享链接，即可先经过 WARP，再从自己的节点访问网络
- 「代理」页分别列出 WARP 入口和订阅出口，可按节点名或策略组搜索。桌面仪表盘按连接顺序显示两跳，点击任一端即可换节点
- 支持按域名和网段设置直连规则，连接 WARP 时也能访问校内资源
- 实时查看上传和下载速度，按本次连接、本月或累计查看用量，也可在「流量统计」中查看应用排行
- 北科大校园网用户登录后，可在仪表盘查看 IPv4、IPv6 用量。门户未提供余额时仍会显示用量，暂时读不到用量时会自动重试
- 可拖动仪表盘卡片排序、隐藏或加回可选卡片。桌面端会利用同行空位，状态、速度和出站控制始终可用
- 仪表盘分别显示客户端和内核的内存占用
- macOS 菜单栏用 Flux6 奶牛猫图标显示连接状态。Windows 安装版会创建桌面快捷方式，托盘显示 Flux6 图标
- 桌面端可设置开机自启和快捷键，三端均可切换深浅色主题和配色

## TODO

暂无。

## 致谢

- [evansrrr / FreeV6](https://github.com/evansrrr/free-v6)
- [chen08209 / FlClash](https://github.com/chen08209/FlClash)
- [chen08209 / Prism UI](https://github.com/chen08209/prism_ui)
- [MetaCubeX / mihomo](https://github.com/MetaCubeX/mihomo)

## 许可证

[客户端（GPL-3.0）](apps/android/LICENSE) · [官网（GPL-3.0）](site/LICENSE) · [第三方许可](THIRD-PARTY.txt)

## Star History

<a href="https://www.star-history.com/?repos=study-233%2Fflux6&amp;type=date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=study-233%2Fflux6&amp;type=date&amp;theme=dark" />
    <img alt="Flux6 星标数随时间的变化" src="https://api.star-history.com/chart?repos=study-233%2Fflux6&amp;type=date" />
  </picture>
</a>
