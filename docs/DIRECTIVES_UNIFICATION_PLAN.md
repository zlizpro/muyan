# 幕演统一指令体系开发线路与技术需求

> 状态：执行版开发文档（2026-12-17 定稿，v0.34.3 之后）
> 目标：把 Reveal、Marp、Slidev 三套写法收敛为**幕演唯一的指令模型、渲染管线与原生语法（Muyan Syntax v1）**；Reveal 继续作为唯一的运行时与底层输出目标。
> 关联：`docs/NOVICE_EDITING_PLAN.md`（零门槛编辑方案）、`docs/MUYAN_SYNTAX.md`（原生语法规范，方案定稿）、`docs/DIRECTIVES.md`（兼容写法总表）、`docs/SLIDEV_BORROW_PLAN.md`、`docs/MARP_BORROW_PLAN.md`、`docs/ROADMAP.md`

## 1. 目标与非目标

### 1.1 目标
1. **唯一真源（Single Source of Truth）**：所有页面/文档级参数只有一个内部模型 `DeckDirectives` / `SlideDirectives`，三种输入语法只是方言前端。
2. **唯一编译出口**：所有方言 → 内部模型 → Reveal 配置/属性 + 幕演扩展层（HTML/CSS/JS），不再由解析函数各自修改 `meta`。
3. **可预测的优先级与覆盖规则**：冲突时顺序固定、可解释、可输出诊断。
4. **入口一致**：斜杠菜单、速查表、插入菜单、自动补全、右键、设置、预检都由同一份指令注册表生成。
5. **不静默失效**：不支持的字段、非法值、冲突组合统一进 diagnostics/preflight。
6. **兼容旧稿**：已有 Reveal / Marp / Slidev 写法继续可用；新写法（canonical）由文档和菜单优先推荐。
7. **保持离线与安全边界**：不引入 CDN、不引入 Vue/Vite 运行时；`src=` 文件读取仍限制在文档目录内。

### 1.2 非目标
- 不做 100% 复刻 Marp/Slidev 的全部内部机制（Vue 组件、MDC 任意嵌入、Monaco/twoslash 等）。
- 不做 Slidev `dragPos` 拖拽编辑（已确认不做）。
- 不做录制 + 摄像头小窗（已确认不做）。
- 不改变默认画布、主题渲染与离线资源打包方式。
- 不把 Reveal.js 换掉；Reveal 继续负责放映运行时和核心配置。

## 1.3 不可破坏的初衷：Markdown 边写边演示

幕演首先是「Markdown 一边写、预览/演示一边更新」的原生写作工具；统一指令体系不得把它变成配置中心或画布编辑器。

