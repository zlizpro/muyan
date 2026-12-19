# 幕演 Muyan v0.35.1

v0.35.1 聚焦编辑器工具栏收纳、`⋯` 菜单分组和斜杠补全完善。

## 本次更新

- **小尺寸 / 分屏工具栏更实用**：命令面板、文档设置支持 icon-only 折叠；紧凑模式宽度 ≥360pt 仍保留全部入口；组间距收紧
- **「⋯」改为分组弹层**：页面操作 / 本页属性 / 文档与工具三分组；属性行右侧直接显示当前值并带 ›（可见性、页码、列表、自动动画）；删除红色置底，禁用项灰显；文档设置/命令面板仅在工具栏按钮隐藏时出现，宽屏不重复
- **斜杠补全本地化补齐**：`autoAnimate: true`、`arrowMode: split`、`codeTheme: zenburn`、方向键、代码主题、缓动、自动动画时长、背景尺寸/位置/平铺等全部支持中英切换；`DirectiveRegistry` 补全英文指令标题/说明表，英文界面不再回落中文；中文说明「frontmatter 快捷插入」改为「文档属性快捷插入」
- **修复斜杠补全弹窗残留**：编辑器关闭、失焦、最小化或应用切到后台时自动收起补全弹窗，不再遗漏在桌面
- **测试**：`swift test` 93/93 + 4/4 通过

## 技术栈

| 组件 | 说明 |
|---|---|
| 语言 | Swift 6.0 |
| UI | AppKit + WKWebView |
| 演示引擎 | Reveal.js 4.3.1（全部内嵌） |
| Markdown | cmark-gfm |
| YAML | Yams |
| 公式 / 图表 / 代码 | KaTeX / Mermaid / highlight.js（本地） |

## 安装

1. 下载 `Muyan-0.35.1-arm64.dmg`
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

- 文件：`Muyan-0.35.1-arm64.dmg`
- SHA-256：`df95d3da13d18e42911624975f07093bd52d4de519d257fbb513b26ae164957b`

## License

MIT License（Copyright © 2026 zlizpro）；内置第三方组件见 `THIRD_PARTY_NOTICES.md`。欢迎 Issue / PR，提交前请跑 `swift test`。

---

# Muyan v0.35.1 · English

Muyan v0.35.1 improves narrow editor toolbars, reorganizes the overflow menu into groups, and completes slash-completion localization.

## Changes

- **Better small / split toolbar**: Command Palette and Deck Settings collapse to icon-only buttons and remain available from 360pt in compact mode; tighter spacing
- **Grouped "⋯" popover**: Slide actions / Slide properties / Deck & tools sections; property rows show the current value with › (visibility, page numbers, list mode, auto-animate); Delete is red and placed last, disabled rows greyed out; Deck Settings / Command Palette only appear when their toolbar buttons are hidden
- **Slash completion localization**: `autoAnimate: true`, `arrowMode: split`, `codeTheme: zenburn`, arrow modes, code themes, easing, durations, background size/position/repeat all switch between Chinese and English; DirectiveRegistry now includes English directive titles/details so English UI never falls back to Chinese; Chinese detail "frontmatter 快捷插入" is now "文档属性快捷插入"
- **Fix stray completion popup**: hides when the editor window closes, resigns key, is minimized, or the app deactivates
- **Tests**: `swift test` 93/93 + 4/4 passing

## Tech stack

| Component | Notes |
|---|---|
| Language | Swift 6.0 |
| UI | AppKit + WKWebView |
| Presentation engine | Reveal.js 4.3.1 (vendored offline) |
| Markdown | cmark-gfm |
| YAML | Yams |
| Math / diagrams / code | KaTeX / Mermaid / highlight.js (local) |

## Install

1. Download `Muyan-0.35.1-arm64.dmg`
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

- File: `Muyan-0.35.1-arm64.dmg`
- SHA-256: `df95d3da13d18e42911624975f07093bd52d4de519d257fbb513b26ae164957b`

## License

MIT License (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (`THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
