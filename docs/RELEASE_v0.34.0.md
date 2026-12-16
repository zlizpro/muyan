# 幕演 Muyan v0.34.0

本地优先的 macOS 演示 App：Markdown 编辑器 + Reveal.js 实时预览 + 集成演讲者界面 + 观众窗 + PDF 演示，纯 Swift 实现，零 Node、零外部浏览器依赖，离线可用。

## 本次亮点

### 统一指令与入口
- 新增 `SlideDirectives` 统一指令模型：块级 YAML、Marp 注释指令、Reveal `.slide` 属性归一化输出 Reveal 属性
- 新增 `docs/DIRECTIVES.md` 指令总表；过渡动画 `transition` / `backgroundTransition` 统一校验 6 种值
- 速查表区分规范写法与「兼容语法（Marp）」；catalog 去重
- 统一导出中心（格式/范围/选项按 Markdown/PDF 自动适配）
- 统一搜索窗口（当前文档 / 当前演示 / 当前文件夹），旧演示库搜索保留兼容快捷键
- 分享中心（手机遥控 / 局域网分享 / 单文件 HTML / 数据包）
- 主题中心色板预览

### 演讲者与演讲体验
- HUD 备注升级为独立 `NSTextView`（草稿提交、保存/退出自动提交、Esc 返回预览、修复 IME/鼠标移出打断）
- 备注支持 Slidev 风格 `[click]` / `[click:n]` 步骤标记，HUD 与手机遥控页同步高亮
- HUD 三种布局预设：标准 / 备注优先 / 下一页优先
- 同一步出现 `data-fragment-index` 速查、斜杠和右键入口；HUD 步骤计数与下一页预览按步骤组识别
- 手机遥控支持演讲前提前开启与配对：手机显示等待状态、当前文档与「开始演讲」按钮，开始后自动进入控制界面
- 手机遥控 Clicker 模式（超大上下页 + 备注高亮 + 计时）
- 统一 `StageState` 舞台状态模型（normal/black/white/frozen/break），进入特殊状态自动收起白画布
- 设置中心补齐跨页淡入、打字机模式开关，统一走 `SettingsStore`

### 语义语法与内容增强
- 12 种 `layout:` 语义布局（cover/center/two-cols/image-right/left/quote/section/fact/statement/full/intro/end）
- 代码 fence 属性：`maxHeight` / `lineNumbers` / `src=`（仅文档目录内本地文件） / `group=` + `title=` 代码分组标签页
- 22 个内置离线 SVG 图标，支持 `:icon-name:` 内联短写
- 全局层 `globalTop` / `globalBottom`（支持 `{{page}}` / `{{total}}`）与块级 YAML frontmatter（含 `slideTop` / `slideBottom`）
- 修复内联 `<span>` 的 `zoom-in` / `grow` 等 transform 动画无效问题；右键「设为逐条出现」补全 19 种效果与「交替出现」
- Auto-Animate 分组 `auto-animate-id` 与重启 `auto-animate-restart`；背景切换 6 种值菜单补齐；Marp 嵌套分步列表

### 导出、数据与预检
- Markdown / PDF 均支持 `.muyan` 数据包（notes/ink/settings）
- 导出指定页码范围 PDF、当前页 PNG
- 预检新增图片缺少 alt、整份演示缺少演讲备注、内联 font-size < 16px 可读性提示
- PDF 演示、OCR 搜索、批注、分屏备注、Beamer 帧等原有能力保持

## 技术栈

| 组件 | 说明 |
|---|---|
| 语言 | Swift 6.0 |
| UI | AppKit + WKWebView |
| 演示引擎 | Reveal.js 4.3.1（全部本地内嵌） |
| Markdown | cmark-gfm |
| YAML | Yams |
| 公式 / 图表 / 代码 | KaTeX / Mermaid / highlight.js（本地） |
| AI 编程工具 | Hermes Agent + DeepSeek Flash |

## 安装