硬性约束：
1. **Markdown 是唯一文档源**：指令只是页面/文档的轻量头部，不引入独立 JSON/数据库作为真源；正文始终是普通 Markdown。
2. **指令块可省略**：不写 `muyan` 块的页面就是普通 Markdown 页面，行为不变化；指令只增强、不强迫。
3. **行号稳定**：` ```muyan ` 块与文档 `muyan:` 配置在送入 cmark 前必须整块置空行，保持 `data-sourcepos` 与编辑器行号/滚动同步不漂移。
4. **边输入边解析不打断输入**：
   - 半成品/语法错误的 `muyan` 块只产生 diagnostic，并沿用上一份有效指令，不清空预览、不打断输入法、不抢焦点；
   - 解析仍走后台/防抖链路，不能在每次按键同步重渲染整份 WebView；
   - 修改指令块的当前页/片段不无故丢失：保持当前 slide/fragment 状态，预览从当前页更新。
5. **插入成本低**：斜杠/补全只插入最小可用块（例如 2–4 行），光标落在值的位置；不生成冗长 YAML 模板，不要求用户先记字段表。
6. **与演示实时联动**：演示模式/演讲者 HUD/观众窗/手机遥控读取同一份编译结果；在编辑器改动指令后，后续渲染立即反映到演示，无需保存/重启。
7. **性能预算**：普通 deck 解析/合并保持纯内存同步，单次渲染相对现有 300ms 防抖不引入可感知延迟；大文件不阻塞主线程。
8. **菜单入口不强制迁移**：旧稿继续用 `.slide`/Marp/Slidev 写法；新插入的 canonical 片段才使用 `muyan` 语法，且可在设置中切换默认插入风格（如需要）。

## 1.4 定稿决策（2026-12-17）

1. **新增幕演原生语法 `muyan`**：文档开头 `muyan:` frontmatter + 页面开头 ` ```muyan ` YAML 块，作为唯一 canonical；旧 Reveal/Marp/Slidev 写法保留为兼容输入，不新增第三种行内 shorthand。
2. **Markdown 边写边演示为硬约束**：指令块可省略、整块置空行保行号、半成品 YAML 沿用上一份有效指令、不打断输入/IME/焦点、不闪回预览。
3. **列表分步策略**：含 `muyan` 块的页面默认 `list: normal`，需要时写 `list: steps`；不含 `muyan` 的旧稿保持现有 `*` / `1)` 自动转 fragment 的兼容行为；Deck 可设 `marpListFragments: auto|always|off` 控制旧式转换。
4. **严格度**：`muyan` 原生块未知 key / 非法枚举 / 错误类型 = error；旧方言 = warning 并保留兼容行为。
5. **背景冲突**：warning + 确定性优先级 `gradient > image > color`，不阻断渲染。
6. **Slidev 兼容边界**：保留核心演示子集（click markers、17 layouts、代码 fence/魔法高亮、块 frontmatter、全局层、图标）；完整 MDC / Vue 插槽 / twoslash 不承诺。
7. **明确不做**：Slidev `dragPos` 拖拽编辑、录制 + 摄像头小窗（用户已确认不做）。
8. **入口策略**：所有菜单/斜杠/补全/速查默认生成 `muyan` canonical 写法；旧写法仅保留在「兼容语法」；`muyan` 可省略。

## 2. 目标架构

```text
输入方言层（只负责解析，不做业务合并）
  ├─ Reveal frontmatter / `.slide` 注释
  ├─ Marp frontmatter / `<!-- _key: value -->` 指令 / `![bg]` 语法
  └─ Slidev 块级 frontmatter / headmatter / 代码 fence 属性

              ↓ 解析为带来源（source）的原始条目

统一指令模型层（唯一真源）
  ├─ DeckDirectives
  ├─ SlideDirectives
  ├─ 别名归一化 + 枚举校验 + 默认值 + 优先级合并
  └─ DirectiveDiagnostic（error / warning / info）

              ↓ 编译

渲染后端层
  ├─ Reveal 核心：config / section data-* / fragment / transition / auto-animate / plugins
  └─ 幕演扩展层：gradient / 分屏背景 / layouts / code tabs / icons / global layers / autoScaling / paginate / arrowMode

              ↓

消费者
  ├─ MarkdownPipeline（预览、导出、独立 HTML）
  ├─ 编辑器菜单 / 斜杠 / 补全 / 速查表 / 右键
  ├─ Preflight / Diagnostics
  └─ HUD / 手机遥控 / 导出 PDF/PNG
```

### 2.1 关键分层职责
- **方言前端**：不决定优先级，不直接写 `Slide.meta`；只产出 `RawDirectiveEntry(key,value,source,line,scope)`。
- **指令模型/合并器**：集中处理别名、类型、枚举、默认值、覆盖规则、冲突检测。
- **编译器**：把合并结果输出成 `CompiledSlide`：
  - Reveal 原生 `meta` 属性（只输出 Reveal 支持的 `data-*` / `class` / `style`）
  - 幕演扩展产物（如 `.muyan-bg-gradient`、`.marp-bg-pane`、`.muyan-code-tabs` 等）
  - `notes`
  - `diagnostics`
- **渲染后端**：Reveal 原生能力优先；扩展层只补 Reveal 4.3.1 没有的能力。

## 3. 统一指令模型

