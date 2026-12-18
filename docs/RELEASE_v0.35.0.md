# 幕演 Muyan v0.35.0

v0.35.0 完成幕演原生指令集 Muyan Syntax v1、零门槛排版编辑、全量布局内容迁移与兼容层收尾。

## 本次更新

- **Muyan Syntax v1 原生指令集**：文档 `muyan:` frontmatter + 页面 ```muyan 块成为唯一 canonical 语法；统一 DeckDirectives/SlideDirectives 模型、优先级合并、严格校验与诊断；Reveal 参数补齐 deck 级 `autoAnimate*`、`margin`、`minScale`、`maxScale` 等
- **零门槛编辑**：原生融窗行内工具栏（紧凑靠左、窄屏折叠「本页」菜单）；「排版」可视化表单面板（解析/回写、extra 保留）；「＋新页」先选页型再插入骨架；编辑区右键「排版本页…」；切换布局时自动迁移已有内容（18 种布局全部覆盖）；布局选择器「显示更多布局」自动滚动到更多区
- **排版护栏**：新增 SlideLayoutHealth 健康提示（溢出、要点过多、双栏失衡、缺图、缺图注、缺标题、文字过多）；状态栏 warning 提示；排版面板「整理本页」；图片 alt 自动生成 figure 图注；全屏图片 `layout: full` 真正 100% cover 铺满
- **斜杠命令全面 canonical 且本地化**：斜杠弹窗按类别分组（常用操作 / 本页动画 / 背景 / 图片 / 媒体 / 幕演指令各子类），分组标题不可选、方向键跳过；同层直接命令优先，修复「垂直子页（--）」被挤出列表；背景/全局层/图片/演示配置全部写 muyan 语法；最新参数（autoAnimate 嵌套字段、margin/minScale/maxScale 等）已补入
- **兼容层只读收尾**：Reveal `.slide` / Marp / Slidev 旧写法保留解析渲染，但退为只读兼容；适配器独立到 `Sources/Muyan/Compat/`（MarpCompat / SlidevCompat / RevealLegacyCompat）；普通补全/斜杠不再推荐旧写法，速查「兼容语法（只读）」禁插；Marp `![bg]`/分屏/fit/分步列表/`<style scoped>` 等适配器完整迁移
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

1. 下载 `Muyan-0.35.0-arm64.dmg`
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

- 文件：`Muyan-0.35.0-arm64.dmg`
- SHA-256：`9b3d3804436a50074d61ab46c492203a17f338cbc8d6f44bf9f9c394ccc2bea6`

## License

MIT License（Copyright © 2026 zlizpro）；内置第三方组件见 `THIRD_PARTY_NOTICES.md`。欢迎 Issue / PR，提交前请跑 `swift test`。

---

# Muyan v0.35.0 · English

Muyan v0.35.0 ships Muyan Syntax v1, zero-threshold slide editing, full layout-aware content migration and a cleaned-up read-only compatibility layer.

## Changes

- **Muyan Syntax v1**: deck `muyan:` frontmatter + per-slide ```muyan blocks as the only canonical syntax; unified DeckDirectives/SlideDirectives model, deterministic priority merge, strict validation and diagnostics; Reveal params extended with deck-level `autoAnimate*`, `margin`, `minScale`, `maxScale` and more
- **Zero-threshold editing**: native inline toolbar; visual Arrange composer panel; page-type picker for new slides; right-click "Arrange This Slide…"; automatic content migration when switching layouts (all 18 layouts); layout picker now scrolls to "More layouts" when expanded
- **Layout guardrails**: SlideLayoutHealth hints (overflow, too many points, unbalanced columns, missing image/caption/title, dense text); status-bar warning; "Tidy" action in composer; Markdown alt text renders as figure captions; `layout: full` now truly covers the whole slide
- **Slash commands canonical & localized**: slash popup grouped by category (Common, Slide Animation, Background, Images, Media, Muyan directives by section); non-selectable section headers skipped by arrow keys; vertical sub-slide entry surfaced near top; all background/layers/image/deck templates write canonical muyan syntax; latest autoAnimate/margin/minScale/maxScale options added
- **Read-only compatibility**: legacy Reveal `.slide` / Marp / Slidev input still parses and renders, but is no longer recommended in UI; adapters isolated under `Sources/Muyan/Compat/` (MarpCompat / SlidevCompat / RevealLegacyCompat); compatibility category in cheat sheet is read-only; Marp `![bg]`/split backgrounds/fit/fragment lists/scoped style adapters moved out of the main pipeline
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

1. Download `Muyan-0.35.0-arm64.dmg`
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

- File: `Muyan-0.35.0-arm64.dmg`
- SHA-256: `9b3d3804436a50074d61ab46c492203a17f338cbc8d6f44bf9f9c394ccc2bea6`

## License

MIT License (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (`THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
