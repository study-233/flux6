# 0.1.x 统一客户端候选

本目录保留 FlClash v0.9.3 候选期的预览、桌面 runner 和宿主适配，供历史源码包与隔离探针使用。两端 runner 的上游提交为 `be84736605527034689c95bf27828ff27d912c5e`，沿用[FlClash 许可证](LICENSE)。

0.2.0 起，三端直接从 `apps/android` 构建。现行构建命令见[开发指南](../../docs/development/README.md#020-开发入口)。

复现 0.1.x 预览或覆盖安装验收时，使用对应版本的源码与 Flutter 3.47.6。节点分组的合成样本见[共享夹具](../../shared/fixtures/warp-business-configuration.json)。[候选组装与预览命令](https://github.com/study-233/flux6/blob/v0.1.4/apps/flux6/README.md)

## Windows 完整界面候选

0.1.x 的 Windows 完整界面使用独立宿主和 Go helper。页面及本地补丁见[Windows 适配说明](windows_client/README.md)，离线探针与原生构建步骤见[当时的 Windows 候选说明](https://github.com/study-233/flux6/blob/v0.1.4/apps/flux6/README.md#windows-完整界面候选)。