### 3.1 Deck 级 `DeckDirectives`
| 字段 | 类型/取值 | 说明 |
|---|---|---|
| `theme` | String | 映射到 Reveal 内置主题 |
| `width` / `height` / `margin` | Number | 画布 |
| `transition` | enum 6 值 | 全局换页 |
| `transitionSpeed` | String | Reveal 配置 |
| `backgroundTransition` | enum 6 值 | 全局背景切换 |
| `slideNumber` | Bool/String | `c/t`、`true`、`false` |
| `showSlideNumber` | String | Reveal 配置 |
| `navigationMode` / `arrowMode` | String | `arrowMode` 为幕演扩展 |
| `autoSlide` / `loop` / `rtl` / `shuffle` / `mouseWheel` / `progress` / `center` | Mixed | Reveal 配置透传 |
| `autoScaling` | Bool | 幕演扩展 |
| `codeTheme` | enum | monokai / zenburn |
| `globalTop` / `globalBottom` | String | 幕演全局层（`globalLayers.top/bottom` 归一） |
| `autoAnimate*` | Mixed | Reveal 配置 |
| `marp` | Bool | 兼容标记（是否启用 Marp 方言或仅影响警告策略待定） |
| `headingDivider` | Number / `[Number]` | Marp 兼容；解析后转成 `---` 分页 |

### 3.2 Slide 级 `SlideDirectives`
| 字段 | 类型/取值 | 来源示例 |
|---|---|---|
| `layout` | enum | `layout: two-cols` / `_layout` / `.slide layout=` |
| `classNames` | String（追加合并） | `class` / `_class` / `.slide class=` |
| `color` | CSS color | `color` / `_color` / `data-color` |
| `backgroundColor` | CSS color | `backgroundColor` / `background`(color) / `data-background-color` |
| `backgroundImage` | URL | `backgroundImage` / `background`(URL) / `data-background-image` / `![bg]` |
| `backgroundGradient` | CSS gradient | `backgroundGradient` / `data-background-gradient` |
| `backgroundSize` / `Position` / `Repeat` | String | 同名 / `data-background-*` |
| `backgroundTransition` | enum 6 值 | 同名 / `data-background-transition` |
| `backgroundOpacity` / `backgroundVideo` / `backgroundIframe` | Mixed | Reveal 原生属性透传 |
| `transition` | enum 6 值 | `transition` / `_transition` / `data-transition` |
| `visibility` | `normal` / `hidden` / `uncounted` | `visibility` / `hide: true` / `data-visibility` |
| `paginate` | `true` / `false` / `skip` | `_paginate` / `paginate` / `data-paginate` |
| `autoScaling` | Bool | 同名 / `data-auto-scaling` |
| `autoAnimate` + Duration/Easing/Unmatched/Id/Restart | Mixed | 同名 / `data-auto-animate*` |
| `slideTop` / `slideBottom` | Markdown string | 块级 frontmatter（Muyan 扩展） |
| `layerTop` / `layerBottom` | 渲染结果 | 模型自动补齐，不直接由用户填 |
| `dataState` | String | `.slide data-state` 透传 |

### 3.3 Element 级（保持 Reveal 原生）
- fragment：`class="fragment ..."` + `data-fragment-index`
- Auto-Animate 元素：`data-id` / `data-auto-animate-*`
- 代码块行高亮：`data-line-numbers`
- 媒体：`<video controls ...>` / `<audio ...>` / `<iframe>`
- 不把元素级语法收进 SlideDirectives（仍由 HTML/Reveal 处理），但注册表需要记录文档入口。

## 4. 别名归一化表（必须集中定义）

