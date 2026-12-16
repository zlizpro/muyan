# 幕演 Muyan v0.7.0 · 可编辑墨迹注释 PDF + MuyanCore + CI

## 新增
- **导出可编辑墨迹注释 PDF**（批注文件菜单）：每一笔墨迹写成一条真实 PDF `Ink` 注释，支持在 PDF 查看器里编辑/打印；白画布笔迹追加到纯白页
- **MuyanCore 模块**：SwiftPM 纯逻辑库（`PresentationTimerModel`、`RemotePairingPolicy`、`PairingAttemptLimiter`），HUD 计时与手机遥控配对已改用它
- **新测试与 CI**：`MuyanCoreTests` 4 项，合计 22 项单测；GitHub Actions `.github/workflows/ci.yml` 在 push/PR 上跑 `swift test` + release build
- P10 计划的所有条目完成

## 安装
下载 `Muyan-0.7.0-arm64.dmg`，拖入「应用程序」覆盖旧版（macOS 14+ · Apple Silicon）。
