# 幕演 Muyan v0.7.1 · 一键回归脚本与 CI

## 新增
- **`Scripts/regression.sh`**：一条命令跑完
  - 22 项单测（MuyanTests 18 + MuyanCoreTests 4）
  - 3 页测试 PDF fixture 生成
  - 10 个核心 GUI 探针：fragment 同步、观众窗点击翻页、黑屏逻辑、冻结/Break/输入上下文、计时/高清缩放、数据包、可编辑墨迹注释、Beamer 帧、导航器、Split Notes
  - 实时手机遥控：配对 → 令牌轮换 → 旧 401 / 新 200
  - 失败退出码 1，日志在 `$TMPDIR/muyan_regression`
- CI 在 `swift build -c release` 后运行 `bash Scripts/regression.sh --skip-tests --no-build`
- 本机结果：**PASS=13 FAIL=0**

## 安装
下载 `Muyan-0.7.1-arm64.dmg`，拖入「应用程序」覆盖旧版（macOS 14+ · Apple Silicon）。