| 语义 | 标准内部字段 | 兼容别名 |
|---|---|---|
| 布局 | `layout` | `_layout`, `.slide layout=`, block `layout` |
| 类名 | `classNames`（追加） | `class`, `_class`, `.slide class=` |
| 背景色 | `backgroundColor` | `background`（颜色值）, `_backgroundColor`, `data-background-color`, `data-background`（颜色） |
| 背景图 | `backgroundImage` | `background`（URL/路径）, `_backgroundImage`, `data-background-image`, `data-background`（URL）, Marp `![bg]` |
| 渐进渐变 | `backgroundGradient` | `backgroundGradient`, `data-background-gradient` |
| 换页 | `transition` | `_transition`, block `transition`, `data-transition` |
| 背景切换 | `backgroundTransition` | block `backgroundTransition`, `data-background-transition` |
| 显示页码 | `slideNumber`（Deck） / `paginate`（Slide） | Marp 全局 `paginate`, `_paginate: skip/false` |
| 可见性 | `visibility` | `hide: true` → hidden, `data-visibility`, `visibility` |
| 自动缩放 | `autoScaling` | `data-auto-scaling` |
| 自动动画 | `autoAnimate` + 子字段 | `.slide data-auto-animate*`, block `autoAnimate*` |
| 全局层 | `globalTop`/`globalBottom` | `globalLayers.top/bottom` |
| 代码 fence | 元素级属性 | `maxHeight=`/`lineNumbers`/`src=`/`group=`/`title=`/`{1-2|3}` |

别名表是**唯一**的；解析器、补全、文档、preflight、插入模板都从注册表读取，禁止在 `MarkdownPipeline` 里再写第二套 switch。

## 5. 优先级与冲突规则

### 5.1 固定优先级（高 → 低）
```text
1. 幕演显式语法（如未来 `<muyan>` / `muyan:` 配置块存在）
2. 块级 Slidev frontmatter（页首 ```yaml）
3. Reveal `.slide` 注释属性
4. Marp 单页指令（下划线 `_xxx`）
5. Marp 延续指令（非下划线 `xxx`）
6. Deck 全局配置（frontmatter / Slidev headmatter / Marp 全局 directives）
7. 幕演默认配置（defaultConfigJSON）
```

### 5.2 合并语义
- **追加**：`classNames`（去重后拼接）
- **逐字段覆盖**：背景子字段、transition、visibility、paginate、autoAnimate 子字段、color、autoScaling
- **背景约束**：`backgroundColor` 与 `backgroundImage` / `backgroundGradient` 可同时存在时必须给出 warning + 明确优先级（建议显式冲突时以 gradient/image 优先，或报错二选一；需拍板）
- **布尔解析**：valueless 属性 = true；`"false"/"0"/"no"/"off"` = false；其他非法布尔值 → diagnostic
- **非法枚举**：`transition` / `backgroundTransition` 仅允许 6 值；非法值丢弃并 warning（不再静默残留 raw 属性）

### 5.3 诊断规则
```swift
struct DirectiveDiagnostic {
    enum Severity { case error, warning, info }
    let severity: Severity
    let source: DirectiveSource   // .reveal / .marp / .slidev / .muyan
    let key: String
    let slideIndex: Int?
    let line: Int?
    let message: String
    let suggestion: String?
}
```
- 未知 key：warning（保留 raw 属性策略仅限 Reveal 扩展属性白名单外？需统一）
- 不支持组合：warning/error
- 兼容字段成功映射：info（可关闭）
- Preflight 显示 error/warning；演示不因 warning 阻断。

## 6. 技术要求（Engineering Requirements）

### R1 单一注册表
- 新增 `DirectiveRegistry`（Swift 数据表）：每个指令定义 `id / aliases / scope / valueKind / allowedValues / default / mergePolicy / revealOutput / extensionHook / slashTemplate / docKey / preflightRule`。
- 禁止在多个文件手写同一指令的 key 列表；现有 `RevealCatalog` 的条目可作为 UI 展示层，但必须引用注册表数据。
- 新增指令只改注册表 + 编译器/扩展钩子 + 文档生成。

### R2 解析/编译 API
- 统一入口：`DirectiveCompiler.compile(markdown:baseURL:settings:) -> CompiledDeck`
- `CompiledDeck` 至少包含：`DeckDirectives`、`[CompiledSlide]`、`[DirectiveDiagnostic]`。
- `MarkdownPipeline.render` 变为薄包装：调用编译器后转成现有 `MarkdownDeck`，保持现有 public API 与 `Slide` 结构兼容。
- 删除/合并重复的 `applyBlockFrontmatter` / `applyMarpDirectives` 等遗留路径（当前存在死代码/多套映射）。

### R3 渲染输出契约
- Reveal 原生只接受白名单属性（`class`, `style`, `data-background*`, `data-transition`, `data-visibility`, `data-auto-animate*`, `data-auto-scaling`, `data-state` 等）。
- 幕演扩展输出必须使用自有 class 前缀/命名空间（`muyan-*`），并附带 CSS/JS 钩子；不得伪造 Reveal 不认识的 `data-*` 期望其自动工作。
- 已知需由扩展层实现：`backgroundGradient`、Marp split/multi background、17 个 Slidev layouts、code tabs、icons、global layers、`autoScaling`、`paginate: skip`、`arrowMode`、`codeTheme`。
- 扩展层输出必须考虑样式隔离，不能覆盖 `.muyan-layer`、`.marp-bg-pane` 等既有层级（见风险项）。

### R4 解析鲁棒性
- `.slide` 属性 quote-aware 切分（逗号、引号、转义）。
- Marp directive YAML：`#hex` 颜色自动引用、未知键处理、多行 `style` 值。
- 代码 fence 属性与 HTML 代码块必须一一对应（含普通代码块、mermaid、raw HTML code block 边界）。
- notes 提取必须跳过 fenced code；页首 + 正文备注合并；`.slide`/Marp 指令注释不能当备注。
- 所有扩展输出对 HTML 做转义，URL 只允许本地文档目录内相对路径/白名单。