1. 下载 `Muyan-0.34.0-arm64.dmg`
2. 拖入 Applications
3. 首次启动 Gatekeeper 处理（ad-hoc 签名、未公证）：右键 → 打开，或执行：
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

- 文件：`Muyan-0.34.0-arm64.dmg`
- SHA-256：`81564590820fd37a83d5766b45ada3a29f406c588c334e0459724a570f6d3e45`

## 已知限制

- 仅支持 macOS 14+ Apple Silicon (arm64)
- ad-hoc 签名，未做 Apple 公证
- 在线背景 iframe 需要网络；其余功能可完全离线
- 数据包 `.muyan` 不包含源文档本身

## License

项目代码采用 MIT License（Copyright © 2026 zlizpro），内置第三方组件保留各自许可证，见 `THIRD_PARTY_NOTICES.md`。欢迎提交 Issue 与 PR，提交前请运行 `swift test`。

---

# Muyan v0.34.0 · English

A local-first macOS presentation app: Markdown editor + live Reveal.js preview + integrated presenter console + audience window + PDF presentation. Pure Swift, zero Node, zero external browser dependency, fully offline.

## Highlights

### Unified directives & entry points
- New `SlideDirectives` model normalizes block YAML, Marp comment directives and Reveal `.slide` attributes into Reveal attributes
- New `docs/DIRECTIVES.md`; `transition` / `backgroundTransition` validated against 6 values
- Canonical vs Compatibility (Marp) catalog grouping; duplicate catalog entries removed
- Unified Export Center (formats/ranges/options adapt to Markdown/PDF)
- Unified Search (current document / presentation / folder) with legacy library-search shortcut kept
- Share Center (phone remote / LAN share / standalone HTML / data package)
- Theme Center with selected-theme swatch preview

### Presenter experience
- HUD notes moved to a dedicated `NSTextView` (draft commit, save/exit commit, Esc back to preview, IME/mouse-exit interruption fixed)
- Slidev-style `[click]` / `[click:n]` note markers with synced highlighting in HUD and phone remote
- Three HUD layout presets: Standard / Notes / Next
- Same-step `data-fragment-index` entries in cheat sheet/slash/context menu; HUD step counts and next preview group by steps
- Phone remote can be enabled and paired before the talk starts: waiting state, current document and Start button, auto-unlocks on presentation start
- Phone Clicker mode (huge prev/next, note highlight, timer)
- Unified `StageState` model (normal/black/white/frozen/break); white canvas collapses on special states
- Cross-slide fade and typewriter switches added to Settings, backed by `SettingsStore`

### Semantic syntax & content
- 12 semantic `layout:` presets
- Code fence attributes: `maxHeight`, `lineNumbers`, `src=` (local files inside document folder), `group=` + `title=` tabbed code groups
- 22 bundled offline SVG icons via `:icon-name:`
- Global layers `globalTop` / `globalBottom` with `{{page}}` / `{{total}}`, plus block YAML frontmatter with `slideTop` / `slideBottom`
- Fixed transform-based fragment effects (`zoom-in`, `grow`, etc.) on inline spans; all 19 effects and Alternate (fade-in-then-out) available in the context menu
- Auto-Animate group ID/restart, 6 background transitions, nested Marp fragment lists

### Export, data & preflight
- `.muyan` data packages for both Markdown and PDF (notes/ink/settings)
- Slide-range PDF export and current-slide PNG
- Preflight hints for missing image alt, missing speaker notes and inline font-size < 16px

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

1. Download `Muyan-0.34.0-arm64.dmg`
2. Drag to Applications
3. First launch (ad-hoc signed, not notarized): right-click → Open, or:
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

- File: `Muyan-0.34.0-arm64.dmg`
- SHA-256: `81564590820fd37a83d5766b45ada3a29f406c588c334e0459724a570f6d3e45`

## Known limitations

- macOS 14+ Apple Silicon (arm64) only
- Ad-hoc signed, not notarized
- Online background iframes need network; everything else works offline

## License

Project code is MIT (Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (see `THIRD_PARTY_NOTICES.md`). Issues and PRs welcome — run `swift test` before submitting.
