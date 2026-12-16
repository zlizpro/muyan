# 幕演 Muyan v0.34.1

v0.34.1 是 v0.34.0 之后的界面打磨版本，重点优化了演讲者 HUD 右侧工具区的布局与视觉层次。

## 本次更新

### HUD 右侧工具区视觉优化
- **画笔 / 激光**：改为等宽等高 40pt 的统一分段控件行，间距 8pt，激活态统一高亮
- **备注区卡片化**：备注标题、布局、展开按钮与备注编辑区收进同一张圆角卡片，标题行固定 32pt；备注输入去重边框，随卡片与深浅色外观统一更新
- **布局按钮改为固定宽度下拉菜单**：`布局 ▾` 打开菜单可直选
  - 标准视图
  - 备注优先（大备注）
  - 下一页优先（大预览）
  - 展开 / 收起备注
  当前布局以勾选显示，按钮宽度不再随布局名称变化而跳动
- **底部按钮组上移**：移除 HUD 垂直布局中无限拉伸的 spacer 与底边强制约束，底部按钮组紧跟下一页预览下方（10pt 间距），不再在中间留出大块空白

### 继承 v0.34.0 的全部能力
统一 `SlideDirectives` 指令模型与 `docs/DIRECTIVES.md`、统一导出中心 / 统一搜索 / 分享中心 / 主题中心预览；HUD 独立 NSTextView 备注、`[click]` 步骤标记同步、三种布局预设、同一步片段与步骤分组；12 种 `layout:`、代码 fence 属性与分组标签页、22 个离线图标、全局层与块级 frontmatter；19 种 fragment 效果修复、Auto-Animate id/restart、背景切换 6 值；手机遥控演讲前提前连接 + Clicker 模式；Markdown/PDF `.muyan` 数据包；预检 alt / 缺备注 / 小字号提示等。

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

1. 下载 `Muyan-0.34.1-arm64.dmg`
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

- 文件：`Muyan-0.34.1-arm64.dmg`
- SHA-256：`fc587fc2f7eba18fbd9c464b41899cd02faa1213a5d656bb67ae73b411eb44e0`

## 已知限制

- 仅支持 macOS 14+ Apple Silicon (arm64)
- ad-hoc 签名，未公证
- 在线 iframe 需要网络，其余可离线

## License

MIT License（Copyright © 2026 zlizpro）；内置第三方组件见 `THIRD_PARTY_NOTICES.md`。欢迎 Issue / PR，提交前请跑 `swift test`。

---

# Muyan v0.34.1 · English

v0.34.1 is a UI polish release after v0.34.0, focused on the presenter HUD right-side tool area.

## Changes

- Equal-width 40pt segmented row for Ink / Laser (8pt gap, unified active styling)
- Notes section grouped into a rounded card: 32pt header row (Notes + Layout + Expand) with borderless editor blended into the card; follows light/dark appearance
- Layout changed to a fixed-width "Layout ▾" menu with current-layout checkmark: Standard / Notes priority / Next-slide priority / Expand-Collapse notes — no button width jitter
- Bottom action bar moved directly below the next-slide preview (10pt gap) by removing the expanding spacer and forced bottom pin; no more large empty gap
- Includes all v0.34.0 capabilities (unified directives, centers, slidev-inspired authoring, remote pre-talk pairing, Markdown/PDF data packages, preflight hints, etc.)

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

1. Download `Muyan-0.34.1-arm64.dmg`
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

- File: `Muyan-0.34.1-arm64.dmg`
- SHA-256: `fc587fc2f7eba18fbd9c464b41899cd02faa1213a5d656bb67ae73b411eb44e0`

## Known limitations

- macOS 14+ Apple Silicon (arm64) only
- Ad-hoc signed, not notarized
- Online background iframes need network; everything else works offline

## License

MIT License (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (`THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