### R5 兼容与回归约束
- 既有 `DIRECTIVES.md` 中兼容写法必须保留。
- 修改解析器不得破坏 50+4 单测；每新增/修改一条统一规则必须补单测。
- 关键运行时路径必须补 `SD_SMOKE_*` 探针：
  - 默认配置 1280×720
  - gradient + layers 不冲突
  - code fence 混合块属性对齐
  - Marp color/style/paginate/多图尺寸
  - Slidev layout / magic line highlight
  - Auto-Animate 真实 morph（待补）
  - 背景视频 / 分屏背景真实渲染（待补）
  - standalone HTML 与 App 预览默认配置一致性
- 默认不跑全量回归；仅在哥明确要求时运行 `Scripts/regression.sh`。

### R6 入口一致性
- 斜杠菜单不再手写列表，由 `DirectiveRegistry` + `DirectiveCatalogEntry` 生成。
- 速查表 / 插入菜单 / 自动补全 / 右键 / 设置面板共享同一份枚举与本地化。
- 菜单默认插入 canonical 写法；兼容写法归入「兼容语法」并标注 `legacy`。
- 中英双语必须由 L10n 统一，不写死中文/英文。

### R7 Preflight / 诊断
- `DeckPreflight` 接入 `DirectiveDiagnostic`：
  - 非法 transition/backgroundTransition
  - 未知 layout / 未实现 frontmatter key
  - 冲突背景组合
  - 不可用属性（如 `data-background-interactive`）
  - code fence 属性配对异常（应无法再出现，但保留防御）
- Diagnostics 要能定位到 slide index / 源行号（可点击跳转可选）。

### R8 性能与线程
- 解析/合并保持纯函数、无 I/O（`src=` 读取除外，需缓存按 mtime/内容 hash）。
- 不增加 300ms 防抖渲染负担；大 deck（100+ 页）解析耗时应不显著高于现版本。
- 所有 UI 操作在主线程；解析可在后台的边界保持现状。

### R9 安全与离线
- 禁止 CDN 脚本与远程字体默认加载。
- `src=` 必须路径规范化后校验仍在文档目录内；拒绝 `..` 逃逸。
- 扩展层 JS 不 eval 用户输入；渐变/颜色/URL 输出必须转义。
- 独立 HTML 导出不引入新的外部依赖。

