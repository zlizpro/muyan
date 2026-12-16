# 幕演 Muyan v0.6.0 · 演讲控制力升级

参照 SlidePilot 的产品思路（不复制 GPL 代码），补齐演示现场最常用的控场能力。

## 新增
- **冻结观众画面（F）**：HUD「❄ 冻结画面」/ 显示菜单 / 手机遥控「❄ 冻结」；观众屏停在当前页，演讲者继续翻页与操作；解除后自动同步当前页、笔迹、白画布与幕布状态
- **休息倒计时 Break**：HUD「☕ 休息 Break」或显示菜单，可选 5/10/15/30 分钟或自定义；观众窗黑底大字倒计时（到 00:00 停住）；Space / Return / Esc 或按钮结束；与黑屏、白屏、冻结互斥
- **输入上下文保护**：在 HUD 备注框、搜索框、弹窗中输入时不再误触 B/W/L/P/F 等快捷键；Esc 先退出输入而不是结束演讲
- **演示防息屏**：演讲或观众窗显示期间通过 IOKit NoDisplaySleep 保持屏幕常亮，结束自动释放
- 手机遥控状态新增冻结与休息倒计时字段
- 文档：`docs/SLIDEPILOT_DIFF_AND_BORROW_PLAN.md` 核对与借鉴计划；修正 README 手机遥控 token 说明

## 安装
下载 `Muyan-0.6.0-arm64.dmg`，拖入「应用程序」覆盖旧版（macOS 14+ · Apple Silicon）。

## English
New presenter controls modeled after SlidePilot's product ideas (no GPL code reused): **Freeze audience (F)**, **Break countdown** (5/10/15/30/custom, Space/Return/Esc ends), **text-input-aware shortcuts**, and **display-awake assertion** while presenting.
