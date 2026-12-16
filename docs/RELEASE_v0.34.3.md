# 幕演 Muyan v0.34.3

v0.34.3 修复演讲者界面顶部栏左侧背景色与整体顶部栏不一致的问题。

## 本次更新

- **演讲者顶部栏左侧背景统一**：新增 64pt 通栏顶部背景，覆盖交通灯、侧边栏开关、页码下拉按钮所在区域，使用与 `PresentationTopBar` 一致的 `windowBackgroundColor`，与右侧顶部栏完全同色
- 进入演讲显示、退出隐藏；深浅色模式切换时同步刷新
- 保留自定义侧边栏界面与全部既有功能（原生侧边栏方案 B 已撤销，不包含在本次发布中）
- 继承 v0.34.2 与之前全部能力：编辑/演讲者顶部栏纯图标 `sidebar.left` 侧边栏开关及独立状态记忆、HUD 工具区优化、统一指令与收口功能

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

1. 下载 `Muyan-0.34.3-arm64.dmg`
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

- 文件：`Muyan-0.34.3-arm64.dmg`
- SHA-256：`39db8ad9498563d8398925db2cd4b9ada3b6914aa8b7b825fee0a68deb8f30ee`

## License

MIT License（Copyright © 2026 zlizpro）；内置第三方组件见 `THIRD_PARTY_NOTICES.md`。欢迎 Issue / PR，提交前请跑 `swift test`。

---

# Muyan v0.34.3 · English

Fixes the presenter top-bar background mismatch on the left side.

## Changes

- **Unified presenter top-bar backdrop**: added a full-width 64pt backdrop behind the traffic lights, sidebar toggle and page pill, matching the presenter bar's `windowBackgroundColor`
- Shown while presenting, hidden on exit; updates with light/dark appearance
- Custom sidebar UI and all existing features preserved (native sidebar plan B reverted and not included)
- Includes all v0.34.2 and earlier features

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

1. Download `Muyan-0.34.3-arm64.dmg`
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

- File: `Muyan-0.34.3-arm64.dmg`
- SHA-256: `39db8ad9498563d8398925db2cd4b9ada3b6914aa8b7b825fee0a68deb8f30ee`

## License

MIT License (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (`THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