### R10 文档与状态管理
- 统一文档：
  - `docs/DIRECTIVES.md`：canonical 指令总表（生成/人工校对）
  - 本文件：路线 + 技术要求
  - `docs/COMPATIBILITY_MATRIX.md`（Phase 2 产出）：Reveal / Marp / Slidev 每项状态
- 每次改动同步 `docs/CHANGELOG.md`、`docs/PROGRESS.md`、`docs/ROADMAP.md`。
- 版本号冻结在 v0.34.3，直到哥明确说发布；不自动 push/tag/Release。
- 重大重构前备份到 `~/Backups/Muyan/Muyan-backup-<timestamp>/`。

## 7. 开发线路（Phases）

### Phase 0：规范冻结与安全网（本轮已完成）
- [x] `docs/MUYAN_SYNTAX.md` 定稿：deck/slide 语法、字段表、优先级、诊断、兼容映射、Markdown 边写边演示硬约束
- [x] `docs/DIRECTIVES_UNIFICATION_PLAN.md` 定稿：架构、Phase、R1–R10、决策记录
- [x] 基线：`MuyanTests` 50/50 + `MuyanCoreTests` 4/4；`SD_SMOKE_RDFIX`（RDFIX_OK: true）
- [x] 重构前备份到 `~/Backups/Muyan/Muyan-backup-<timestamp>/`（已执行）
- 验收：文档评审通过；不改代码行为。

### Phase 1：`muyan` 解析器 + 统一模型 + 注册表（下一步）
**目标**：把 `muyan` 原生写法接入，同时旧写法行为完全不变。

