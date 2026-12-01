# macOS 历史验收记录

2026-11-10，维护者确认首个公开版本的 macOS 安装验收完成。该版本使用项目签名，未进行 Apple 公证。系统版本、设备与联网场景的覆盖范围以各次原始记录为准。[0.1.0 发行清单](first-public-release.md)

## 保留的验证记录

早期 Swift/XPC 宿主的报告、原始截图、录屏、性能采样及校验文件按验收日期保存在 Git 标签 `v0.1.4` 的原路径。

| 验收范围 | 原始记录 |
| --- | --- |
| Flutter 宿主与独立数据域 | [11 月 7 日宿主集成](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-07-flutter-host/README.md) |
| 候选包安装、升级与回退，界面与性能 | [11 月 7 日候选包验收](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-07-p5-p6/README.md) |
| 启动出口、WARP 自动准备 | [11 月 8 日启动出口](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-08-startup-egress/README.md) · [11 月 9 日自动准备](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-09-auto-warp/README.md) |
| 准备与下载、节点排序与整组测速 | [11 月 10 日准备与下载](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-10-setup-download/README.md) · [11 月 10 日节点批量操作](https://github.com/study-233/flux6/blob/v0.1.4/docs/compose/audits/2026-11-10-node-batch/README.md) |

现行客户端使用 FlClash 的 macOS runner。构建入口和 0.2.0 原生验证分别见 [Mac 指南](../../apps/macos/README.md)和[仓库维护记录](../development/repository-maintenance.md#2026-11-28--flux6-020-正式发布)。
