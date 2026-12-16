# 幕演 Muyan v0.11.7

## 亮点

### 编辑器自动补全（P0 + P1 + P2）
- 新增非激活浮动候选面板 `CompletionPopup`（不抢编辑器焦点）：`↑/↓` 选择、`Enter/Tab` 插入、`Esc` 关闭，支持鼠标点击
- **P0 斜杠命令过滤**：任意光标位置输入 `/` 弹出命令列表，继续输入中文/英文关键词实时过滤（`/表` → 表格、`/图` → 图片、`/code` → 代码块、`/note` → 演讲者备注…）；接受后自动删除 `/query` 并从原位置执行
- **P1 frontmatter 自动补全**：YAML frontmatter 内输入键前缀或 `theme: ` / `transition: ` / `slideNumber: ` 自动弹出候选，不再需要手动 `⌥Esc`（仍保留 `⌥Esc`）；修复 frontmatter 最后一行行尾边界导致候选丢失的问题
- **P2 上下文补全**：``` / ~~~ 围栏行自动提示代码语言；`![](` 自动提示 `assets/` 与文档目录图片；`[…](` 提示同目录其他 `.md` 文件

### 演讲者窗口 · 可选分栏方式
- 设置中心 → 通用 → **演讲分栏**：`左右并排（编辑 | 预览）` / `上方预览 · 下方编辑`（默认左右并排，配置持久化）
- `演示 → 演讲分栏 ▸` 快捷入口，演讲中切换立即重排
- 上下分栏时：预览在上方（16:9 居中，可拖动分隔线并记住比例）、编辑器在下方；**左侧幻灯片侧边栏保留为全高左栏**，右侧 HUD 全高保留；退出演讲恢复原布局；PDF 模式不受影响

### 演讲编辑自动冻结
- 演讲期间在编辑栏修改文字会立即自动冻结观众画面（冻结期间新 deck 暂存，不推送到观众窗）
- 停止输入并自动保存完成后自动释放本次自动冻结，推送最新内容
- 手动冻结（F / 按钮）不会被自动释放

### 观众窗桌面与显示
- `观众窗 ▾ → 移动到` 选择**非当前桌面**时自动无边框全屏填满该桌面；移回当前桌面恢复 16:9 可移动窗口
- 隐藏/显示观众窗保留桌面与全屏状态（隐藏使用 `orderOut` 而非关闭）
- 备注框写完后鼠标移出即保存备注并把键盘焦点交回预览，翻页快捷键无需再点击预览

### 菜单整理
- `显示` 精简为 9 项（工作区 / 页面外观 / 重新渲染 / 编辑器窗口）
- 新增 `演示` 菜单：开始/结束演讲、演讲控制 ▸、绘图与指针 ▸、观众与遥控 ▸、PDF ▸、跨页淡入、整份自动轮播 ▸、返回上一页；非演讲状态自动禁用演讲控制，PDF 项仅 PDF 文档启用
- `文件` 新增 导出 ▸ / 导入 ▸，归并批注文件与文档数据；`编辑当前页 ⌘E` 移入 `编辑` 菜单

## 技术栈

| 模块 | 技术 |
|---|---|
| 语言 | Swift 6（`swift-tools-version: 6.0`） |
| 界面 | AppKit + WKWebView（macOS 14+，arm64） |
| 演示引擎 | Reveal.js 4.3.1（内置离线资源） |
| Markdown | swift-cmark-gfm + Yams |
| 数学/图表 | KaTeX + Mermaid（本地内置） |
| PDF | PDFKit + Vision OCR + CoreGraphics 导出 |
| 测试/CI | XCTest（22 项）+ `Scripts/regression.sh`（14 项） |
| AI 编程工具 | Hermes Agent + deepseek-flash (DeepSeek Flash) |

## 安装

1. 从 Releases 下载 `Muyan-0.11.7-arm64.dmg`
2. 打开 DMG，把 `Muyan.app` 拖入「应用程序」覆盖旧版
3. 首次启动若被 Gatekeeper 拦截：右键 → 打开，或执行
   `xattr -dr com.apple.quarantine /Applications/Muyan.app`

## 验证

- `swift test`：22/22 通过
- `bash Scripts/regression.sh`：**PASS=14 FAIL=0**（单测 + fixture + GUI 探针 + 手机遥控实时检查）
- DMG：`hdiutil verify` checksum VALID
- SHA-256：`2ca9d3d0533b95106d55cf32252a277d7ab3bce793eab831aa5f9f6e215e483f`

## 已知限制

- macOS 14+ / Apple Silicon (arm64) only；ad-hoc 签名，未公证
- PPTX 不直接支持（请先导出 PDF）
- 背景 iframe / 网页需要网络
- 手机遥控仅可信局域网、无 TLS

## License

项目代码采用 MIT License（`LICENSE`，Copyright © 2026 zlizpro）；内置第三方组件保留各自许可，见 `THIRD_PARTY_NOTICES.md`。

---

# Muyan v0.11.7 · English

## Highlights

### Editor autocomplete (P0 + P1 + P2)
- New non-activating floating completion panel (never steals editor focus): ↑/↓ select, Enter/Tab insert, Esc dismiss, mouse click supported
- **P0 slash-command filtering**: type `/` at any caret position to open suggestions and keep typing Chinese/English keywords to filter live (`/table`, `/image`, `/code`, `/note`, ...); accepting removes `/query` and runs the command at the original position
- **P1 automatic frontmatter completion**: typing keys or values (`theme: `, `transition: `, `slideNumber: `) inside YAML frontmatter opens candidates automatically, while `⌥Esc` still works; fixes the line-end boundary case on the last frontmatter line
- **P2 contextual completion**: fenced code lines (` ``` ` / `~~~ `) suggest languages; `![](` suggests local `assets/` and deck-folder images; `[…](` suggests other `.md` files in the deck folder

### Presenter split layout choice
- Settings → General → **Presenter split**: Side by side / Preview on top, editor below (default side by side, persisted)
- `Presentation → Presenter Split ▸` shortcut applies immediately during a talk
- Top/bottom layout keeps the slide outline sidebar visible as a full-height left column, preview 16:9 on top, editor below with a draggable persisted divider, and the HUD full height on the right; exiting restores the normal layout; PDF decks are unaffected

### Auto-freeze while editing during a talk
- Editing Markdown while presenting immediately freezes the audience view (new decks are stashed while frozen, never pushed live)
- After typing settles and autosave finishes, the automatic freeze is released and the latest deck is pushed
- Manual freezes (F / button) are never released automatically

### Audience window desktops & displays
- Choosing a non-current Mission Control desktop fills that desktop edge-to-edge (borderless); moving back to the current desktop restores the 16:9 window
- Hide/show preserves the assigned desktop and fullscreen state (`orderOut` instead of closing)
- Leaving the notes field with the mouse flushes the note and returns keyboard focus to the preview, so arrow-key paging works without clicking

### Menu cleanup
- View trimmed to 9 items; new Presentation menu (start/end, controls, drawing/pointer, audience/remote, PDF, crossfade, auto-advance, go back) with state-aware validation
- File now owns Export / Import groups (annotated PDFs, PNGs, annotation JSON, `.muyan` packages, stored data); Edit Current Slide moved to Edit (`⌘E`)

## Tech stack

| Area | Technology |
|---|---|
| Language | Swift 6 (`swift-tools-version: 6.0`) |
| UI | AppKit + WKWebView (macOS 14+, arm64) |
| Presentation | Reveal.js 4.3.1 (bundled offline) |
| Markdown | swift-cmark-gfm + Yams |
| Math / diagrams | KaTeX + Mermaid (local) |
| PDF | PDFKit + Vision OCR + CoreGraphics export |
| Tests / CI | XCTest (22) + `Scripts/regression.sh` (14 checks) |
| AI development tools | Hermes Agent + deepseek-flash (DeepSeek Flash) |

## Install

1. Download `Muyan-0.11.7-arm64.dmg` from Releases
2. Open the DMG and drag `Muyan.app` into Applications
3. If Gatekeeper blocks first launch: right-click → Open, or run
   `xattr -dr com.apple.quarantine /Applications/Muyan.app`

## Verification

- `swift test`: 22/22 passed
- `bash Scripts/regression.sh`: **PASS=14 FAIL=0**
- DMG checksum verified with `hdiutil verify`
- SHA-256: `2ca9d3d0533b95106d55cf32252a277d7ab3bce793eab831aa5f9f6e215e483f`

## Known limitations

- macOS 14+ / Apple Silicon (arm64) only; ad-hoc signed, not notarized
- PPTX is not imported directly (convert to PDF first)
- Background iframes / web backgrounds need network access
- Phone remote is trusted-LAN only, no TLS

## License

Project code is MIT licensed (`LICENSE`, Copyright © 2026 zlizpro); bundled third-party components keep their own licenses (see `THIRD_PARTY_NOTICES.md`).