- [x] 新增 `MuyanDirectiveParser`：
  - [x] 解析文档 frontmatter 的 `muyan:` 命名空间（`version/theme/size/.../globalLayers/defaults/advanced`）
  - [x] 解析每个 slide 开头的 ` ```muyan ` YAML 块（嵌套 `background` / `autoAnimate` / `layers` / `notes`）
  - [x] `size` 预设（16:9/4:3/9:16/1280x720/{width,height}）换算
  - [x] 块整块置空行，保持 sourcepos/行号同步
  - [x] 半成品 YAML 失败时沿用上一份有效指令并记录 diagnostic（不打断编辑）
- [x] 补齐 `DirectiveDiagnostic` / `DirectiveSource` / `SlideDirectives` / 独立 `DeckDirectives` 类型 / `DirectiveRegistry`
- [x] 固化优先级：muyan 页面块 > Slidev yaml 块 > .slide > Marp spot > Marp carried > muyan 文档显式 > muyan.defaults > 顶层 config/Marp 全局/headmatter > defaultConfig
- [x] `muyan` 严格校验：未知 key / 错误类型 / 非法枚举 → error；背景冲突 → warning
- [x] 列表策略：含 `muyan` 块页面默认 `list: normal`；`list: steps` 显式启用；旧稿无 `muyan` 保留 auto 兼容；Deck `marpListFragments`
- [x] 旧方言适配器只产出原始条目，不直接写 `Slide.meta`（Compat/MarpCompat、SlidevCompat、RevealLegacyCompat 只读解析，主流程统一编译）
- [x] 新增单测：`testMuyanSyntaxV1`（muyan deck/slide 解析、嵌套 background/autoAnimate、优先级、严格校验、列表策略）；旧稿单测全通过
- 验收：旧单测 51/51+4/4 通过 + `SD_SMOKE_MUYANSYNTAX` MUYANSYNTAX_OK: true；golden/缓存/注册表待下一批

### Phase 2：编译出口与扩展层统一
- [x] 所有 `meta`/HTML 只由编译器输出；旧方言适配器收口到 Compat/，无重复写 meta 路径
- [x] 修复已知渲染缺陷：
  - [x] 渐变 CSS 排除 `.muyan-layer` / `.marp-bg-pane` / `.marp-header` / `.marp-footer`，不改变图层定位（GRADLAYER_OK: true）
  - [x] `.slide: data-background` 与 image/color 的冗余属性归一清理（媒体背景移除 data-background）
  - [x] `data-paginate` 跨页及全局/local true/false 状态清理（local true 时自动启用页号层，PAGINATELOCAL_OK: true）
  - [x] `style scoped` 支持 `@media` / `@supports` / `@keyframes`（递归作用域，keyframes 不加前缀）
  - [x] 背景冲突固定优先级 `gradient > image > color`
  - [x] `muyan.defaults` 与 `deck` 覆盖关系（含 defaults.list / layers）
- [x] 扩展层 CSS/JS 在 App 模板与 standalone exporter 双端同步（StandaloneHTMLExporter 直接复用 RevealJSBridge.templateHTML；paginate/autoScaling 等已同步）
- [x] 运行时探针：默认 1280×720、gradient+layers、code fence 混合、Marp color/paginate、Slidev layout/魔法高亮、Auto-Animate 真实 morph、standalone 一致性、背景视频/双分屏均已覆盖
- 验收：单测 + 定向探针通过；视觉截图核对关键组合。

### Phase 3：入口与诊断统一
- [x] Muyan 指令子菜单/补全由 `DirectiveRegistry` 生成；旧兼容 Marp 斜杠子菜单已移除；通用插入分类保留固定菜单
- [x] 新建「Muyan 指令」入口：斜杠 + 插入菜单插入最小 ` ```muyan ` 块；背景模板与文档级 `muyan:` 配置已接入；已有块通过更新/合并字段回写
- [x] 斜杠「Muyan 指令 ▸」/ 插入菜单「Muyan 指令」子菜单已由 `DirectiveRegistry` 生成；` ```muyan ` 块内补全已接入注册表（key/枚举/嵌套上下文）；速查表新增「Muyan 原生」分类；右键菜单已接入 Muyan 指令/背景（注册表驱动），设置同步已补工具提示/提示说明
- [x] `muyan` fence 语法高亮 + key/value 自动补全 + 嵌套 background 补全（补全含 autoAnimate/layers；高亮按 frontmatter 配色）
- [x] `DeckPreflight` 接入 `DirectiveDiagnostic`，定位 slide index/行号（key+slide；行号字段已保留）
- [x] 兼容语速查分类统一为「兼容语法（只读）」：筛选所有 legacy 条目（Marp/Reveal/Slidev 旧写法），只读禁插，普通分类/全部继续隐藏
- 验收：新增指令只改一处即可同步出现于所有入口；菜单默认生成 canonical，旧写法仍可用。

### Phase 4：文档、迁移与 AI 指南
- [x] `docs/DIRECTIVES.md` 改为兼容参考并指向 `MUYAN_SYNTAX.md` / `COMPATIBILITY_MATRIX.md`；不再作为推荐语法文档
- [x] 新增 `docs/COMPATIBILITY_MATRIX.md`：Reveal/Marp/Slidev 每项状态与限制
- [x] 新增 built-in `muyan-kit`《幕演原生语法》canonical 模板（旧 `reveal-kit` 兼容示例保留）
- [x] 旧稿迁移指南：`docs/MIGRATION_TO_MUYAN.md`（.slide / Marp / Slidev → muyan 对照；一键迁移暂不做）
- [x] AI authoring 指南：`docs/AGENTS.md`（muyan 语法 + 内容→功能映射 + 自检清单）
- 验收：文档与实现 key 一致；测试覆盖文档示例可渲染。

### Phase 5：验证、收尾与（按指示）发布
- [x] 补全运行时探针与回归用例（DebugProbes + swift test 93/93 + 4/4）
- [x] 更新 CHANGELOG / PROGRESS / ROADMAP / README（中英）
- [x] 按哥明确指示才跑全量回归、升版本、push/tag/Release（当前保持 v0.34.3 未推送）
- 验收：全部 DoD 满足；无未授权发布。

## 8. 兼容矩阵（当前基线快照）

| 能力 | Reveal | Marp | Slidev | 当前状态 |
|---|---|---|---|---|
| 全局 config | ✅ | 部分 | 部分 | Reveal 透传 + Marp/Slidev 别名 |
| `.slide` 属性 | ✅ | — | — | 已支持 |
| 背景色/图/渐变/视频/iframe | ✅ | ✅/部分 | ✅ | 渐变/多图尺寸已修；交互 iframe 不支持 |
| transition / backgroundTransition | ✅ | ✅ | 部分 | 6 值白名单 |
| fragment 19 效果 | ✅ | — | — | 三处入口对齐 |
| Auto-Animate | ✅ | — | — | 属性/配置支持；真实 morph 探针待补 |
| Slidev layouts | — | — | 17 种 | CSS 近似；无可视槽位/MDC |
| 代码 fence 属性 | ✅（元素） | 部分 | ✅ | 错位 bug 已修；px 限制 |
| 魔法行高亮 | — | — | ✅ | `{1-2|3}` 已支持 |
| Click Markers | — | — | ✅ | HUD/手机同步 |
| `hideInToc` / MDC / twoslash | — | — | ❌ | 未做 |
| dragPos / 录制+摄像头 | — | — | ❌ | 用户决定不做 |

## 9. 风险与对策

| 风险 | 影响 | 对策 |
|---|---|---|
| 重构改变旧稿渲染 | 用户已有 Markdown 突变 | golden 测试 + 逐字段旧/新对照 + 保留旧路径直到等价 |
| 扩展层 CSS 互相覆盖 | 渐变页/背景页/图层错位 | 统一命名空间 + 明确层级规则 + 组合探针 |
| 方言语义冲突（Slidev headmatter vs Marp carry） | 用户预期不一致 | 优先级表 + diagnostic + 迁移说明 |
| `muyan` 块半成品导致预览闪断 | 破坏边写边演示 | 沿用上一次有效编译结果 + diagnostic，不应用半成品 |
| 范围膨胀（想 100% 兼容 Slidev） | 长期无法收口 | 明确“兼容子集”边界；MDC/dragPos/录制不做或单独立项 |
| 文档与实现漂移 | 用户找不到/写了没效果 | 注册表生成文档，CI/测试检查文档 key 覆盖 |
| 版本/发布混乱 | 未授权推送 | 保持 v0.34.3 本地迭代，仅按指示发布 |

## 10. 决策记录（原开放问题已定稿）
1. **幕演原生语法**：已确认新增；采用 `muyan:` frontmatter + ` ```muyan ` slide 块两级写法，详见 `docs/MUYAN_SYNTAX.md`。
2. **`*` / `1)` 列表**：含 `muyan` 块页面默认普通列表，`list: steps` 才分步；旧稿无 `muyan` 保持自动转换兼容；Deck 级 `marpListFragments: auto|always|off` 可调。
3. **未知 key 策略**：`muyan` 原生 error；旧方言 warning。
4. **背景冲突**：warning + 固定优先级 `gradient > image > color`。
5. **Slidev MDC 兼容深度**：正式不承诺/不做；仅保证已列核心子集。
6. **Slidev dragPos / 录制+摄像头**：用户决定不做。

## 11. Definition of Done（整体完成标准）
- [x] 只有一套解析/合并/编译路径，无重复 key switch（Compat 只做只读方言解析）
- [x] `muyan` 原生语法（deck frontmatter + slide 块）可用，且为菜单默认 canonical
- [x] 三方言全部走 `DirectiveRegistry` + `DirectiveCompiler`
- [x] 指令相关 UI 入口由注册表生成且中英双语（通用插入分类保留固定菜单）
- [x] 诊断可定位非法/冲突/不支持项
- [x] 单测 + 关键运行时探针通过（93/93 + 4/4，探针见 DebugProbes）
- [x] `DIRECTIVES.md` 与实现一致，兼容矩阵明确
- [x] 无未授权的 push/tag/Release
