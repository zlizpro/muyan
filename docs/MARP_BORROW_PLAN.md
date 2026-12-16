# Marp 借鉴路线图与开发方案

> 背景：Marp（marp.app / marp-cli / marp-vscode）是“Markdown 演示生态”，强在写作语法、可迁移输出、编辑器工具链与主题生态。幕演（Muyan）强在原生 macOS 一体化编辑/演讲者 HUD/观众窗/PDF 演讲/批注/手机遥控/离线。本文只借鉴写作体验与可移植性，不替换 Reveal.js，不改架构为 Node/VS Code 插件。

## 阶段划分

### P0 · 写作语法 + 指令补全 + 诊断（✅ 已完成 v0.12.0）
1. **Marp 风格指令子集**
   - 全局（frontmatter）：`marp: true`、`theme`（`default`/`gaia`/`uncover` 映射到内置主题）、`paginate`、`header`、`footer`、`headingDivider`、`style`、`math`
   - 幻灯片局部注释：`_class`/`class`、`_backgroundColor`/`backgroundColor`、`_backgroundImage`/`backgroundImage`、`_backgroundSize`、`_backgroundPosition`、`_backgroundRepeat`、`_transition`/`transition`、`_header`/`header`、`_footer`/`footer`
   - 局部非下划线指令向后延续（Marp local directive 语义）；下划线为仅当前页（spot directive）
   - 映射到 Reveal：`class`、`data-background-color`、`data-background-image`、`data-background-*`、`data-transition`；`header`/`footer` 注入 `.marp-header`/`.marp-footer` HTML，模板提供对应样式；`style` 注入全局 CSS
   - `headingDivider` 自动在指定级别标题前分页（跳过代码围栏）
2. **指令补全**
   - frontmatter 补全键扩展：`marp`、`paginate`、`header`、`footer`、`headingDivider`、`math`、`style`，以及对应值候选
   - HTML 注释内 Marp 指令键与常用值补全（`_class: `、`_backgroundColor: `、`_transition: `、`paginate: true/false` 等），复用 `CompletionPopup`
3. **诊断**
   - frontmatter：未知主题、重复全局键、`headingDivider` 非法级别
   - 幻灯片指令：未知的下划线指令键（如 `_colour`）、非法 `transition`
   - **内容溢出检测**：渲染后在预览 WKWebView 里测量 `Reveal.getSlides()` 每页子元素是否超出 section 安全区，结果并入状态栏 `⚠` 诊断并可跳转对应页首行

验收：`swift test` 新单测 + `SD_SMOKE_MARP0`（指令解析/局部延续/headingDivider/header/footer/CSS/补全/诊断/溢出）+ 回归 `Scripts/regression.sh` 全通过。

### P1 · 版式语法与导出（✅ 完成 v0.17.0）
1. ✅ `![bg left:40%](image.png)` 背景图语法：单图/分屏/多图/vertical/cover/contain/百分比
2. ✅ 局部 `<style scoped>` 作用域支持
3. ✅ 备注 TXT、✅ 单文件 HTML、✅ PDF notes + outlines、✅ 批量导出与 CLI
4. ✅（部分）主题 `@theme` 元数据/`@import` 继承解析注入预览与单文件导出（v0.16.0）

验收：新增单测 + 导出探针 + 回归。

### P2 · 生态与高级能力（✅ 完成 v0.18.0）
1. ✅ PPTX 导出（纯 Swift ZIP/OOXML，16:9 PNG 页；备注未嵌入 PPTX notes）
2. ✅ Marp 分段列表语法 `*` / `1)` 自动转 Reveal fragments
3. ✅ 文字自动缩放（`autoScaling` 全局/局部，wrap + zoom 0.35–1）
4. ✅ 模板分享（导出当前主题 CSS 解析结果）+ CI workflow（`.github/workflows/ci.yml`）

## 兼容原则
- 现有 `.slide:` meta、Reveal HTML、frontmatter 行为保持完全兼容；Marp 指令只在识别为 Marp 注释/全局键时生效
- 未知指令不破坏渲染；诊断提示而非阻断
- 不引入 Node/网络依赖；所有映射在 Swift 内完成
- P0 改动集中在 `MarkdownPipeline.swift` / `MarkdownEditing.swift` / `MarkdownDiagnostics.swift` / `EditorWindowController.swift` / `PreviewWebView.swift` / `RevealJSBridge.swift`

## 风险
- Marp 主题与 Reveal 主题不是一一对应，`default/gaia/uncover` 为近似映射（white/beige/night），以后可内置对应 CSS
- 局部指令延续语义容易做错：必须区分 `key`（更新后续状态）与 `_key`（仅当前页）
- 溢出检测依赖布局时机，渲染后延迟检查；隐藏 fragment 不参与溢出判断
