# 幕演 Muyan v0.34.2

v0.34.2 为侧边栏开关更新：编辑界面与演讲者界面都支持像 macOS 一样自由收起/展开侧边栏。

## 本次更新

- **编辑界面顶部栏**：新增 macOS 风格 `sidebar.left` 侧边栏开关（位于红黄绿灯右侧），收起后按钮仍保留可随时展开；状态持久化为 `muyan.sidebarVisible`（默认展开）
- **演讲者界面顶部栏**：新增同样的 `sidebar.left` 纯图标开关（44×44，与编辑器一致，不再带文字），演讲中可自由收起/展开左侧大纲栏（168pt ↔ 0），预览区自动变宽
- 演讲模式的侧边栏状态独立持久化（`muyan.presentationSidebarVisible`），退出演讲后编辑界面的侧边栏偏好保持不变
- 视图 → 页面大纲菜单增加勾选状态；PDF 演示仍保持固定侧边栏
- 包含 v0.34.1 的 HUD 右侧工具区优化（画笔/激光等宽 40pt 分段、备注卡片、布局 ▾ 下拉菜单、底部按钮紧贴下一页预览）与 v0.34.0 全部能力

## 技术栈

| 组件 | 说明 |
|---|---|
| 语言 | Swift 6.0 |
| UI | AppKit + WKWebView |
| 演示引擎 | Reveal.js 4.3.1（全部内嵌） |
| Markdown | cmark-gfm |
| YAML | Yams |
| 公式 / 图表 / 代码 | KaTeX / Mermaid / highlight.js（本地） |
| AI 编程工具 | Hermes Agent + DeepSeek Flash |

## 安装

1. 下载 `Muyan-0.34.2-arm64.dmg`
2. 拖入 Applications
3. 首次启动（ad-hoc 签名、未公证）右键 → 打开，或执行：
   ```bash
   xattr -dr com.apple.quarantine /Applications/Muyan.app
   ```

## 从源码构建

```bash
swift test
bash Scripts/build_app.sh
bash Scripts/make_dmg.sh
```

## 校验和

- 文件：`Muyan-0.34.2-arm64.dmg`
- SHA-256：`934bf31a3b4cc09d66c9107ec5d21de63fb9eed847f1d1b0eaae4dbd1c1e2baa`

## License

MIT License（Copyright © 2026 zlizpro）；内置第三方组件见 `THIRD_PARTY_NOTICES.md`。欢迎 Issue / PR，提交前请跑 `swift test`。

---

# Muyan v0.34.2 · English

v0.34.2 adds macOS-style sidebar toggles to both the editor header and the presenter top bar.

## Changes

- **Editor header**: macOS-style `sidebar.left` toggle next to the traffic lights; remains visible when the sidebar is collapsed; persisted via `muyan.sidebarVisible` (default expanded)
- **Presenter top bar**: same icon-only `sidebar.left` toggle (44×44, matching the editor, no text label); collapse/expand the presenter outline sidebar (168pt ↔ 0) live during a talk — preview grows to fill the space
- Presenter sidebar state persisted separately (`muyan.presentationSidebarVisible`); normal editor sidebar preference restored after the talk
- View → Outline menu checkmark; PDF presentations keep the fixed sidebar
- Includes v0.34.1 HUD polish and all v0.34.0 features

## Tech stack

| Component | Notes |
|---|---|
| Language | Swift 6.0 |
| UI | AppKit + WKWebView |
| Presentation engine | Reveal.js 4.3.1 (vendored offline) |
| Markdown | cmark-gfm |
| YAML | Yams |
| Math / diagrams / code | KaTeX / Mermaid / highlight.js (local) |
| AI development tools | Hermes Agent + DeepSeek Flash |

## Install

1. Download `Muyan-0.34.2-arm64.dmg`
2. Drag to Applications
3. First launch (ad-hoc signed): right-click → Open, or:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Muyan.app
   ```

## Build from source

```bash
swift test
bash Scripts/build_app.sh
bash Scripts/make_dmg.sh
```

## Checksum

- File: `Muyan-0.34.2-arm64.dmg`
- SHA-256: `934bf31a3b4cc09d66c9107ec5d21de63fb9eed847f1d1b0eaae4dbd1c1e2baa`

## License

MIT License (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (`THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
