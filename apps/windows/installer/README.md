# Windows x64 安装器

0.2.0 使用 NSIS 将 Flutter 客户端、FlClashCore 和 Flux6HelperService 安装到 64 位 Program Files 下的 Flux6 目录。构建所需工具和入口见[Windows 指南](../README.md)。

安装和卸载均使用管理员权限，拒绝重解析点目录，并检查目标目录中是否有客户端或核心正在运行。若已登记 Flux6HelperService，安装器先调用已有服务程序卸载服务。升级前从托盘退出客户端。

安装器在 HKLM 的 64 位视图登记 Flux6 卸载项。卸载时按构建生成的文件清单删除程序，随后移除开始菜单快捷方式和卸载项。[NSIS 脚本](flutter.nsi) · [进程检查](check-install.ps1)

0.1.x 的 Go helper、当前用户卸载项及 WebView 数据迁移见[旧版安装器说明](https://github.com/study-233/flux6/blob/v0.1.4/apps/windows/installer/README.md)。
