# Windows Flutter 重构实施方案（历史记录）

0.1.x 从 Tauri 窗口迁移到独立 Flutter 宿主时，沿用了原有 Go helper，并为安装身份和 WebView 偏好设计了迁移流程。W0–W5 方案、功能对照、接口约束和数据兼容细节保存在[原始实施方案](https://github.com/study-233/flux6/blob/v0.1.4/docs/development/windows-flutter-refactor.md)。各阶段的实际结果见[仓库维护记录](repository-maintenance.md)。

0.2.0 的 Windows runner 和原生服务位于 `apps/android`。[现行 Windows 构建说明](../../apps/windows/README.md)
