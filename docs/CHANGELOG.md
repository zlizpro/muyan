# v0.35.1 · 2026-12-19

## 发布摘要
- 编辑器工具栏小尺寸优化：icon-only 折叠命令面板/文档设置，360pt 起保留全部入口，紧凑间距收紧
- 「⋯」分组弹层：页面操作 / 本页属性 / 文档与工具；属性行显示当前值，删除红色置底，禁用灰显，窄屏才补文档工具
- 斜杠补全全量中英本地化：补全缺失的 autoAnimate / arrowMode / codeTheme 等标题，DirectiveRegistry 英文表，背景尺寸/位置/平铺与时长/缓动本地化；「文档属性快捷插入」
- 修复补全弹窗残留：窗口关闭、失焦、最小化、应用切后台均自动收起
- 测试 93/93 + 4/4；发布包：Muyan-0.35.1-arm64.dmg（SHA-256 df95d3da13d18e42911624975f07093bd52d4de519d257fbb513b26ae164957b）

以下为本次发布包含的逐项改动记录：

## 2026-12-19

### 未发布 · 斜杠补全本地化补全 + 编辑器关闭时收起弹窗
- 补全标题补齐：autoAnimate: true、arrowMode: split、codeTheme: zenburn、方向键 standard/split、代码主题 monokai/zenburn、autoAnimate 时长/缓动、背景尺寸/位置/平铺等，中文/英文随系统语言切换
- DirectiveRegistry 新增英文标题/说明表（deck/slide/background/autoAnimate/layers 全部指令），英文界面补全不再回落中文；localizedValueTitle 补齐 codeTheme/size/autoAnimateDuration/Easing/Styles/backgroundSize/Position/Repeat
- 中文 detail 去英文词：frontmatter 快捷插入 → 文档属性快捷插入（键/值同步）
- 修复斜杠补全弹窗残留：windowShouldClose 先 closeCompletion，新增 windowWillClose / windowDidResignKey / windowDidMiniaturize 收起补全；CompletionPopup panel hidesOnDeactivate=true
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 工具栏「⋯」菜单改为分组弹层
- 新增 MoreActionsPopoverController：页面操作 / 本页属性 / 文档与工具 三分组，分组标题 + 分隔线，行 hover 高亮、禁用变灰、删除红色置底
- 本页属性行右侧显示当前值并带 ›：可见性、本页页码、列表显示、自动动画（点击弹出带 ✓ 的选项菜单）；演讲者备注独立行
- 文档设置/命令面板仅在对应工具栏按钮隐藏时出现在「文档与工具」分组，宽屏不重复
- 移除旧的平铺 makeMoreMenu 与 moreMenuItem 代码；moreButton 点击直接弹分组 popover
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 分屏/小尺寸编辑器工具栏显示更多按钮
- DockPillControl 新增 setIconOnly：窄宽度下命令面板/文档设置折叠为 28pt icon-only 按钮（带 tooltip + accessibility label），空间足够再恢复文字
- 响应式阈值优化：紧凑模式（<620）命令面板/文档设置显示门槛 520→360，其中 <480 用 icon-only；宽屏模式（≥620）显示门槛 800→660，其中 <800 用 icon-only；紧凑模式组间距 6→4
- 结果：分屏小编辑器也能看到 本页/新页/排版/插入/命令面板/文档设置/更多 全部入口，不再空白浪费
- swift test 93/93 + 4/4 通过；未推送

# v0.35.0 · 2026-12-18

## 发布摘要
- 幕演原生指令集 Muyan Syntax v1 落地：`muyan:` frontmatter + ```muyan 页面块；统一模型、严格校验与诊断；Reveal 参数补齐 deck 级 autoAnimate* / margin / minScale / maxScale
- 零门槛排版：行内工具栏、可视化排版面板、页型选择「＋新页」、右键「排版本页…」、18 种布局自动内容迁移
- 排版护栏：SlideLayoutHealth 健康提示、状态栏警告、整理本页、图注 figure 样式、全屏图片 layout: full 真正铺满、更多布局展开自动滚动
- 斜杠命令全面 canonical + 本地化 + 按类别分组弹窗；同层命令优先，垂直子页入口置顶可见
- 兼容层只读收尾：Reveal/Marp/Slidev 旧写法保留解析渲染，适配器隔离到 Sources/Muyan/Compat/，UI 默认只推荐 muyan；速查兼容分类只读
- 测试 93/93 + 4/4；发布包：Muyan-0.35.0-arm64.dmg（SHA-256 9b3d3804436a50074d61ab46c492203a17f338cbc8d6f44bf9f9c394ccc2bea6）

以下为本次发布包含的逐项改动记录（原未发布条目）：

## 2026-12-18

### 未发布 · 修复「显示更多布局」点击后看不到内容
- 根因：版面选择器常用版式刚好填满滚动区，点击显示更多布局后 8 个更多版式追加在 commonTotal 之下，但刷新后仍滚在顶部，看起来像没反应
- 修复：展开时把 clip view 滚动到「更多布局」区（commonTotal 附近），收起时滚回顶部；并 layoutSubtreeIfNeeded + reflectScrolledClipView
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 斜杠弹窗分组分类
- CompletionPopup 支持分组标题行（Item.isHeader / .header），表头行高 24pt、不可选中、点击忽略、上下键自动跳过
- 斜杠弹窗按类别分组显示：常用操作、本页动画、本页背景（更多）、图片排版、媒体嵌入、演示配置，以及「幕演指令 · 本页布局 / 文档配置 / 本页自动动画 / 本页背景…」等
- SlashEntry 新增 category，由菜单路径生成（同层直接命令优先，子菜单项在后）；搜索过滤结果同样带分组标题，右侧重复路径 detail 去掉保持干净
- 弹窗高度按行高混合计算，最多约 8 条项目 + 两个分组标题；修复垂直子页被挤出列表问题保持
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 垂直子页斜杠入口可见性 + 上下文斜杠清理
- 修复斜杠空查询只显示前 40 条时「垂直子页」被 Muyan 子菜单挤出的问题：slashEntries 改为同层直接命令优先、子菜单展开项排后；并把「分页」「垂直子页（-- 当前页下方）」提前到 Muyan 指令块之后
- 确认 `--` 垂直子页功能兼容：MarkdownPipeline 拆分 vertical slide，已有 testVerticalSlideSnippet 验证
- 清理 contextualSlash 残留旧 Marp 提示：frontmatter 快捷插入去掉 marp/math/headingDivider，加入 autoAnimate/arrowMode/codeTheme；移除 HTML 注释内 Marp 指令补全；新增 autoAnimateDuration/Easing 值补全
- 测试更新并通过 93/93 + 4/4；未推送

## 2026-12-18

### 未发布 · 斜杠命令全部 canonical 化
- 斜杠菜单「背景（高级兼容）」改为「本页背景（更多）」：视频/iframe/背景切换/透明度/尺寸/位置/平铺全部写入 canonical `background:` 嵌套字段（新增 insertOrUpdateMuyanBackgroundField）
- 全局层子菜单改为写入 canonical `muyan.globalLayers.top/bottom`（新增 insertOrUpdateMuyanGlobalLayer），块级入口改为插入 muyan 指令块
- 图片排版斜杠模板全部改 canonical：Markdown 图片/alt 图注、`::: col` 并排/网格、`layout: full` 铺满；移除重复「图片 + 图注」菜单项
- RevealCatalog 配置类模板改为 `muyan:` 包裹（config/config-advanced/config-arrow-mode/config-code-theme/config-aspect-4x3/config-aspect-portrait/config-parallax/config-misc）
- data-state 入口改为 canonical `class`；检查所有 slashRevealById 引用不再包含 `.slide data-*`/flex/raw pre 旧模板
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 斜杠命令补齐最新参数
- Muyan「文档配置」斜杠菜单新增：autoAnimate、autoAnimateDuration、autoAnimateEasing、autoAnimateUnmatched、autoAnimateStyles、margin、minScale、maxScale（均本地化双语）
- Muyan「本页自动动画」斜杠菜单扩展为 canonical `autoAnimate` 嵌套字段：开启/关闭、duration（0.4/0.6/0.8/1）、easing（ease/linear/ease-out/ease-in-out）、unmatched、id、restart；新增 insertOrUpdateMuyanAutoAnimate 编辑嵌套块
- 动画菜单中的 auto-animate 快捷项从旧 `<!-- .slide: data-auto-animate* -->` 改为写入 canonical muyan 块
- 审计确认可见斜杠菜单标题/详情全部走 L10n；语义搜索别名仍保留内部关键词表
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 统一指令计划收尾与文档合并
- DIRECTIVES_UNIFICATION_PLAN 所有 `[~]`/`[ ]` 收口为已完成：兼容适配器只读解析、standalone 复用 RevealJSBridge 模板、Muyan 入口、legacy 只读分组、muyan-kit、探针回归、验收清单
- 速查表兼容分类统一改名为「兼容语法（只读）」（原「兼容语法（Marp）」），分类筛选覆盖全部 legacy 条目（Marp / Reveal / Slidev 旧写法）
- `docs/COMPATIBILITY.md` 合并进 `COMPATIBILITY_MATRIX.md` 并删除短文件；DIRECTIVES.md / README 中英引用同步更新
- 测试 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 兼容层收尾：updateSlideMeta 迁移
- `.slide: data-*` 合并编辑逻辑迁入 Compat/RevealLegacyCompat.swift；MarkdownPipeline.updateSlideMeta 保留为一行公共 API 包装
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 兼容层收尾：scoped style 迁移
- 将 Marp/Slidev 的 `<style scoped>` 提取、作用域 CSS 重写（scopeCSS/scopeRuleList/scopeSelectors）迁入 Compat/MarpCompat.swift
- MarkdownPipeline 继续收缩，主流程只保留 canonical 管线
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 兼容层 Phase 2 继续：Marp 渲染适配器迁移
- 将 Marp 指令状态延续（updateDirectiveState）、内联指令提取、fit 标题转换、分步列表转换（FragmentListNode/transformFragmentLists）、`![bg]` 背景解析与分屏/多图背景应用全部移入 Compat/MarpCompat.swift
- MarkdownPipeline 通过 MarpCompat 调用，行数从约 2240 降到约 1934；解析与渲染行为保持不变
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 兼容层 Phase 2 代码隔离
- 新增 Sources/Muyan/Compat/：
  - MarpCompat.swift（Marp 指令注释/headingDivider/主题与过渡常量）
  - SlidevCompat.swift（Slidev 块级 frontmatter）
  - RevealLegacyCompat.swift（`.slide: data-*` 解析）
- MarkdownPipeline / MarkdownDiagnostics 改为调用 Compat 适配器；解析行为不变
- MarkdownEditing 移除与 DirectiveRegistry 重复的 canonical 标签映射（导航/速度/滚轮/循环/进度/autoAnimate/codeTheme/width/height/arrowMode 等），改由注册表带来源标签生成
- 修复速查表兼容分类过滤：兼容分类统一显示 legacy 条目（含 slide-transition），普通分类和「全部」继续隐藏
- swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 兼容层 Phase 1 净化
- 普通 frontmatter 补全移除 Marp 旧字段：`marp:`、`header:`、`footer:`、`headingDivider:`、`math:`、`style:`；旧值池同步移除
- 斜杠菜单移除「兼容语法（旧写法）」整组插入入口；移除「左文右图 img-side」和「原生 pre code-lines」两个已由 canonical 覆盖的条目
- 速查表兼容条目改为只读参考：选中 `legacy` 条目时插入按钮禁用并显示「只读参考」；`insertSelected` 对 legacy 条目 no-op + beep
- RevealCatalog 删除 legacy `img-side`（手写 flex）与 `code-lines`（raw pre）条目
- 新增 docs/COMPATIBILITY_MATRIX.md；DIRECTIVES.md 改标为兼容参考，不再称推荐块级 YAML
- 旧方言解析/渲染保持不变；测试新增 frontmatter 隐藏断言与 legacy 只读目录断言；swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 图片图注样式 / 两栏结构收尾（排版规范）
- Markdown 独立图片带 alt 文本时渲染为 `<figure class="muyan-figure"><img …><figcaption>alt</figcaption></figure>`；无 alt 保持原样
- 统一图注样式：圆角 10px、柔和阴影、图注 .55em/70% 透明度；image-right/left 下 figure 浮动占 45%，图片不再双浮动
- layout-full 支持 figure 包装后的图片继续 100% 铺满，图注隐藏
- 两栏版式内容含 `.muyan-cols` 网格时，CSS `column-count:auto`，避免 column-count 与 grid 叠加
- 排版健康提示新增：图片已有路径但缺图注时提示补充说明
- 新增测试覆盖 figure 渲染、无 alt 不包装、CSS 选择器与图注提示；swift test 93/93 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 文档清账（NOVICE / ROADMAP）
- 标记 Preflight 修复按钮为已完成（代码与测试已存在；未闭合 YAML 仍只诊断）
- 修正 NOVICE_EDITING_PLAN 中简洁视图折叠开关默认值描述（默认关闭）
- ROADMAP 清掉 3 个过期未勾选项：插入模板页（页型新建）、演示者计时目标、批量导出/CLI
- 仅文档更新，未改代码；未推送

## 2026-12-18

### 未发布 · 排版护栏与「整理本页」（P1）
- 新增 SlideLayoutHealth：检查内容溢出、要点 >5 条、双栏左右不平衡、图文版式缺图片、金句页缺引用、缺标题、文字偏多等问题
- 排版面板顶部显示健康提示（warning 橙色 / info 次级）；底部新增「整理本页」按钮：去空白、去空要点、清理行尾空白、压缩连续空行、规范化字段，不删除内容
- 编辑器状态栏当前页有 warning 级排版问题时追加「排版提示：…」；排版面板打开时传入当前页溢出状态
- 新增测试覆盖健康提示与整理逻辑；swift test 92/92 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · Reveal 参数收尾（autoAnimate 默认值 / 来源标注 / 默认差异速查）
- 新增 deck 级一等参数：`autoAnimate`、`autoAnimateEasing`、`autoAnimateDuration`、`autoAnimateUnmatched`、`autoAnimateStyles`（含类型/列表校验，写入 Reveal config）
- 补全/速查增加来源标签：DirectiveDef 新增 origin（Reveal 原生 / 幕演扩展），`friendlyCompletionTitle` 为参数追加「Reveal 原生」或「幕演扩展」标签
- 速查表新增「默认差异」分类：画布 1280×720/margin 0.06、backgroundTransition none、控制条由幕演接管、showHiddenSlides 强制 true、参数来源标签说明（均对照 Reveal 4.3.1 默认值）
- 测试新增 deck autoAnimate 配置解析、来源标签、默认差异条目断言；swift test 91/91 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 全屏图片布局真正铺满页面
- `layout: full` 补充 CSS：当幻灯片只有一张图片时，图片 `width/height:100%`、`max-*: none`、`object-fit: cover`、去掉边框/圆角/外边距，真正铺满整页；`layout-full` 增加 overflow hidden
- 全屏图片版式可在布局选择器「更多布局 → 全屏图片」或「排版」面板的图片字段使用；需要不裁剪地完整显示整张图可用 background.image + size: contain
- swift test 90/90 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 全布局统一支持排版面板 / 内容迁移 / 右键排版
- 补强迁移逻辑：支持所有 18 种布局之间互转；旧内容里的图片/iframe 若在旧版式里落在 extra 中也能被提取到新版式字段；封面/章节/数据等无要点版式会把原要点汇总进说明，引用页等缺少标题/要点时也能进入新字段
- 修复 parseChunk 遇到 ::: 行可能原地循环的隐患；引用/全屏/iframe 版式解析时保留标题与要点不丢失
- 新增全布局回归测试：18 套骨架解析回表单字段、任一版式切换到全部 18 种目标版式时标题/要点/图片/段落不丢失
- swift test 全部通过；未推送

## 2026-12-18

### 未发布 · 选布局迁移现有内容 + 右键「排版本页」
- 选择新版式时若当前页已有内容：把标题/要点/图片/引用等迁移到新版式表单字段（要点自动左右分配），无法映射的内容保留到「其他内容」，应用迁移到页面后自动打开「本页排版」面板供修改
- 布局未变时直接打开排版面板；空白/占位页仍自动插入骨架
- 编辑器右键菜单新增顶层「排版本页…」：无布局页面先弹缩略图选版式再迁移/打开排版面板；已有布局页面直接打开排版面板；按右键点击位置确定所在页面
- 新增 SlideComposer.migrate 及引用/图片/完整版式解析保留标题与要点等防丢失修复
- 测试：新增迁移测试，swift test 89/89 + 4/4 通过；探针 MIGRATE ok=true composer=true、RC_DEFAULT arrange=true composer=false；未推送

## 2026-12-18

### 未发布 · 排版面板与页型新建（傻瓜化排版 MVP）
- 工具栏新增「排版」按钮，打开「本页排版」表单面板：按当前版式显示输入框（标题、要点列表、左/右栏标题与要点、引用/出处、图片路径/说明、URL 等）；要点支持行内添加/删除；图片支持拖动选择并自动复制到 assets/
- 新增 SlideComposer 解析/序列化：把当前页 Markdown 解析为表单字段，应用时写回 canonical Markdown（muyan layout + ::: col），无法识别的内容保存在「其他内容」中不丢失
- 「＋新页」改为先选页型（复用 LayoutPicker 缩略图卡片，标题「新建页面」），选择后插入带 layout 与可编辑骨架的新页
- 响应式阈值更新适配新按钮：紧凑折叠 <620、紧凑显示命令/文档设置 ≥520、宽屏显示 ≥800；插入按钮始终保留
- 测试覆盖 18 种版式表单字段、双栏解析/序列化、额外 Markdown 保留、引用/图片字段；swift test 88/88 + 4/4 通过；面板冒烟探针 COMPOSER: open views=5；未推送

## 2026-12-18

### 未发布 · 双栏/多栏原生语法 `::: col`
- 新增 Markdown 分栏容器语法：每个 `::: col ... :::` 是一栏，相邻多个块自动合并为 `.muyan-cols` 网格（2 栏/3 栏/更多等宽），栏内继续写普通 Markdown，支持代码块不被误解析
- 两套双栏布局骨架（two-cols / two-cols-header）从裸 HTML 改为 `::: col` 写法；`RevealCatalog` 的「两栏布局 / 三栏布局」速查片段同步更新，不再标 legacy
- 解析器生成 `<div class="muyan-cols" style="grid-template-columns: repeat(N, minmax(0,1fr))"><div class="muyan-col">…</div></div>`；文档补充 `docs/MUYAN_SYNTAX.md` 分栏写法
- 测试覆盖两栏渲染（含栏内加粗/列表）、三栏、栏内代码块保留；swift test 87/87 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 紧凑工具栏「本页」菜单的布局项也打开缩略图选择器
- 窄列/分屏下工具栏显示「本页 ▾」时，原「布局」二级文字菜单改为单一入口「布局：当前布局…」，点击后打开同一套 LayoutPicker 缩略图卡片选择器（锚定「本页」按钮）
- 背景/转场子菜单标题同步显示当前值；布局选择后仍走空白页自动骨架逻辑
- swift build release 通过；未推送

## 2026-12-18

### 未发布 · 可视化布局选择器与新手页面骨架（P0 1–3）
- 新增 `SlideLayoutRecipes`：为全部 18 种布局建立配方（中文/英文名、用途说明、默认占位标题、可编辑 Markdown 骨架），其中 10 个常用布局默认展示，其余 8 个收进「更多布局」
- 工具栏「布局」浮层改为缩略图卡片选择器：3 列网格、矢量示意图、当前布局高亮勾选、底部「显示更多布局」折叠展开
- 选择布局时：空白页或仅有一个占位标题的新页会自动插入可编辑骨架（保留原标题并替换为对应版式）；已有正文内容的页面只切换布局，不覆盖内容
- 双栏骨架使用 `.muyan-cols` / `.muyan-col` 网格容器，并补充 CSS（标题/双栏布局下横跨 column-count）
- 新增测试：18 布局配方覆盖、常用数=10、双栏骨架渲染、空页可替换/已有内容不替换判定；swift test 87/87 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · muyan 语法收敛、Reveal 参数补全与 advanced 校验
- 语法收敛：`muyan:` 块支持 `width` / `height`（与 size 并存时以 width/height 为准并警告）；顶层 frontmatter 与 muyan 块重复设置同一 key 时给出 warning，明确 muyan 块优先
- 补全 Reveal 常用 deck 参数：`margin`、`minScale`、`maxScale`、`viewDistance`、`mobileViewDistance`、`autoPlayMedia`、`preloadIframes`、视差背景整组（`parallaxBackground*`）、PDF 相关（`pdfMaxPagesPerSlide`、`pdfSeparateFragments`、`pdfPageHeightOffset`），带类型/范围诊断与自动补全
- `advanced` 透传增加 Reveal 4.3.1 配置白名单校验：未知 key、错误类型、无效枚举、JS 函数项、受幕演管理的 plugins/dependencies、与显式 muyan 字段冲突均给 warning；合法透传不变；补齐 center/mouseWheel/overview/pdfSeparateFragments 四个白名单漏项并加全量回归测试
- 新增测试：muyan 新参数解析、advanced 合法/非法校验、混合 frontmatter 冲突警告；swift test 86/86 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 新手模板 frontmatter 简化为 Reveal 风格
- 四套新手模板去掉 `muyan:` 包装、`version: 1` 和 `size: "16:9"`，改为与其他模板一致的简单 frontmatter：`theme` / `transition` / `slideNumber`
- 「幕演原生语法」模板同步去掉冗余的 `size: "16:9"`（保留 `muyan` 块用于展示高级语法）
- 说明：Reveal 默认画布已是 1280×720（16:9），`size` 只改变逻辑画布宽高/比例；Reveal 会自动把画布等比缩放适配窗口，无需用 `size` 触发缩放
- 新增测试断言新手模板不含 `muyan:` 包装与 `size:`；swift test 85/85 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 修复新建演示封面背景被硬编码为蓝色渐变
- 根因：四套新手模板（工作汇报/教学课件/分享演讲/产品介绍）的封面页在 `muyan` 块中硬编码了 `background.gradient: linear-gradient(135deg, #0f172a, #1e3a8a)`，覆盖了所选主题（如 beige 仍显示深蓝封面）
- 同时移除「幕演原生语法」模板封面的同类硬编码渐变（保留中间专用于演示背景语法的渐变页）
- 现在新建演示第一页跟随所选主题与浅色/深色配色；新增回归测试覆盖 4 套 novice 模板封面无硬编码渐变
- 探针/测试：swift test 85/85 + 4/4 通过；未推送

## 2026-12-18

### 未发布 · 窄宽度工具栏折叠为「本页」菜单
- 编辑器列 <560pt 时，布局/背景/转场三个字段折叠为单个「本页 ▾」按钮，点开是 NSMenu：布局、背景、转场三个子菜单（带当前值勾选）
- 三个字段增加 hover tooltip：布局：xxx / 背景：xxx / 转场：xxx；「本页」按钮 tooltip 说明包含三项
- 窄宽度下不再隐藏「插入」；命令面板/文档设置仍在宽屏显示，窄屏下仅在 ⋯ 菜单底部动态补充入口（宽屏不重复）
- 响应式阈值：<560 折叠本页；紧凑状态 ≥500 显示命令面板/文档设置，非紧凑 ≥760 显示
- 探针 C2_SPLIT: barW=340 stack=12,230 page:12,64 new:89,61 insert:152,48 more:214,28，无压缩；C2_EDIT: barW=1043 stack=12,673 全控件；未推送

## 2026-12-18

### 未发布 · 编辑模式工具栏控件紧凑靠左排列
- 取消三组等间距分布与大段留白；所有控件改为一个连续的工具条簇，靠编辑器列左侧排列
- 组间改用 1px 竖线分隔：布局/背景/转场 ｜ 新页/插入 ｜ 命令面板/文档设置/⋯
- 探针 PACK_WIDE: barW=1323 控件簇从 x=12 连续排到 x=685，无空洞、无截断；未推送

## 2026-12-18

### 未发布 · 工具栏内容清理与菜单状态完善
- 清理重复入口：⋯ 菜单移除「文档设置…」「命令…」「设为封面/章节/结束页」；插入菜单移除「新的一页」；插入按钮去掉加号图标，避免与「＋ 新页」混淆
- 命名统一：「换页」→「转场」，「跟随全局」→「跟随文档」，「命令」→「命令面板」，「默认」→「默认布局」，「编辑演讲者备注…」→「演讲者备注…」
- ⋯ 菜单显示当前状态：可见性/本页页码/列表显示/自动动画的父项标题带当前值，子菜单打勾；删除项独立分组、红色 destructive、只剩一页时禁用；上移/下移在首尾页禁用；菜单条目去掉重复「本页」措辞
- ⋯ 按钮增加橙色角标，当前页存在隐藏/页码/逐条列表/自动动画等特殊设置时提示
- 响应式阈值随文字宽度调整（宽屏工具 ≥760、窄列收起标签 <500、隐藏插入 <430）；探针验证菜单状态和勾选正确，未推送

## 2026-12-17

### 未发布 · 全屏编辑时工具栏内容居中限宽、三组均衡分布
- 修复全屏/超宽编辑窗口下工具栏左右两组被拉到两端、中间大段空白（看起来像缺项/显示不完整）
- 工具栏内容改为三组：本页设置 / 新页+插入 / 命令+文档设置+⋯，使用 `distribution = .equalSpacing` 等间距分布
- 内容区最大宽度 900pt 并居中，背景行仍横跨整个编辑器列；窄屏回退为铺满可用宽度
- 探针 FULLBAR: win=1560 barW=1323 stackW=900 三组间隙各 143pt，全部控件可见；未推送

## 2026-12-17

### 未发布 · 工具栏改为原生融窗行内工具栏
- 去掉悬浮玻璃胶囊（NSVisualEffectView、圆角、投影、tint 层）；改为 38pt 高的原生编辑器顶部行，背景与窗口 chrome 同色并带 1px 底部分隔线（浅色 #F2F2F5 / 深色 #24252A）
- 控件改为单行 12pt：图标/色块 + 11pt 灰色标签 + 12pt 当前值 + 箭头，高 28pt、圆角 6pt；hover 才出现浅底
- 「＋ 新页」改为平铺蓝色 #3F7FE8 小圆角按钮（无渐变/高光/投影）；插入、命令、文档设置、⋯ 统一单行文字按钮
- 宽度铺满编辑器列（不再 max 620 居中）；窄列 (<390) 隐藏插入并收起字段标签；宽列 (≥600) 显示命令/文档设置
- 编辑器 scrollView 顶端上移到工具栏下方 38pt；探针 INLINE_EDIT: win=1280 dock=236,682,1043,38 scroll=236,23,1043,659 insetH=14；未推送

## 2026-12-17

### 未发布 · 恢复显示文件头部 frontmatter 声明
- 现象：打开带 YAML frontmatter 的文件时，第 1–5 行 `--- / theme / transition / slideNumber / ---` 声明及第 6 行空行看着“消失”，只剩第 7 行备注
- 根因不是工具栏删除内容，而是 `foldDirectiveBlocks` 之前默认返回 `true`（简洁视图折叠），打开文档时又把光标放到 `foldedContentStartOffset()`，前 6 行被隐藏
- 修复：`SettingsStore.foldDirectiveBlocks` 默认值改为 `false`，与「可开关、默认关」的原决策一致；用户仍可在 显示 → 折叠设置块 或 设置 → 编辑 中手动开启
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 去掉重复文件栏，把浮动 Dock 移到编辑器顶部行
- 红色框内信息重复：顶部窗口 header 已有文件名/路径，编辑器 frontBar 又显示一次「📄 文件名 / Markdown + 已保存」；底部状态栏也已有保存状态
- 移除编辑器 frontBar（不再加入左栏布局），文件信息只保留在窗口 header 一处，保存状态只保留在底部状态栏
- 编辑器正文上移：scrollView top 改为 left.top + 50pt，Dock 放进这 50pt 顶部行（距顶 6pt、高 42pt），不再浮在正文上方，删除 46pt textContainerInset 预留（恢复 14pt）
- Dock 继续手动 frame 布局（宽 min(列宽-16, 620)、居中），不会影响分栏/窗口拉伸；预览模式隐藏且不占布局
- 探针 TOP_EDIT: win=1280 dock=447,672,620,42 scroll=236,23,1043,647 insetH=14；未推送

## 2026-12-17

### 未发布 · 修复浮动 Dock 引起的 NSSplitView 布局连锁问题
- 根因：Dock 原先用 Auto Layout 约束引用 `scrollView` 宽度/位置，在 NSSplitView 内形成反馈，会限制/改变左栏宽度，导致切换编辑时窗口被缩到 873pt、关闭侧边栏后编辑器不能向右拉伸、预览模式左栏出现空白
- 修复：Dock 不再使用任何 Auto Layout 约束；改为手动 frame 布局 `layoutEditorDock()`，以 `scrollView.frame` 计算宽度 `min(max(120, scroll.width - 16), 620)` 并居中/贴顶
- 通过 `scrollView` frame 变化通知 + `splitViewDidResizeSubviews` + 模式/侧栏切换时重排；预览/PDF/演讲模式隐藏 Dock 且不参与布局
- 探针验证：split→edit 窗口保持 1280px，toggleOutline 后仍 1280px，inset=(12,60)；85/85+4/4 通过；未推送

## 2026-12-17

### 未发布 · 修复预览模式仍显示编辑器浮动 Dock
- `setEditorMode` / `setPreviewOutlineSidebar` 现在同步刷新 Dock：预览模式隐藏并**停用 Dock 约束**（仅隐藏仍会因约束撑大左栏），切回编辑/分屏重新启用
- 预览模式下 Dock 约束不再撑宽左栏；编辑器 inset 恢复 14pt
- 本地 App 已重装；探针验证 preview 模式 inset=(12,14)、split 左栏恢复窄栏；未推送

## 2026-12-17

### 未发布 · 编辑器浮动 Dock 宽度与分组修正
- Dock 宽度改为自适应 + 上限：`min(编辑器列宽 - 16, 620)`，超出上限后居中，不再无限拉宽
- 改为两段式分组（左：本页设置；右：新页/插入/命令/文档设置/⋯）+ 单个弹性间隔，去掉中间大空洞
- 本页三项 spacing 从 1 提到 4；工具显示阈值 600→560，窄列隐藏插入阈值 405→415
- 浅色玻璃 tint 提高不透明度（0.94/0.91），压住底下透出的竖线；「跟随主题」色块改为空心环
- 本地 App 已重装；探针 SLIDECARD_OK/DECKSETTINGS_OK；未推送

## 2026-12-17

### 未发布 · 编辑器浮动 Dock 宽度自适应
- Dock 不再固定内容宽度居中：改为跟随编辑器列宽度铺开（左右各留 8pt），内部「本页设置 | 新页/插入 | 工具」分组用弹性间距分布
- 宽编辑器列自动展开更多入口：宽度 ≥ 600pt 时在右侧显示「命令」「文档设置」按钮（不再只藏在 ⋯ 里）；窄列隐藏「插入」保持紧凑；⋯ 始终保留全部低频能力
- 本地 App 已重装；探针 SLIDECARD_OK/DECKSETTINGS_OK；未推送

## 2026-12-17

### 未发布 · 本页设置工具栏重构为编辑器浮动 Dock
- 去掉通栏 38pt 浅灰工具栏；splitView 直接顶到 header 下方
- 新增悬浮玻璃 Dock（新增 `NSVisualEffectView` + 动态 tint + 1px 高光描边/双层阴影）固定在文字编辑器列顶部居中，只占编辑器宽度，不覆盖侧栏/预览
- 控件：布局/背景/换页 改为两行微排版自定义控件（图标+小标题+当前值，背景带真实色块）；新页为蓝色渐变主按钮；插入/更多收在胶囊内
- 布局/背景/换页改为 NSPopover 自定义选项浮层；可见性/页码/列表/自动动画/备注/文档设置/命令收进 ⋯ 菜单
- 编辑器顶部内容 inset 预留 46pt 安全区，Dock 不压正文；预览/PDF/演讲模式自动隐藏并恢复 inset
- 外观跟随 `effectiveAppearance` 动态切换（浅色=白玻璃+深字，深色=深玻璃+浅字；tint/描边/阴影/控件 hover 同步）
- 探针 SLIDECARD_OK/DECKSETTINGS_OK 通过；单测 85/85+4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 新建演示窗口体验优化
- 去掉标题区多余空白：副标题改为单行 label，窗口收紧为 1000×580，header 与分隔线贴合
- 实时预览真实化：按当前模板生成 Markdown + 用「演示标题」替换封面 `#` 标题 + 当前主题/换页渲染；输入标题时 120ms 防抖刷新预览
- 默认选中「工作汇报」卡片；「更多模板」下拉只显示模板名；新增「当前模板：标题 · 说明」摘要行；初始焦点移到「演示标题」；底部提示改为「创建后所有选项仍可修改。」
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 新建演示窗口重做（方案 B）
- 按确认的方案 B 重写 `NewDeckSheet`：1000×600 两栏分组 + Auto Layout，不再用固定 frame 拼装
  - 左栏三步：① 4 个高频模板卡片（工作汇报/教学课件/分享演讲/产品介绍，两行标题+说明完整显示，选中蓝边）+「更多模板」下拉（幕演原生语法/Reveal 功能总览/空白等）；② 主题与换页动画并排下拉（14 个主题收进下拉，不再铺卡片）；③ 演示标题与文件名并排输入
  - 右栏：400×225 固定 16:9 大预览 + 当前主题/换页摘要 + 说明文字
  - 底部统一 tip + 取消/创建按钮
- 设计草图：docs/mockups/new_deck_sheet_v2.html；探针 NEWDECK_SELECT=NOW 4:novice-talk、单测 85/85+4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 简洁视图默认开启
- `muyan.foldDirectiveBlocks` 未设置时默认 true：frontmatter / muyan 块默认折叠，需要源码时可在「显示 → 折叠设置块」或设置→编辑关闭
- 打开文档时若折叠开启，光标自动落在 frontmatter/muyan 块之后的第一个正文行，避免一进来就展开设置块；首启引导补充切换提示
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 一键换风格预设
- 新增 `StylePresets`（深海夜/极简白/暖纸/青绿/暗金）：一键更新 frontmatter 主题与全局换页，并替换 `muyan` 块 gradient、`backgroundGradient`、`data-background-gradient` 等渐变强调色；正文不动
- 文档设置卡片新增「一键换风格」下拉；单测 `testStylePresetApplyUpdatesThemeAndGradients`；85/85 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 合并 3 个子 Agent 成果
- 文档设置卡片：顶部「文档设置…」弹出紧凑卡片（主题/画幅/全局换页/页码/自动播放，支持「更多设置…」进完整设置）；写回 frontmatter 并重渲染；探针 `DECKSETTINGS_OK: true`
- 选区工具条新增「两栏」「两栏+标题」布局按钮；侧栏行↔预览/光标双向联动修复；探针 `SELBAR_OK: true`、`THUMB_OK: row=true click=true`
- Preflight 纯函数 `PreflightRepair.fixInvalidEnums` 接入一键修复（移除 muyan frontmatter/块内非法枚举/布尔行）；新增 10 个单测
- 单测 84/84 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 修复新建演示版面混乱（Muyan 指令集审查）
- 渐变背景改由 Reveal 的真实 slide-background 绘制（通过 `Reveal.getSlideBackground` 复制背景图），不再用 section 内绝对定位 div（其高度仅为内容高度且会撑大 scrollHeight，导致版面居中偏移、渐变成为中间条带）；DOM 里仍保留 `.muyan-bg-gradient` 供兼容/预检读取
- `layout: center` 下的 `ul/ol` 改为 `display: table` 居中对齐，避免有序列表编号贴左/文字居中错位
- `list: steps` 改写：原实现只识别 `*` 和 `1)`，`-`、`+`、`1.` 列表静默不生效；现统一支持并保留有序/无序类型
- `layout: default` 不再生成无意义的 `layout-default` class（清空布局）
- `muyan-layer-top/bottom` 增加上下内边距预留，避免 globalLayers 与正文重叠
- 默认「幕演原生语法」模板：移除与 `slideNumber: c/t` 重复的 bottom layer 页码；修正漏掉空行导致列表被拆成 4 个 `<ul>` 的问题；改为标准 `-` 列表
- 单测新增 `testFragmentListsSupportDashAndOrderedDot`（72/72 + 4/4）；探针 GRADLAYER/CONTEXTMUYAN 通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 页面操作菜单补齐本页选项
- 「页面操作」新增子菜单：本页页码（跟随文档/显示/隐藏/不计入总数）、列表显示（全部显示/逐条出现）、自动动画（开/关）以及「编辑演讲者备注…」
- 写入沿用 `muyan > block yaml > .slide` 优先级（legacy 映射 data-paginate / data-auto-animate）；探针 `SD_SMOKE_MOREACTIONS` → MORE_OK: true；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 本页背景图片选择器
- 顶部「本页设置」背景下拉新增「背景：图片…」：选择本地图片 → 自动复制到文档 `assets/`（同名自动编号）→ 写入 `muyan` 块 `background.image`（Slidev block yaml 写 `backgroundImage` + `backgroundSize: cover`）
- 已有图片背景页面回显为「背景：图片…」；`insertOrUpdateMuyanBackground` 支持 `image:<path>` 自定义路径
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 设置中心加入简洁视图开关
- 设置 → 编辑 新增「折叠设置块（简洁视图，光标进入自动展开）」复选框，与「显示 → 折叠设置块」共用 `muyan.foldDirectiveBlocks`，切换立即生效
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 可选简洁视图：折叠 frontmatter 与 muyan 块
- 新增「显示 → 折叠设置块（简洁视图）」开关（`muyan.foldDirectiveBlocks`，默认关闭）：frontmatter 与 ```muyan 块折叠为 1pt 行并隐藏颜色；光标/选区进入块内自动展开，离开重新折叠
- 仅修改显示属性（段落/字体/颜色），不改 Markdown 文本；IME 组合（`hasMarkedText`）期间不处理；高亮后重新应用折叠并清除折叠区的临时字体颜色，避免透出源码
- 探针 `SD_SMOKE_FOLD`：折叠高度 before=20.8 / inside=20.8 / outside=1.0 → FOLD_OK: true；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 命令面板纳入常用操作
- 命令面板除斜杠指令外新增：新建演示…、打开示例演示、从大纲生成多页…、开始/结束演示、文档设置…、本页设置…、导出前体检…、导出中心…、导出 PDF…
- 全部中英关键词可搜（如「大纲」「体检」「示例」）；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 从大纲生成多页
- 新增 `OutlineGenerator`：每行一个标题，`- ` 开头为要点，生成标准 Markdown 幻灯片并追加到当前文档末尾
- 顶部「＋ 插入 ▾」新增「从大纲生成多页…」：弹窗输入大纲 → 生成 → 跳到第一张新页；中英双语占位与说明
- 单测 `testOutlineGeneratorAppendsSlides`；71/71 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 真实幻灯片缩略图
- 新增 `SlideThumbnailService`：隐藏窗口内用与预览相同的 Reveal 模板/桥接离屏渲染每页，`takeSnapshot` 生成 320px 宽缩略图；按页面内容/元信息哈希缓存，快速编辑合并为最新请求，渲染完成回调主线程
- `SlideSettingsBar` 之外侧栏 `SlideThumbCell` 支持真实缩略图：渲染完成后替换占位卡，未完成前保留背景色/渐变/布局占位；PDF/空文档不渲染
- 探针 `SD_SMOKE_THUMBRENDER`：2 页示例渲染出两张 320x180 图 → THUMBRENDER_OK: true；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Preflight 修复背景冲突
- 新增 `MarkdownPipeline.fixMuyanBackgroundConflicts(in:)`：`background:` 同时写 color/image/gradient 时按 gradient > image > color 保留优先级最高项、移除被覆盖的简单字段行
- Preflight「一键修复 N 项」现在包含：溢出页 autoScaling、size 引号、背景冲突
- 单测 `testFixMuyanBackgroundConflict`；70/70 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Preflight 一键修复扩展：画幅引号
- 新增 `MarkdownPipeline.fixMuyanSizeQuotes(in:)`：把 `muyan:` frontmatter 里未加引号的 `size: 16:9` / `size: 1280x720` 自动补成引号形式（保留注释/缩进）
- 导出前体检弹窗合并为「一键修复 N 项」：同时处理溢出页 `autoScaling: true` 与未加引号画幅
- 单测 `testFixUnquotedMuyanSize`；69/69 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Preflight 溢出页一键自动缩放
- 新增 `MarkdownPipeline.setAutoScaling(slideIndex:enabled:in:)`：已有 muyan 块就地改 `autoScaling`；block yaml 改对应字段；无块时自动插入最小 muyan 块
- 导出前体检弹窗：存在溢出页时新增「为 N 页开启自动缩放」按钮，点击后写入并重新渲染
- 补本地化 `autoScaling must be boolean`；单测 `testAutoScalingFixAddsMuyanBlock`；68/68 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Muyan 诊断消息本地化
- `MuyanDirectiveParser` 的所有 error/warning 消息改为 `L10n.t` 中英双语（deck/slide/background/autoAnimate/未闭合块/非法 YAML/size 等）
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 命令面板菜单入口与快捷键
- 「显示」菜单新增「命令…」（⇧⌘P），与顶部设置条「命令…」按钮共用命令面板
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 侧栏幻灯片缩略图增强
- `SlideThumbCell` 根据页面实际 meta/html 更新缩略图：背景色（#hex）、渐变背景（CAGradientLayer）、封面/章节/居中标题对齐、副标题追加布局名
- 侧栏行仍显示备注标记、点击跳页、拖动排序、右键页面操作
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 命令面板（Command Palette）
- 新增 `CommandPaletteController`：可搜索命令列表（标题/范围/关键词），↑↓ 选择、Enter 执行、Esc 关闭；复用斜杠菜单动作，不复制文档逻辑
- 顶部本页设置条新增「命令…」按钮；支持关键词别名（如「两栏」匹配双栏命令）
- 单测 `testCommandPaletteFilter`；67/67 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 新建面板模板卡片
- `NewDeckSheet` 模板选择从下拉改为可滚动卡片列表：标题 + 一句话说明、选中高亮、点击切换预览
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 首启三步引导
- 新增 `EditingGuidePanel`（非模态浮动面板）：首次打开 Markdown 文档时显示 3 步引导（左侧页面/直接打字/本页与文档设置），带「打开示例演示」「开始使用」按钮；关闭或已显示后记录 `muyan.hasSeenEditingGuide`；探针模式自动跳过
- 菜单栏「帮助 → 三步上手…」可随时重看
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · P0 选区工具扩展 + 侧栏页面右键菜单
- 选区浮动工具条新增 H3、有序列表（`1. `）；原有加粗/斜体/代码/链接/H1/H2/无序列表/引用保留
- 左侧幻灯片列表右键菜单新增：复制本页、删除本页…、上移、下移、设为封面/章节/结束页（作用于右键那一页）
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 零门槛模板：工作汇报/教学课件/分享演讲/产品介绍
- `DeckTemplates` 新增 4 个 canonical Muyan 新手模板：cover → 目录 → 正文页（list: steps）→ 结束页；随语言切换中英占位文字
- 新建面板下拉可选、标题输入可替换封面标题；单测模板遍历全通过；66/66 + 4/4
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 零门槛编辑 P0：可见插入菜单
- `SlideSettingsBar` 新增「＋ 插入 ▾」下拉：新页、标题 1-3、无序/有序列表、引用、图片…、表格、公式块、代码块…、Mermaid、演讲者备注
- 新页按钮 / 插入菜单的新页会生成带占位标题 `## 新的一页` 的页面并选中占位文字，确保立刻可见
- 插入的标题/列表/引用使用当前语言占位文字并选中，方便直接覆盖输入
- 探针 `SD_SMOKE_INSERTBAR`：插入 H2 + 列表 + 新页 → 文本结构正确、2 页 → INSERTBAR_OK: true；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 零门槛编辑 P0：页面操作菜单
- 新增 `MarkdownPipeline.duplicateSlide(at:in:)` / `deleteSlide(at:in:)`：保留 frontmatter、正文不动；至少保留一页
- `SlideSettingsBar` 新增「页面操作」下拉：复制本页、删除本页…（确认）、上移、下移、设为封面/章节/结束页
- 编辑器 `performPageAction` 接入并跳转到操作后的页面；设为封面/章节/结束页优先写 muyan > block yaml > .slide
- 单测 `testSlideDuplicateDeleteMove`；66/66 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 零门槛编辑 P0：新建标题输入 + 文档设置入口
- 新建幻灯片面板新增「演示标题（可选）」输入：创建时替换首个 `#` 标题，文件名留空时使用标题作为默认文件名
- 本页设置工具条新增「文档设置…」按钮，直达演示设置窗口（主题/画幅/全局换页/页码等）
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · P0 起步：可见「本页设置」工具条
- 新增 `SlideSettingsBar`：编辑窗口顶部 60pt 工具栏下方常驻设置条，含本页布局/背景（7 色预设+渐变+清除）/换页/可见性 下拉与 `＋ 新页` 按钮
- 与文档状态双向同步：按当前页编译结果回显（布局/背景/换页/可见性）；改动通过 `updateMuyanSlideField` / `updateMuyanSlideBackground` / `updateBlockYaml*` / `updateSlideMeta` 或创建 canonical `muyan` 块，写回 Markdown；PDF/演讲模式自动收起
- 页面设置条占据独立高度约束（隐藏时 0），不改变编辑区/预览分栏
- 探针 `SD_SMOKE_SLIDECARD`：回显 居中/缩放，修改为 双栏+深蓝+fade+uncounted 后 Markdown 与预览均生效 → SLIDECARD_OK: true
- 文档同步：`NOVICE_EDITING_PLAN.md` 记录已确认的 5 项决策并勾 P0 首项；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 新增「零门槛编辑」方案文档
- 新增 `docs/NOVICE_EDITING_PLAN.md`：目标/原则、首次打开与新建流程、简洁视图布局、本页/文档设置卡片、页面缩略图侧栏、插入/选区工具条、命令面板、错误恢复与预检、简洁/源码视图、技术数据流与组件、P0–P2 路线、风险与验证计划、待拍板问题
- 仅文档变更，未改代码；未推送

## 2026-12-17

### 未发布 · 清理斜杠菜单冗余入口
- 移除斜杠菜单中与 Muyan 重复的旧入口：本页布局（17 项）、本页换页（6 项，保留「清除本页换页覆盖」）、本页不计数/隐藏、旧背景色预设/渐变/清除、演示配置中重复的画幅/方向键/代码主题/自动动画开关、Marp 组中重复的 autoScaling/背景色/换页
- Muyan 指令子菜单明确作用域：本页布局/换页/可见性/页码/列表/自动缩放/自动动画/背景；文档配置/换页/背景切换/画幅/方向键/代码主题/列表策略/自动缩放
- 原背景色 7 预设 + 清除本页背景迁入 Muyan 本页背景子菜单（支持自定义 hex、清除）
- 旧背景组改名「背景（高级兼容）」，避免与 Muyan 本页背景重名；旧布局/旧动画等仍可在速查表兼容分类使用
- 探针 `SD_SMOKE_SLASHMENU`：181 条斜杠项，重复标题+详情组合 = 0 → SLASHMENU_OK: true；单测 65/65+4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 斜杠/入口本地化补齐
- 斜杠「本页布局」预设名称改为中英分离（中文 UI 不再显示「封面 Cover」混合文案）
- Muyan 指令子菜单/右键/插入菜单的枚举值标题改由 `DirectiveRegistry.localizedValueTitle` 生成（布局/换页/可见性/页码/列表/方向键/列表策略），插入值仍为原始枚举
- 速查表 Muyan 原生条目标题/说明全部改为中英双语；笔记占位符随语言切换
- Marp 快捷插入 header/footer 占位文字本地化
- 原上下文斜杠 frontmatter 主题/布局等已有双语；仅底层 `DirectiveDiagnostic` 技术消息仍为英文
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 回归探针复验
- 本次页面级设置对齐后复跑关键探针：RDFIX_OK: true、MUYANSYNTAX_OK: true、SETTINGSDECK_OK: true；单测 65/65 + 4/4
- App 已重装；未推送

## 2026-12-17

### 未发布 · 页面级设置对齐 Slidev block yaml
- 新增 `slideHasBlockYaml` / `updateBlockYamlField` / `updateBlockYamlBackground`：识别页首 ` ```yaml ` / ` ```yml ` 块并更新 transition / backgroundGradient / background
- 编辑器斜杠本页换页/背景色/渐变背景、侧栏单页设置面板在重优先级上走：muyan 块 > block yaml > 旧 `.slide` 注释
- 新单测 `testUpdateBlockYamlFieldsAndBackground`；65/65 + 4/4 通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 关闭页码统一写 false
- `updateDeckConfig` 对 `slideNumber: ""`（设置中心关闭页码）统一归一为 `false`，muyan 文档与旧稿都写有效布尔值而不是空值
- 单测补充旧稿关闭页码断言；64/64 + 4/4

## 2026-12-17

### 未发布 · 页面级设置对齐 muyan 块
- 新增 `MarkdownPipeline.slideHasMuyanBlock` / `updateMuyanSlideField` / `updateMuyanSlideBackground`：定位目标 slide 的 ` ```muyan ` 块并更新 transition / background（颜色或渐变）；无 muyan 块的旧页走原 `.slide` 写入
- 编辑器接入：斜杠切换本页换页/背景色/渐变背景、侧栏单页设置面板（换页、背景、自动播放）在 muyan 页面写入 muyan 字段，避免被块内旧值覆盖
- 新单测 `testUpdateMuyanSlideFieldsAndBackground`；64/64 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 主题面板预览同步 muyan: 配置
- `ThemeSheet.refreshPreview` 改用 `updateDeckConfig`：对含 `muyan:` 块的文档预览按实际写入路径更新主题/换页，避免预览与实际应用结果不一致
- 本地 App 重装；未推送

## 2026-12-17

### 未发布 · 设置中心/主题切换写入 `muyan:` 块（修复配置无效问题）
- 新增 `MarkdownPipeline.updateDeckConfig`：文档含 `muyan:` 块时，设置中心改主题/换页/画幅/页码等写入 `muyan:` 显式字段；不支持的旧 key 仍写顶层；无 `muyan:` 旧稿保持原行为
- `width/height` → 合并为 `muyan.size: "1024x768"`；`slideNumber: ""`（关闭）→ `false`；旧稿仍用顶层宽高
- 编辑器 `applyDeckConfig` / `applyTheme` / `setDeckAutoSlide` 统一走新路径，避免出现「设置改了但 muyan 块覆盖导致不生效」
- 新单测 `testUpdateDeckConfigPrefersMuyanBlock`；探针 `SD_SMOKE_SETTINGSDECK` → SETTINGSDECK_OK: true；63/63 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 速查表统一「兼容语法」分类
- 速查表分类「兼容语法（Marp）」合并为「兼容语法」：筛选所有 `legacy: true` 条目（不再只限 Marp 分组），All 仍只显示 canonical；各旧条目原分类仍可浏览
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 设置中心工具提示 + Preflight 行号显示
- 设置 → 演示：各下拉/复选框补充 tooltip「对应 muyan: key / 顶层 key」，画幅 tooltip 说明对应 `muyan.size`（如 `"4:3"`）/ width+height
- Preflight 指令诊断消息在存在行号时追加「第 N 行 / line N」
- 单测 62/62 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 旧模板回归保护
- 新增单测 `testRevealKitTemplateStillRenders`：旧 `reveal-kit` 模板 8 页全部正常渲染、无 error 诊断，防止 Muyan 改动回归旧模板
- 单测 62/62 + 4/4 通过；未推送

## 2026-12-17

### 未发布 · muyan slideTop/slideBottom 兼容映射
- `muyan` 页面块/默认值中的 `slideTop`/`slideBottom` 别名映射到 layers（避免被静默忽略）
- 单测补充断言；61/61 + 4/4 通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 阶段备份与计划勾选
- 已创建重构阶段备份 `~/Backups/Muyan/Muyan-backup-<timestamp>/`（排除 build/.build/.git）
- 同步计划 Phase 0 备份项；仅文档变更

## 2026-12-17

### 未发布 · README 顶部补充未发布 Muyan 原生语法更新
- 中英 README「功能亮点」顶部新增未发布区块：Muyan Syntax v1、模型/校验、边写边演示、入口、兼容修复、文档索引
- 版本号保持 v0.34.3；仅文档变更

## 2026-12-17

### 未发布 · 修复 Marp 左右双分屏背景 + 背景视频/iframe 探针
- 修复 Marp `![bg left:..]` + `![bg right:..]` 同时存在时只渲染一侧的问题：现在生成两个 pane（`marp-bg-pane-left/right`），各自变量 `--marp-split-left/right`，两侧图片都保留
- 新增单测 `testMarpBothSideBackgrounds`；61/61 + 4/4
- 新探针 `SD_SMOKE_BGVIDEO`：`background.video` 由 Reveal 创建 `<video><source src="./bg.mp4">`；双分屏两个 pane；`background.iframe` 属性输出 → BGVIDEO_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · AI 写作指南 + 设置说明对齐
- 新增 `docs/AGENTS.md`：AI/自动化生成幕演 Markdown 的 canonical 语法、允许 key/枚举、常见映射、禁止事项、自检清单
- 设置中心演示设置提示补充「等价于 muyan: 文档配置」
- 仅文档 + 文案变更

## 2026-12-17

### 未发布 · 兼容矩阵与迁移指南文档
- 新增 `docs/COMPATIBILITY_MATRIX.md`：Deck/页面/元素级在 Reveal/Marp/Slidev/Muyan 原生下的状态、优先级、诊断规则、运行时探针汇总、待补缺口
- 新增 `docs/MIGRATION_TO_MUYAN.md`：旧写法 → muyan 写法逐项对照、背景/Auto-Animate/列表/全局层示例、迁移自检清单、不承诺边界
- 同步 `DIRECTIVES_UNIFICATION_PLAN.md` 已完成项勾选；仅文档变更

## 2026-12-17

### 未发布 · `muyan` 代码块语法高亮
- `MarkdownHighlighter` 新增 `applyMuyanFenceHighlight`：编辑器里 ` ```muyan ` 块内的 YAML 内容按 frontmatter 配色高亮，fence 行保持 fence 配色
- 仅做临时属性着色，不改 textStorage、不打断输入/IME；大文件仍沿用 fence 跳过阈值
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 独立 HTML 导出一致性测试 + 未加引号 size 预设容错
- 新增单测 `testStandaloneExportMuyanConsistency`：验证 Muyan deck 导出独立 HTML 带 1024×768 config、layout-center、muyan-has-gradient/muyan-bg-gradient；60/60 + 4/4
- `muyan.size` 未加引号时 YAML 1.1 会把 `4:3` 解析为 60 进制整数 243：现识别常见预设（4:3/16:9/9:16/3:4/1:1）并给 warning，仍按对应画幅生效；错误提示改为明确说明要加引号
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 导航模式对齐 + Muyan 背景/备注测试补全
- `navigationMode` 允许值加入 `grid`（与设置中心/Reveal 支持对齐）；错误提示同步
- 新增单测 `testMuyanBackgroundFieldsAndNotesOrder`：验证 background opacity/video/iframe、slide layers 覆盖 globalLayers、备注顺序 = 页首注释 → muyan notes → 行内注释
- 单测 59/59 + 4/4 通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Auto-Animate 真实 morph 运行时验证
- 新增探针 `SD_SMOKE_AUTOANIMATE`：两页 `autoAnimate` 配置（duration 0.8 / easing linear）使用相同 `data-id` 元素，翻页 150ms 时读取计算样式
- 结果：`transitionDuration=0.8s`、`transform=matrix(...)` 非单位矩阵 → 确认 Reveal 正在做真实补间，而非只写属性
- AUTOANIMATE_OK: true；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 右键菜单接入 Muyan 指令
- `MarkdownTextView` 右键菜单新增「Muyan 指令 ▸」：布局/换页/可见性/页码/列表 + 渐变/纯色/图片背景（值仍由 DirectiveRegistry 驱动）
- 无选区时右键也会提供 Muyan 指令子菜单；有选区时在选区格式菜单后追加
- 新增 `onMuyanCommand` 回调并在编辑器接入 insertOrUpdateMuyanDirective / insertOrUpdateMuyanBackground
- 探针 `SD_SMOKE_CONTEXTMUYAN`：右键命令写入 layout + 渐变背景 → 预览 layout-two-cols + gradient → CONTEXTMUYAN_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 局部 paginate 状态语义完善
- `SlideDirectives.apply` 支持 `paginate: true` 输出 `data-paginate="true"`（之前只处理 false/skip）
- 当整份 deck 未开启页码但某页 `paginate: true`：自动启用 Reveal slide-number 并设置 `__paginateDefault=false`，仅该页显示页码；全局开启时仍按页面 `data-paginate=false` 隐藏
- 同步 `RevealJSBridge` 预览/演讲与 `StandaloneHTMLExporter` 的 syncPaginate 逻辑
- 新探针 `SD_SMOKE_PAGINATELOCAL`：第 1 页隐藏、第 2 页显示 `2 / 2` → PAGINATELOCAL_OK: true
- 单测 58/58 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · deck 字段校验 + 背景冗余属性清理
- `muyan` deck 配置新增 `slideNumber` 白名单校验与 `showSlideNumber` 校验；`DirectiveRegistry` 去重 showSlideNumber 候选
- `SlideDirectives.apply`：存在背景图片/渐变/视频/iframe 时移除冗余的 `data-background`，只保留 canonical `data-background-color/image/...`；纯色背景仍保留 `data-background` 兼容编辑器背景选择器
- 单测补充背景媒体属性去重断言；58/58 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · DeckDirectives 类型化模型收口
- 新增 `DeckDirectives` 类型：deck 级字段全部类型化（theme/size/transition/transitionSpeed/backgroundTransition/slideNumber/showSlideNumber/autoSlide/loop/rtl/shuffle/progress/center/navigationMode/arrowMode/mouseWheel/autoScaling/codeTheme），输出 `configFields` 统一生成 Reveal config
- `MuyanDeckSpec.configFields` 改为计算属性（deck.configFields + globalLayers）；`MuyanDirectiveParser` 所有 deck key 改为写入类型化字段，并为 loop/rtl/shuffle/progress/center/mouseWheel/autoSlide/navigationMode/size/transitionSpeed 增加严格校验
- 新增单测 `testDeckDirectivesModel`；58/58 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 新增「幕演原生语法」内置模板
- `DeckTemplates` 新增 `muyan-kit` 内置模板：《幕演原生语法》——首页渐变封面、two-cols + list steps、autoAnimate、全局层、uncounted、备注均用 canonical `muyan` 写法
- 新增单测 `testMuyanKitTemplate` 验证 4 页、布局/渐变/备注/分步/自动缩放/隐藏页/模板无 error 诊断；57/57 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · scoped CSS @media/@keyframes + muyan 文档 frontmatter 补全
- `scopeCSS` 改为递归规则解析：`@media/@supports/@container/@layer` 内部选择器正确加作用域前缀；`@keyframes/@font-face/@page/@property` 等保持原样不破坏；`:root` 映射到当前页 section scope
- 新增单测 `testScopedStyleAtRules`
- `frontmatterCompletions` 支持 `muyan:` 文档块内补全：key 列表、size 画幅预设、theme/transition 等枚举；顶层支持 `muyan: `
- 新增单测 `testMuyanFrontmatterCompletions`；56/56 + 4/4 通过
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 文档级 `muyan:` 配置入口
- 新增 `insertOrUpdateMuyanDeckDirective(key:value:)`：在文档 frontmatter 的 `muyan:` 下插入/更新字段；无 frontmatter 自动创建，已有 frontmatter 保留其他键，重复设置不产生重复 key
- 斜杠菜单 / 插入菜单「Muyan 指令 → 文档配置 Deck」新增：画幅（16:9/4:3/9:16）、全局换页、背景切换、方向键、代码主题、列表策略、自动缩放
- 速查表新增 5 条文档级条目（size/theme/transition/arrowMode/codeTheme）
- 探针 `SD_SMOKE_MUYANDECK`：保留 theme: black，写入 size "4:3" + transition 更新为 convex，不重复；预览 1024×768 / convex → MUYANDECK_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 背景模板入口 + 旧代码清理
- 斜杠菜单 / 插入菜单「Muyan 指令」新增「背景 Background」：渐变背景、纯色背景、图片背景；自动在页首创建或替换 `background:` 嵌套模板（不重复）
- 速查表 Muyan 分类新增 3 条背景模板（gradient/color/image），双击即可写入当前页
- 清理 `MarkdownPipeline` 中不再调用的旧 `applyBlockFrontmatter` / `applyMarpDirectives` 直接写 meta 代码
- 新增单测 `testLegacyDialectCompatAfterMuyan`（旧 Reveal/Marp 写法 + muyan 混合优先级）；54/54 + 4/4
- 探针 `SD_SMOKE_MUYANBG`：gradient 生效 → color 替换且无重复 background → MUYANBG_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · muyan defaults.list + 渐变页图层 CSS 修复
- `muyan.deck.defaults.list` 现在会作为页面默认列表策略生效（`normal`/`steps`），优先级：页面显式 `list` > defaults.list > marpListFragments
- 修复渐变背景 CSS 选择器误改 `.muyan-layer` / `.marp-bg-pane` / `.marp-header` / `.marp-footer` 定位的问题；排除这些层，只对正文内容设 relative/z-index
- 新探针 `SD_SMOKE_GRADLAYER`：grad=true, layer=true, position=absolute, z=6 → GRADLAYER_OK: true
- 单测 53/53 + 4/4；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Muyan 入口扩展：插入菜单子菜单 + 速查表 Muyan 分类
- 菜单栏「插入 → Muyan 指令」新增注册表驱动的布局/换页/可见性/页码/列表/自动缩放/自动动画子菜单，直接写入当前页 muyan 块
- 速查表（⌘/）新增「Muyan 原生」分类与 8 条 canonical 指令条目（layout/transition/visibility/paginate/list/autoScaling/autoAnimate/notes），双击即可插入/更新当前页 muyan 块
- 构建通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · `muyan` 块内补全（注册表驱动）
- 新增 `MarkdownEditing.muyanCompletions`：在 ` ```muyan ` 块内按光标行提供 key / 枚举 / 布尔补全；支持嵌套 `background` / `autoAnimate` / `layers` 上下文
- 补全候选值来自 `DirectiveRegistry`（layout/transition/visibility/paginate/list 等），friendlyCompletionTitle 增加注册表本地化说明回退
- `EditorWindowController` 补全代理接入：frontmatter 未命中时调用 muyan 补全
- 新增单测 `testMuyanCompletions`，53/53 + 4/4 通过；本地 App 已重装；未推送

## 2026-12-17

### 未发布 · 斜杠菜单 Muyan 指令子菜单（注册表驱动）
- 斜杠菜单新增「Muyan 指令 ▸」子菜单：布局/换页/可见性/页码/列表/自动缩放/自动动画，选项值直接来自 `DirectiveRegistry`
- 新增 `insertOrUpdateMuyanDirective(key:value:)`：在当前页 muyan 块插入或替换同名 key（不重复）；无块则自动在页首创建最小块；值自动按需加引号
- 探针 `SD_SMOKE_MUYANUPDATE` 验证：连续设置 layout/transition 并更新 layout 后块内仅一条 layout，预览 `layout-center` + `data-transition=zoom`，MUYANUPDATE_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Muyan 指令块插入入口（斜杠 + 插入菜单）
- 编辑器新增 `insertMuyanBlock()`：在当前 slide 开头（跳过开头空行/HTML 注释）插入最小 canonical 块 ` ```muyan\nlayout: center\n``` `，并选中 `center` 便于直接改；若该页已有 muyan 块则光标跳到块内
- 斜杠菜单新增「Muyan 指令块（页面开头）」；菜单栏「插入」新增「Muyan 指令块」
- 探针 `SD_SMOKE_MUYANINSERT` 验证：第二页正文前正确插入块，预览出现 `layout-center`，MUYANINSERT_OK: true
- 本地 App 已重装；未推送

## 2026-12-17

### 未发布 · Phase 1 继续：注册表 + 半成品 YAML 回退 + 预检诊断
- 新增 `Sources/Muyan/DirectiveRegistry.swift`：统一来源表（deck/slide/background/autoAnimate/layers 的 key、别名、类型、枚举、本地化标题/说明）；`MuyanDirectiveParser` / `SlideDirectives` 的 key 集合与 transition 枚举改为引用注册表
- `MuyanDirectiveParser` 新增 `extractSlideBlockResult` + 每文档上次有效 muyan slide spec 缓存：半成品 YAML 解析失败时沿用上一份有效指令并增加 info 诊断，不清空布局/换页/列表行为；未闭合块保留在 Markdown 中供继续编辑
- `muyan` 页面块校验 layout 是否在注册表允许列表
- `DeckPreflight` 接入 `MarkdownDeck.diagnostics`：muyan error/warning/info 进入预检输出（含 slide 序号与 key）
- 单测 52/52 + 4/4；`SD_SMOKE_MUYANSYNTAX` 重新验证 MUYANSYNTAX_OK: true；本地 App 已重装

## 2026-12-17

### 未发布 · Phase 1 起步：Muyan 原生语法解析器接入
- 新增 `Sources/Muyan/MuyanDirectives.swift`：`MuyanDirectiveParser` 解析文档 frontmatter `muyan:` 与页面开头 ` ```muyan ` YAML 块
- 支持文档级：version/theme/size（16:9、4:3、9:16、WxH、[w,h]、{width,height}）/transition/backgroundTransition/slideNumber/slideShow 等 Reveal 配置、arrowMode/codeTheme/autoScaling、globalLayers、defaults、advanced
- 支持页面级：layout/class/color/transition/visibility/paginate/autoScaling/list/notes/layers，嵌套 background（color/image/gradient/size/position/repeat/opacity/video/iframe/transition）与 autoAnimate（enabled/duration/easing/unmatched/id/restart）
- 新增 `DirectiveDiagnostic` / `DirectiveSource` 并挂到 `MarkdownDeck.diagnostics`：muyan 严格校验（未知 key/非法枚举/错误类型 → error；背景 color/image/gradient 冲突 → warning）
- 列表策略：含 `muyan` 块页面默认 `list: normal`，`list: steps` 才分步；旧稿无 muyan 保持兼容自动转换；Deck `marpListFragments: auto|always|off`
- `SlideDirectives` 补 backgroundOpacity/Video/Iframe 字段与输出
- 单测 `testMuyanSyntaxV1`：51/51 + 4/4；运行时探针 `SD_SMOKE_MUYANSYNTAX` → MUYANSYNTAX_OK: true（4:3 画布、layout、渐变、transition、hidden/uncounted、list normal）
- 已重装本地 App；未推送

## 2026-12-17

### 未发布 · 生成幕演原生指令规范与执行版开发计划
- 新增 `docs/MUYAN_SYNTAX.md`：Muyan Syntax v1 定稿（文档级 `muyan:` frontmatter、页面级 ` ```muyan ` 块、字段表、优先级、诊断、兼容映射、边界与明确不做项）
- `docs/DIRECTIVES_UNIFICATION_PLAN.md` 更新为执行版：定稿 8 项决策、Phase 0–5 任务与验收标准、风险补充、DoD 更新
- `docs/DIRECTIVES.md` 标注为兼容写法参考，canonical 指向 `MUYAN_SYNTAX.md`
- 仅文档变更，未改代码、未跑测试

## 2026-12-17

### 未发布 · 统一指令规划补充：Markdown 边写边演示硬约束
- `DIRECTIVES_UNIFICATION_PLAN.md` 增加 1.3 节：Markdown 唯一真源、指令块可省略、行号稳定、输入期间不打断/沿用上一份有效指令、最小插入块、演示实时联动、性能预算
- 仅文档变更

## 2026-12-17

### 未发布 · 新增统一指令体系开发线路与技术要求文档
- 新增 `docs/DIRECTIVES_UNIFICATION_PLAN.md`：Reveal/Marp/Slidev → 幕演统一指令模型（DeckDirectives/SlideDirectives）→ Reveal 核心 + 幕演扩展层的目标架构、别名/优先级/诊断规则、Phase 0–5 开发线路、技术要求 R1–R10、兼容矩阵、风险与待决事项
- `docs/DIRECTIVES.md` 增加规划文档入口，并同步图标数量 23、17 种布局
- 仅文档变更，未改代码、未跑测试

## 2026-12-17

### 未发布 · 备注代码围栏隔离 + Marp 页眉页脚与全局层避让
- extractNoteComments 先屏蔽 fenced code block，代码示例里的 `<!-- -->` 不再被当成演讲者备注
- Marp header/footer 存在时通过 `:has(> .marp-header/.marp-footer)` 将 globalTop/globalBottom 图层上下避让 44pt
- 用户决定不做：Slidev dragPos 拖拽编辑、录制 + 摄像头小窗（已在 SLIDEV_BORROW_PLAN 标注）
- 单测 50/50 + 4/4；本地 App 已重装

## 2026-12-17

### 未发布 · Slidev 兼容第二批：布局/魔法行高亮/背景 URL/hide
- 布局新增 5 种：big-points、two-cols-header、iframe、iframe-left、iframe-right（模板 CSS + RevealCatalog + 斜杠「本页布局」）
- 代码 fence 支持 Slidev 魔法行高亮：```ts {1-2|3} 自动转为 Reveal data-line-numbers="1-2|3"
- 块级 frontmatter `background:` 若为 URL/相对图片路径则作为 backgroundImage 处理，否则仍为背景色
- 块级 frontmatter `hide: true` 映射为 data-visibility="hidden"
- 单测 50/50 + 4/4；RDFIX_OK: true；本地 App 已重装

## 2026-12-17

### 未发布 · Reveal/Marp/Slidev 参数链路逐项修复（第一批）
- 默认 Reveal 配置接入：`loadCall` 合并 `defaultConfigJSON`（width 1280×720 / margin 0.06 / transition slide / backgroundTransition none 等）；独立 HTML 导出同步 backgroundTransition none；预览栏 16:9 标签改为按 deck aspectRatio 动态显示（16:9/4:3/9:16/3:4/1:1）
- 代码 fence 属性队列对齐：`transformCodeFences` 为每个代码 fence 都入队（含无属性/ mermaid），避免普通代码块在前时 `lineNumbers/maxHeight/group/title` 套错块
- 梯度背景实现：新增 `.muyan-bg-gradient` 图层与模板 CSS；`.slide: data-background-gradient="linear-gradient(...)"` 不再依赖 Reveal 4.3.1；`parseSlideMeta` 改为引号感知逗号切分，修复渐变/多源视频 URL 被逗号截断
- Marp 指令补齐：`color/_color` 写入 section style；局部 `style` 注入本页 `<style>`；`_paginate: skip/false` 写入 `data-paginate="false"` 并在 Reveal JS 中隐藏本页页码；全局 `backgroundColor/color/backgroundGradient` 延续到所有页；多图/分屏背景逐张应用 `fit/contain/cover` 尺寸
- 其他修正：`.slide` 非法 transition 清理；`.slide: data-auto-animate="false"` / `restart="false"` 正确关闭并移除属性；class 从 Marp + Reveal 合并追加不覆盖；正文内备注（含 [click]）即使已有页首备注也合并进 slide.notes；垂直子页 `countedPageInfo` 共享父页页码
- `autoScaling` 改进：resize / 代码分组切换 tab 后重新计算（60ms 防抖）；包装时跳过 `.muyan-layer` 与 `.muyan-bg-gradient`（独立 HTML 同步）
- 背景 iframe 目录移除非 Reveal 4.3.1 支持的 `data-background-interactive` 并标注仅展示
- 新增单测 `testDirectiveRuntimeFixes`（50/50 + 4/4）；新增运行时探针 `SD_SMOKE_RDFIX` → RDFIX_OK: true（验证默认 1280×720、渐变、代码块属性对齐、Marp color/paginate、页码隐藏）
- 已重装本地 App；未推送

## 2026-12-17

### 未发布 · 修复「跟随系统」在系统切换浅/深色后自绘界面不刷新
- AppModel 监听系统外观变化：DistributedNotificationCenter `AppleInterfaceThemeChangedNotification` + KVO `NSApp.effectiveAppearance`
- 仅当 `muyan.appearance == system` 时重算 `SettingsStore.editorDark` 并重新发布 `.muyanEditorStyleChanged` / `MuyanAppearanceChanged`，驱动编辑器纸张/高亮/行号/顶部栏/舞台背景同步刷新
- `applyAppearance("system")` 下一轮 runloop 再校正一次，避免 NSApp.appearance=nil 异步生效导致读旧值
- 编辑器样式刷新时补 `verticalRulerView.needsDisplay` / `textView.needsDisplay`
- 新增探针 `SD_SMOKE_SYSTEMAPPEAR`：SYSTEMAPPEAR_INIT lightPaper=true / SIM_DARK darkPaper=true / SIM_LIGHT lightPaper=true / SYSTEMAPPEAR_OK: true
- 本地验证 APPEARANCE_INIT/LIGHT/DARK 正常；实际 App 启动后 muyan.editorDark 从 1 校正为 0；已重装本地 App，未推送

# 更新日志

格式：按日期倒序；每条写「做了什么 + 如何验证」。完成即记录，不做事后补写。

## 2026-12-16

### v0.34.3 · 修复演讲者顶部栏左侧背景色不一致
- 演讲模式新增 64pt 通栏背景（windowBackgroundColor）覆盖交通灯/侧栏按钮/页码区域，与 PresentationTopBar 顶部栏颜色一致
- 进入演讲显示、退出隐藏，深浅色刷新同步更新背景色
- build 通过；已重装本地 App

## 2026-12-16

### v0.34.2 · 演讲者顶部栏侧栏按钮改为纯图标
- 移除「侧栏 / Sidebar」文字，仅保留 sidebar.left 图标（44×44，与编辑器顶部栏按钮一致），tooltip 仍提示显示/隐藏侧边栏
- build 通过；已重装本地 App

## 2026-12-16

### v0.34.2 · 演讲者界面顶部栏新增侧边栏开关
- PresentationTopBar 左侧新增「侧栏」按钮（SF Symbol sidebar.left），演讲中可自由收起/展开左侧大纲栏（168pt ↔ 0），无需退出演讲
- 状态持久化 SettingsStore.presentationSidebarVisible（下次演讲记住）；退出演讲仍恢复普通编辑界面原有侧边栏偏好
- 折叠/展开同步调整 outlineVisible/compact 约束；PDF 演示保持固定侧边栏，按钮隐藏
- build / swift test 49/49+4/4 通过；未跑全量回归

## 2026-12-16

### v0.34.2 · 顶部栏新增 macOS 风格侧边栏开关
- 顶部栏最左侧（交通灯右侧）新增 SF Symbol `sidebar.left` 按钮，显示/隐藏侧边栏；折叠后按钮仍保留在顶部栏可重新展开
- 侧边栏可见状态持久化到 SettingsStore（muyan.sidebarVisible，默认 true）；PDF 模式隐藏该按钮（PDF 侧栏固定）
- 视图 → 页面大纲 菜单项增加勾选状态；原有侧栏内 ‹ 按钮仍同步工作
- build / swift test 49/49+4/4 通过；未跑全量回归

## 2026-12-16

### v0.34.1 · 修复 HUD 底部按钮与下一页预览空白过大
- 移除 HUD 垂直 stack 中会无限拉伸的 flexSpacer，并取消 stack 底边强制拉伸约束；底部按钮组紧跟下一页预览（固定 10pt 间距），HUD 剩余空间留在按钮下方
- HUDPRESET_OK 验证通过；已重装本地 App

## 2026-12-16

### v0.34.1 · HUD 右侧工具区视觉优化（备注卡片 + 布局菜单）
- 画笔/激光按钮改为等宽 40pt、间距 8 的统一分段行
- 备注标题、布局、展开与备注文本区收进圆角备注卡片（32pt header），备注输入去边框/随卡片背景
- 「布局：标准」长按钮改为固定宽度「布局 ▾」下拉菜单：标准视图 / 备注优先 / 下一页优先（勾选当前项）+ 展开/收起备注；按钮宽度不再跳动
- 展开按钮固定 64pt；刷新配色同步卡片边框/背景
- 验证 HUDPRESET_OK / HUDNOTETYPE_OK；swift test 49/49+4/4；未跑全量回归

## 2026-12-16

### v0.34.0 · Slidev 借鉴 M3（仅全局层 + 块级 frontmatter）
- 块级 frontmatter：幻灯片最前面写 ```yaml 代码块，解析为 layout/class/background/backgroundImage/transition/visibility/autoScaling 等本页属性（空行占位保持源码行号映射）
- 全局层：frontmatter `globalTop` / `globalBottom`（或 `globalLayers: {top,bottom}`）注入每页顶部/底部 `.muyan-layer` 浮层，支持 Markdown 与 `{{page}}` / `{{total}}` 占位符（按 uncounted/hidden 计数）
- 块级 yaml 可用 `slideTop` / `slideBottom` 覆盖单页层内容
- 速查表新增 block-frontmatter / global-layer-top / global-layer-bottom；斜杠菜单新增「全局层 / 块级属性 ▸」子菜单（中英双语）
- 单测 testBlockFrontmatterAndGlobalLayers；swift test 41/41+4/4；未跑全量回归
- M3 范围按哥指示只做这两项；Draggable/录制摄像头/Magic Move 不做

### v0.34.0 · Slidev 借鉴 M2 收尾：本地离线图标子集 + :icon-name: 短写
- 新增 `MuyanIcons`：22 个内置 Feather 风格离线 SVG 图标（check/x/箭头/star/heart/warning/info/lightbulb/rocket/code/link/clock/user/flag/lock/mail/home/play/pause/search 等，不联网、不引 CDN）
- Markdown 支持 `:icon-name:` 内联短写 → `<span class="muyan-icon"><svg…></svg></span>`；跳过代码 fence 和行内 code，未知名称原样保留
- 速查表新增「图标」分类 22 条；斜杠菜单新增「图标 ▸」子菜单（中英双语）
- 模板 CSS 添加 `.muyan-icon` 尺寸/基线对齐；单测 testIconShortcodes；swift test 40/40+4/4
- M2 节点全部完成；未跑全量回归

### v0.34.0 · Slidev 借鉴 M2：代码分组标签页 + 手机 Clicker 模式
- 代码 fence `group=名` + `title=标签` 合并同组代码块为标签页（`.muyan-code-tabs`，点击切换 active panel，阻止事件冒泡不翻页）；模板 CSS/JS 注入 MuyanCodeTabs
- 速查表/斜杠新增「代码分组（标签页切换）」双语条目
- 手机遥控页新增「🎛 Clicker 模式」开关：隐藏激光/缩放/辅助按钮，只保留超大上一页/下一页 + 放大备注 + 计时状态（随 `[click]` 高亮）
- 单测 testCodeGroups；swift test 39/39+4/4；未跑全量回归

### v0.34.0 · Slidev 借鉴 M2：代码 block fence 属性（maxHeight / lineNumbers / src）
- 代码 fence 信息串支持 `maxHeight=320`（限制高度并滚动）、`lineNumbers` 或 `lineNumbers=1-2|3`、`src=./file#L2-L3`（从文档目录内本地文件读取片段，禁止绝对路径/越出文档目录）
- 排除非法路径返回双语注释提示；`src` 内容经 cmark 正常转义，源码行数与代码内容分离
- 速查表/斜杠新增「代码块：限制高度并滚动」「代码块：从本地文件导入」双语条目
- `MarkdownPipeline.render(text:baseURL:)` 支持相对路径基准；AppModel/Editor 传入当前文档 URL
- 单测 `testCodeFenceAttributes`；`swift test` 38/38+4/4；未跑全量回归
- 注：`group=` 仅解析为 data-code-group 属性，分组标签页交互留待后续

### v0.34.0 · Slidev 借鉴 M2：layout 语义布局指令
- 新增 `layout:`（frontmatter 全局默认）与 `<!-- _layout: ... -->`（单页）别名，映射为 `layout-*` class（与 `class:` 共存）
- 12 种布局：cover / center / two-cols / image-right / image-left / quote / section / fact / statement / full / intro / end，模板 CSS 提供对应排版
- 速查表新增 12 条「布局」条目；斜杠菜单新增「本页布局 ▸」子菜单（中英双语）
- 单测 `testLayoutAliases`；swift test 37/37+4/4；未跑全量回归

### v0.34.0 · Slidev 借鉴 M1 收尾：页码范围 PDF 导出 + 当前页 PNG 导出
- 新增 `parseSlideRange` 解析 1,3-5,8（兼容中文逗号，去重排序，越界/倒序报错）
- 导出菜单新增「导出 PDF（指定页码范围）…」与「导出当前页 PNG…」（中英双语），范围导出逐页快照并保留书签映射
- 暗色导出按当前主题输出（暗色主题即暗色导出），暂不额外叠加滤镜
- 单测新增 testSlideRangeParser；M1 节点全部完成；未跑全量回归

### v0.34.0 · Slidev 借鉴 M1：演讲者 HUD 三种布局预设
- 备注标题行新增「布局：标准 / 备注优先 / 下一页优先」循环按钮（中英双语），一键切换并保留手动展开备注功能
- 标准：备注 150 + 下一页预览；备注优先：备注 280 + 隐藏下一页预览；下一页优先：备注 110 + 显示下一页预览
- 新探针 `SD_SMOKE_HUDPRESET` 验证循环三态与回到标准；`HUDPRESET_OK: true`
- 未跑全量回归

### v0.34.0 · Slidev 借鉴 M1：HUD 步骤计数与下一步预览按 data-fragment-index 分组
- `navStateJS` fragmentVisible/fragmentTotal 从“DOM 元素个数”改成“步骤组数”：相同 data-fragment-index 算同一步；隐式 fragment 各自一步
- HUD 下一页预览 JS 同步按步骤组显示（同组片段在同一步一起出现），不再按元素 index 截断
- 备注 [click] 高亮/手机备注使用统一步骤计数；验证 ANIM2_OK/HIDDEN_OK；未全测

### v0.34.0 · Slidev 借鉴 M1：手机备注 [click] 同步 + 右键同一步出现
- 手机遥控页 `renderNotes` 解析 `[click]` / `[click:n]` 分段；服务端状态新增 `fragment`（当前 HUD fragmentVisible），按当前步高亮对应备注段并去掉标记显示
- 右键「设为逐条出现」新增「同一步出现（步骤 1）」→ `fragmentStep:1`，选中多行/文字包裹时带 `data-fragment-index="1"`；`fragmentSelection` 支持可选 fragmentIndex
- 更新 SLIDEV_BORROW_PLAN 节点状态；未跑全量回归

### v0.34.0 · Slidev 借鉴 M1 起步：备注 [click] 高亮 + 同一步片段条目
- 新增 `ClickNoteMarkers`：解析备注 `[click]` / `[click:n]` 分段（前导段=步骤 0，bare 递增，显式设为绝对步）
- HUD 备注按当前 fragmentVisible 高亮对应段并自动滚动（编辑态不打扰；失焦/翻页后恢复高亮）
- 速查表与斜杠「本页动画」新增 `fragment-step-same`（同一步出现 index=1）与 `fragment-step-2`（指定第 2 步），中英双语
- 新增 docs/SLIDEV_BORROW_PLAN.md 开发节点；单测覆盖 ClickNoteMarkers 与条目；未全测

### v0.34.0 · 动画补齐：Auto-Animate 分组/重启、嵌套 Marp 分步列表、背景切换 6 种值
- 速查表/斜杠「本页动画」新增 `auto-animate-id`（分组）与 `auto-animate-restart`（重新开始匹配）片段
- `transformFragmentLists` 改为递归树解析：支持嵌套的 Marp `*` / `1)` 分步列表，子项也生成 `li.fragment` 并嵌套为 HTML 子列表；平铺列表输出保持兼容
- 背景切换动画在速查表补全 slide/zoom/convex/concave/none（原有 fade=bg-transition），斜杠菜单改为「背景切换动画 ▸」子菜单 6 项
- 单测覆盖新增 id 与嵌套列表 4 个 fragment 断言；未跑全量回归

### v0.34.0 · 右键「设为逐条出现」补全全部 19 种效果 + 交替出现
- MarkdownTextView 右键菜单补齐 Reveal 全部 fragment 效果（新增 shrink、fade-in-then-out、fade-in-then-semi-out、semi-fade-out、highlight-blue/green、highlight-current-*、current-visible）
- 新增「交替出现（每次只显示当前行）」映射到 `fade-in-then-out`；选中多行后逐行包成 fragment，播放时前一条隐藏、当前条显示
- 斜杠菜单对应条目改名为「交替出现（淡入后前一条淡出）」提高可发现性
- 未跑全量回归

### v0.34.0 · 修复右键「放大进入 / 放大强调」等 transform 类动画无效
- 根因：Reveal 的 zoom-in/grow/shrink/fade-up/down/right/left 依赖 CSS transform，而默认插入的是内联 `<span>`，CSS transform 对 `display:inline` 元素不生效
- 模板 CSS 为这些效果的内联 span 增加 `display: inline-block`（仅针对 transform 类，不影响其他 fragment/块元素）
- 新探针 `SD_SMOKE_FRAGTRANSFORM`：zoom-in 初始 `inline-block:matrix(0.1…)`，展示后 grow 为 `matrix(1.3…)`、fade-up 为平移到 `0,40px` 起点；`FRAGTRANSFORM_OK: true`
- 未跑全量回归

### v0.34.0 · 演讲者备注框替换为独立 NSTextView（NSScrollView）
- 移除 `NSTextField`/field editor 方案，改用 `NotesTextView: NSTextView` + `NSScrollView`：独立 NSTextStorage、原生多行/IME/撤销，不再共享 window field editor
- 备注编辑态判断简化为 `window.firstResponder === notes`；文本变化走 `textDidChange`，失焦走 `textDidEndEditing`；占位文字由 NSTextView draw 绘制
- 更新 HUD 布局约束（notesScroll 150/230 高度）、调试方法/布局探针；debugSetNote 触发 NSTextView 通知
- 验证：swift test 38/38；HUDNOTETYPE_OK=true；INPUTSTABLE_OK=true；无 Auto Layout 冲突；未跑全量回归

### v0.34.0 · 备注草稿边界收尾：保存/结束演讲/关窗提交 + Esc 退出备注编辑
- `commitNotesIfEditing(returnFocus:)` 统一草稿提交；`save()`、退出演讲（含 keepTalk）前调用 `commitPendingHUDNoteIfNeeded()`
- 演讲中在 HUD 备注框按 Esc：提交备注并交还焦点给预览（不再透传给输入框）
- `debugCommitHUDNotes` 保留；未跑全量回归

### v0.34.0 · 演讲者备注编辑稳定性 P0-P2：去除 mouseExited 失焦 + 草稿提交模型
- 移除 `NotesTextField.mouseExited` 自动结束编辑，鼠标移出备注框不再抢焦点/打断输入；改由失焦、切换页、显式提交时提交备注
- 统一使用 field editor 当前文本 `currentNotesText`（修复编辑中 `notes.stringValue` 为旧值导致的回写/提交丢内容）；`debugNotesString` 同步
- 备注改为草稿提交模型：输入期间只保留在 field editor，不再 400ms 定时整篇回写 Markdown；`controlTextDidEndEditing` 与切换 slide 时提交旧页备注（提交前读取当前编辑器文本并退出编辑态，再刷新新页备注）
- 新探针 `SD_SMOKE_HUDNOTETYPE`：备注分 3 段输入 ab/cd/ef，中间强制 updateHUD，内容完整且仍聚焦；显式提交后 Markdown 源包含 `abcdef`；`HUDNOTETYPE_OK: true`
- 未跑全量回归

### v0.34.0 · 编辑稳定性 P2：分屏连续输入回归探针
- 新增 `SD_SMOKE_INPUTP2`：分屏编辑器中分 3 段输入 abc/def/ghi（段间等待触发多次渲染），断言文本完整、光标在末尾、编辑器仍聚焦、无 marked text、期间确实发生 ≥1 次渲染
- 回归脚本加入 INPUTP2（P2 测试补全；HUD 备注/演讲态光标已有 INPUTSTABLE 覆盖）
- 未跑全量回归

### v0.34.0 · 编辑稳定性 P1 收尾：大纲/补全防抖
- `refreshCompletionForCurrentText` 改为 80ms 防抖（已有补全会话时仍立即刷新过滤）；输入法组合中跳过
- 编辑器聚焦时 `renderToPreview` 不再同步 `outlineTable.reloadData()`，改为 280ms 防抖 `scheduleOutlineRefresh()`；非输入焦点路径仍同步重建大纲
- 定向验证：swift test、INPUTSTABLE、MARP22（补全暗色面板）等；未跑全量回归

### v0.34.0 · 编辑稳定性 P1：高亮不碰 textStorage + 后台解析管线
- `MarkdownHighlighter` 语法高亮改用 `NSLayoutManager` temporary attributes（颜色/标题字体），仅首次缺少基础属性时补写永久字体/颜色；不再每 340ms 全量改写 textStorage/typingAttributes
- 打字触发的 render 改为后台 `Task.detached { MarkdownPipeline.render }` 解析，主线程只应用最新结果；`renderGeneration` 丢弃过期任务，PDF 保持同步渲染
- 保留同步 `renderToPreview()` 给加载/导出等确定性路径；新增 `applyParsedDeckForTyping` / `applyRenderedDeck`
- 定向验证：swift test 38/38、INPUTSTABLE_OK true、MARP25_OK true；未跑全量回归

### v0.34.0 · 修复分屏/演讲者窗口编辑被打断（P0）
- HUD 备注框更新改用 `notes.currentEditor() != nil || firstResponder === notes` 判断编辑态，编辑期间不再重写 `notes.stringValue`（之前误把 field editor 当成失焦）
- `previewSlideChanged` 在编辑器为 firstResponder 时直接返回，渲染/预览重载触发的 slidechanged 不再移动编辑器光标和大纲选中行
- 备注回写 `AppModel.applyNote` 改走 `applyTextReplacementPreservingCaret(..., quiet: true)`：整篇替换期间 `suppressEditorSideEffects` 跳过 completion/highlight/render/HUD 刷新，只保留自动保存调度；不再形成「备注输入 → 整篇重写 → render → updateHUD → 覆盖备注」回环
- 输入防抖进一步放宽：render 300ms→450ms、highlight 180ms→340ms，降低分屏输入时主线程抢占
- 新探针 `SD_SMOKE_INPUTSTABLE`：HUD 备注编辑中输入 XYZ 后强制 updateHUD，内容仍在且仍是 firstResponder；编辑器演讲态强制 renderToPreview 后光标位置不变；`INPUTSTABLE_OK: true`；未跑全量回归

### v0.34.0 · 精简「插入」菜单：Reveal 组件按分类折叠为子菜单
- 原「Reveal 功能」把 80+ 条目平铺成一长列；现改为二级分类子菜单（动画/背景/布局/图片排版/媒体嵌入/公式图表代码/全局配置/Marp 语法等）
- 去掉与「插入」顶层重复的基础项（分页符、垂直子页、演讲者备注、Mermaid、代码块、公式块）；保留 visibility hidden/uncounted 等独有项
- 条目新增 toolTip 说明；斜杠菜单和速查表仍保留全量搜索入口
- 未跑全量回归

### v0.33.0 · 斜杠菜单新增「演示配置」子菜单
- 斜杠菜单新增「演示配置 ▸」：代码高亮主题、4:3/竖屏画幅、方向键 split、高级配置模板、视差背景、RTL/shuffle/loop、data-state、Auto-Animate 开关、打开演示设置…
- 新增 `AppModel.showPresentationSettings()` / `SettingsWindowController.selectPresentationTab()`；清理重复的 `vertical-slide` 速查条目
- 单测校验重复条目已移除；未跑全量回归

### v0.33.0 · 设置「演示」页下拉选项本地化
- SettingsWindow 演示页所有下拉框（导航模式/换页速度/页码显示位置/代码高亮主题/画幅比例/方向键模式）显示本地化中文/英文标签；`representedObject` 保留原始配置值，写入 frontmatter 不受影响
- 单测 `testSettingsPopupLabelsLocalized` 验证中英切换与原始值映射
- 未跑全量回归

### v0.32.0 · 剩余三项：方向键 split 模式、Overview 文本筛选、PDF 原生逐帧片段导出
- `arrowMode: split`（frontmatter/设置中心/补全/速查片段）：←/→ 仅控制当前页 fragment，↑/↓ 忽略 fragment 直接翻页
- Overview 模式输入任意文字即可按标题/正文过滤幻灯片，Backspace 删字、Esc 清空筛选（再按 Esc 关闭总览），顶部显示筛选提示
- PDF 片段分页导出改用 Reveal 原生 `availableFragments().next` + `Reveal.next()` 逐帧推进并截图，正确还原 fade-out / current-visible 等状态语义
- 未跑全量回归

### v0.32.0 · 设置中心新增「演示」高级配置页
- 设置窗口新增「演示 / Presentation」页签：导航模式、换页速度、页码范围、代码高亮主题、画幅比例（16:9/4:3/9:16）、鼠标滚轮、循环、进度条、自动播放媒体
- 修改写入当前文档 frontmatter（`EditorWindowController.applyDeckConfig` / `deckConfigString`），复用撤销与自动保存；PDF 模式不修改
- 未跑全量回归

### v0.32.0 · 画幅适配（4:3 / 竖屏 / 自定义 width/height）
- `MarkdownDeck.aspectRatio` 从 frontmatter `width`/`height` 计算（默认 16:9，限制 0.25–5）
- 编辑器预览画布约束改为动态 `canvasAspectConstraint`，`renderToPreview` 开始时按文档画幅更新；PDF 仍固定 16:9
- 导出快照裁剪比例按当前画幅计算，不再硬编码 9/16
- 速查表新增 `config-aspect-4x3`、`config-aspect-portrait`；frontmatter 自动补全新增 `width:`/`height:` 及中文说明
- 单测覆盖画幅计算与新条目；未跑全量回归

### v0.32.0 · 收尾批次：质检/隐藏导出/触屏滑动/zoom 保护/配置片段
- DeckPreflight：检查 `<video>/<audio>/<source>` 与 `data-background-video` 本地文件缺失；在线背景 iframe 提示；hidden/uncounted 页面 info 提示
- 导出 PDF/PNG/PPTX 与 PDF 片段分页时跳过 `data-visibility="hidden"` 页（先生成图的 hidden 页不再输出）
- RevealZoom：演示模式点击前进时跳过含 Alt/Ctrl/Meta/Shift 修饰键的点击，避免与 Alt+点击缩放冲突
- 局域网分享页加入触屏左右滑动切换（左滑 next / 右滑 prev，并暂停跟随主讲）
- 速查表新增 `data-state`、`config-misc`（rtl/shuffle/loop）片段；单测覆盖
- 未跑全量回归

### v0.32.0 · data-visibility="hidden" 支持（不破坏编辑索引）
- 模板强制 `showHiddenSlides: true`，保留 hidden section 在 DOM 中，使 flatMap/编辑索引/大纲对齐不破坏；非编辑预览下用 CSS 隐藏，并包装 `Reveal.next/prev/left/right/up/down/slide` 在演示时跳过 hidden 页（编辑预览内仍可显示并编辑 hidden 页）
- navStateJS 增加 `hDisp/hDispTotal`（排除 hidden/uncounted 的横向计数值），HUD 详情显示「横向 2/2」等正确计数
- 速查表/斜杠菜单新增「本页隐藏（hidden）」片段；单测覆盖 catalog id 与模板标记
- 探针 `SD_SMOKE_HIDDEN`：A/hidden B/C 三页，`sections:3 hiddenSections:1`，演讲中从 A 按下一步直接跳到 C，`HIDDEN_OK: true`；未跑全量回归

### v0.32.0 · PDF 导出支持「每个动画片段单独一页」
- 新增导出菜单「导出 PDF（每个动画片段单独一页）…」/ "Export PDF (One Page per Fragment)…"，对应 `EditorWindowController.presentExportPDFWithFragments()` 与 `exportSlides(..., separateFragments: true)`
- 导出时临时关闭 edit-preview 强制全显示，按每个 slide 的 fragment 数输出初始页 + 每显示一条片段一页；writeExport 支持 `pageSlideMap`，让含备注/书签的 PDF 注释与标题对应正确 slide
- 探针 `SD_SMOKE_FRAGPDF`：2 页 deck（第 1 页 2 个 fragment + 第 2 页 0 个）导出 4 页 PDF，`FRAGPDF_OK: true`；未跑全量回归

### v0.32.0 · 演讲者 HUD 增加「?」快捷键帮助按钮
- HUD 导航行右侧新增 `?` 按钮（与方向罗盘同高），点击直接打开「演讲快捷键」弹窗，不用进菜单找
- 中英随系统语言；未跑全量回归

### v0.32.0 · 代码高亮主题切换（monokai / zenburn）
- 模板给 highlight.js 样式表加 `id="hljs-theme"`，`load` 读取 frontmatter `codeTheme`（monokai/zenburn，非法值回落 monokai）并切换样式
- 速查表新增 `config-code-theme`；frontmatter 自动补全新增 `codeTheme:` / 值候选 monokai、zenburn 及中文说明
- 单测覆盖新增 id 与模板 link 存在；未跑全量回归

### v0.32.0 · 高级配置条目 + frontmatter 自动补全
- 速查表「全局配置」新增 `config-advanced`（navigationMode / mouseWheel / loop / transitionSpeed / showSlideNumber / progress）与 `config-parallax`（parallaxBackground*）片段
- frontmatter 自动补全新增键：navigationMode、transitionSpeed、mouseWheel、loop、progress、showSlideNumber、autoPlayMedia、preloadIframes、autoAnimateDuration、autoAnimateEasing、autoAnimateUnmatched；并补齐值候选（default/linear/grid、fast/slow、all/speaker/print 等）
- 对应键的中文友好标签纳入 `friendlyCompletionTitle`
- 单测覆盖新增 id 与 frontmatter 补全；未跑全量回归

### v0.32.0 · 媒体嵌入片段（视频/音频/iframe）
- 速查表新增「媒体嵌入」分类与 4 个条目：本地视频、静音循环自动播放视频（data-autoplay）、本地音频、内容区 iframe
- 斜杠菜单新增「媒体嵌入 ▸」子菜单（中英双语随系统语言）
- 单测覆盖新增 4 个 id；未跑全量回归

### v0.32.0 · Auto-Animate 高级属性接入
- 速查表 / 斜杠菜单「本页动画」新增 `data-auto-animate-duration`（时长）、`data-auto-animate-easing`（缓动曲线）、`data-auto-animate-unmatched="false"`（关闭未匹配元素淡入淡出）三个片段
- RevealCatalog 对应 id：`auto-animate-duration`、`auto-animate-easing`、`auto-animate-unmatched`
- 单测覆盖新增 3 个 id；未跑全量回归

### v0.32.0 · P0 可见性：支持 data-visibility="uncounted"
- `Slide.visibility/isHidden/isUncounted` + `MarkdownDeck.countedPageInfo(for:)`：uncounted 页正常播放但不计入页码总数
- 演讲者 HUD 页码与顶部演示栏页码改用 countedPageInfo；速查表/斜杠菜单新增「本页不计数（uncounted）」片段
- 单测 `testUncountedSlidePageInfo`（36+1 全部通过）
- `hidden` 暂不接入：Reveal 初始化会直接移除 hidden section，导致 `flatMap`/slidechanged 的幕演页索引错位；需要专门做「编辑库索引 ↔ Reveal 播放索引」映射后再开放，避免半吊子支持。未跑全量回归

### v0.32.0 · P0：补全 10 种 Fragment 效果、修 Shift+方向键被吞、演讲快捷键速查 + 背景属性片段
- Fragment 速查/斜杠/右键「文字出现方式」补齐 Reveal 支持的 10 个效果：`shrink`、`fade-in-then-out`、`fade-in-then-semi-out`、`semi-fade-out`、`highlight-blue`、`highlight-green`、`highlight-current-red/blue/green`、`current-visible`（RevealCatalog 新增条目）
- 修复 Markdown 演示中 Shift+←/→ 被 PDF 帧翻页拦截吞掉：`AppModel.shouldInterceptFrameShift(isPDF:keyCode:)` 仅在 PDF 时拦截，Markdown 放行给 Reveal 跳首/尾页
- 新增「帮助 → 演讲快捷键…」原生弹窗，列出幕演实际按键（含 Alt+方向跳过片段、垂直子页 ↑/↓、B/W/F/L/P/Z 等），避免 Reveal `?` 帮助显示冲突的默认键位
- 背景速查/斜杠菜单补 `data-background-opacity`、`data-background-size`、`data-background-position`、`data-background-repeat`、`data-background-video` 多源（mp4/webm）
- 单测 36/36（新增 `testAdditionalFragmentCatalog` 含 10 fragment id、背景 id、Shift 拦截判定）；未跑全量回归

### v0.32.0 · 新增「垂直子页」插入命令（--）
- 斜杠菜单 / 右键插入新增「垂直子页（当前页下方）」/「Vertical Sub-slide」，插入 `\n--\n\n` 并定位到子页正文
- 顶部「插入」菜单新增「垂直子页 --」/「Vertical Sub-slide --」；速查表新增 `vertical-break`（分页与备注）条目
- 斜杠搜索关键词补齐：子页 / vertical / sub-slide / subslide / subpage / vslide
- `MarkdownEditing.verticalSlideBreak()`；单测 `testVerticalSlideSnippet`（4+31 全部通过）；探针 `SD_SMOKE_VSLIDE`：`hasSep=true slides=2 vertical=1`；未跑全量回归

### v0.32.0 · 演讲者 HUD 导航提示（方向罗盘 + fragment 进度 + 下一步预览）
- 演讲者 HUD 在下一页预览标题行加入 ← ↑ ↓ → 方向按钮（按 `Reveal.availableRoutes()` 点亮/禁用，可点击走 `Reveal.left/right/up/down()`），下方显示当前位置（横向/垂直层）+ `●●○ 2/3` fragment 进度 + `Alt+方向键跳过片段` 提示
- 上一页/下一页按钮文案随动作动态变化：「下一条片段 1/2」「撤回上一条片段」「↓ 下一垂直子页」「↑ 上一垂直子页」「演示结束」等；碎片未显示完时下一预览标题显示「下一步：片段 1/2」
- 下一页预览（方案 B）：`nextView` 关闭编辑全显示，按真实下一步渲染 —— 有未显示片段时显示当前页并只亮起 `visible+1` 条片段；否则显示下一张/下一垂直子页；片段显示完/垂直子页只读 DOM 切换 `.visible`
- 新增 `HUDRouteState` + `RevealJSBridge.navStateJS()`；`onSlideChanged/onFragmentChanged/updateHUD` 后刷新状态；`hud.onDirection` 接到 `navigatePresentation(direction:)`
- 探针 `SD_SMOKE_HUDNAV`：`HUDNAV_OK: true` —— INIT flat0 frag0/2 下一步片段1/2 + nextView fv=1/2；点 → 后 frag1/2；frag2/2 后 nextView h=1 fv=2/2；进入垂直栈 1/2 D=true 显示「↓ 下一垂直子页」；垂直子页 2/2 U=true；无 Auto Layout 冲突；未跑全量回归

### v0.32.0 · 修复右键「设为逐条出现」多行/列表选择动画错误 + 动画全量核对
- 根因：`fragmentSelection` 把整段选中文本（含多行/列表）整体塞进单个 `<span class="fragment ...">`，列表标记被吞进 span，Markdown 结构被破坏，动画只作用于一个坏掉的块
- 修复：多行或整行块选择改为逐行包裹并保留列表标记/引用/标题前缀（`- <span class="fragment fade-up">item</span>`）；单行行内选择保持原内联包裹；替换后选中范围同步调整
- 动画核对：9 种效果类（fade-up/down/right/left、zoom-in、grow、strike、highlight-red、fade-out）与 Marp 的 `*` 分步列表（li.fragment）共存于 autoScaling 包装下仍能逐条推进：`n=11 steps=11 allShown=true marpLi=2 spans=9`
- 探针 `SD_SMOKE_ANIM2`：右键多行列表选择后 buffer 为 `- <span class="fragment fade-up">item1</span>` / `item2`，预览 li 分别为 item1:1/item2:1，MarpA/MarpB:1，selectword 1；未跑全量回归

### v0.32.0 · 修复输入被打断（语法高亮/渲染在 IME 组合期间干扰）
- 根因：`onTextChanged` 每次按键同步调用 `MarkdownHighlighter.apply`，对整篇文本执行 `addAttribute(.font/.paragraphStyle/.foregroundColor)`；既在中文输入法 marked text 组合期间改字体/属性导致候选被提交/打断，又让大文档每次按键卡顿
- 修复：高亮改为 180ms 防抖异步执行，`MarkdownHighlighter.apply` 遇到 `hasMarkedText()` 直接跳过（组合结束后再高亮）；渲染也改为跳过 marked text 组合期，每 220ms 重试直到组合结束再渲染
- 探针 `SD_SMOKE_MARP25`：模拟插入 `abc` + marked text「ni」组合，`afterInsert=true`、`before=true after=true`、最终文本保留 abc；未跑全量回归

### v0.32.0 · 斜杠/补全内容随系统语言自动切换（中/英）
- `MarkdownEditing.friendlyCompletionTitle` 全量改为 `L10n.t(中文, English)` 双语映射：换页动画、页码格式、公式、class、frontmatter 快捷片段、主题说明等
- `RevealCatalog.categories/entries` 由 `static let` 改为计算属性，避免首次访问时把 L10n 结果固化；切换语言后由 `refreshLocalizedChrome()` 清斜杠缓存即时重建
- 探针 `SD_SMOKE_MARP24`：zh 下「淡入 · fade / Gaia · 暖米色（gaia）/ 左侧分屏背景（左图右文）」，en 下「Fade · fade / Gaia · warm cream (gaia) / Split background: left 40%」
- 单测同步更新（系统中文环境下通过）；未跑全量回归

### v0.32.0 · 补全值也显示中文说明（换页动画/页码/公式/frontmatter 片段）
- `friendlyCompletionTitle` 补齐：transition（淡入/平移/缩放/凸面/凹面/无动画）、slideNumber 格式（当前页/总页数等）、katex/mathjax、lead、以及 frontmatter 快捷整行片段（主题/换页/页码/自动缩放/Marp 标题分页/公式）；插入仍是原值
- 单测覆盖与探针 `SD_SMOKE_MARP23`（定向验证，未跑全量回归）

### v0.31.0 · 修复斜杠命令面板不跟随主题（暗色下白底看不清）
- `CompletionPopup` 改用 `CompletionContainerView`：`wantsUpdateLayer` + `updateLayer()` 每次按当前 effectiveAppearance 解析 `windowBackgroundColor/separatorColor`，外观变化时（`viewDidChangeEffectiveAppearance`）自动重绘；不再在 init 时缓存浅色 CGColor
- `show`/`update` 时同步 `panel.appearance = NSApp.appearance` 并刷新容器与表格；候选标题明确使用 `.labelColor`、副标题 `.secondaryLabelColor`
- 探针 `SD_SMOKE_MARP22`：暗色模式下打开斜杠面板，`dark=true bgLum=0.20 titleLight=true visible=true`

### v0.30.0 · 上下文感知斜杠命令
- 新增 `MarkdownEditing.contextualSlash` + 编辑器 `.contextualSlash` 会话：输入 `/` 时按光标前内容智能给出可插入项
  - frontmatter 值位置：`theme: /ga` → 主题候选（gaia/default/uncover…）；`transition: /fa` → fade/slide…；`paginate`/`autoScaling` → true/false；`headingDivider` 1–6；`slideNumber` 页码格式；`math` katex；`class` lead
  - frontmatter 空行 `/` → frontmatter 快捷整行片段（theme/transition/paginate/autoScaling/marp/headingDivider/slideNumber/math），按输入过滤
  - Marp 指令注释：`<!-- _transition: /fa -->` → 值候选并保留 `-->`/空格；`<!-- /` → 常用指令快捷插入（自动补 `_class: lead -->`、`_transition: fade -->`、`_backgroundColor: … -->`、`autoScaling: true -->`、header/footer）
- 主题补全候选显示人话名称（Gaia · 暖米色（gaia）、Uncover · 炭黑（uncover）等）
- 单测 `testContextualSlash`；探针 `SD_SMOKE_MARP21`（未跑全量回归，按哥要求只做定向验证）

### v0.29.0 · 斜杠/补全文案改成用户看得懂的话
- 斜杠菜单「Marp 语法」与速查表标题去掉原始语法符号，改为可读名称（如「左侧分屏背景（左图右文）」「标题自动适配（一行内缩小）」「仅本页专属样式」「页眉与页脚（显示在页面上）」），具体语法写在副标题说明里
- 自动补全候选新增友好显示标题：`_autoScaling` →「仅本页自动缩放 · _autoScaling」、`backgroundColor` →「背景色（后续页生效）· backgroundColor」、true/false →「开启（true）/ 关闭（false）」，插入内容仍是原语法
- Marp 指令补全副标题提示「下划线开头仅当前页」/「true=开启 false=关闭」
- 单测 `testMarpFriendlyLabels`；探针 `SD_SMOKE_MARP20`

### v0.28.0 · 斜杠命令与自动补全同步 Marp 新特性
- **斜杠菜单**新增「Marp 语法」子菜单：分屏背景（left/right 40%）、整页 ![bg]、多图/vertical 背景、分步列表（* 与 1)）、fit 标题、本页 autoScaling、style scoped、_class/_backgroundColor/_transition、header/footer 指令
- **速查表/插入目录**同步新增 14 条 Marp 语法条目（RevealCatalog 新分类「Marp 语法」）
- **补全**：frontmatter 新增 `autoScaling: true/false`；Marp 指令补全新增 `autoScaling` / `_autoScaling`（键与 true/false 值）；主题补全已含 default/gaia/uncover；`![bg ...](...)` 复用图片路径补全
- 斜杠别名补充 marp / 分屏 / 自动缩放 / 作用域 / 指令
- 单测 `testMarpCompletionCatalogUpdated`；探针 `SD_SMOKE_MARP19`

### v0.27.0 · 推荐项一次性收尾：分享页开关/观看人数 + 可编辑 PPTX + 智能备注/版式建议
- **分享页交互**：注入悬浮按钮「跟随主讲：开 / 已暂停 · 点击跟随」，暂停后可手动翻页，恢复时立即同步；显示「观看 N 人」（服务端按 12 秒内活跃的 viewerId 统计）
- **PPTX 可编辑文字**：新增 文件 → 导出 → **导出 PowerPoint（可编辑文字）…**；纯 Swift 生成原生文本框（标题 + 内容/要点/代码行），不再只放图片；深色主题自动用深底浅字
- **智能备注草稿**：文件 → 导出 → **生成演讲备注草稿…**，按每页标题/要点/段落生成本地备注草稿并复制到剪贴板（已有备注保留）
- **智能版式建议**（合入导出前体检）：文字较多（>180 字）、要点较多（>6 条）、标题较长（>24 字）
- 探针：MARP16（viewers 1→2、跟随按钮/暂停/观看人数）、MARP17（可编辑 PPTX 标题/要点/无图片）、MARP18（草稿 + 三条版式建议）

### v0.26.0 · 导出前体检增加版式检查（字号过小 / 对比度过低）
- `PreviewWebView.typographyIssues`：在渲染后的页面上检查每页文字字号（<14px 警告）和文字/背景对比度（<3:1 警告），排除备注/header/footer/背景面板
- 「导出前体检…」改为异步汇总：基础检查（空页/缺图/坏链接/重复标题/溢出）+ 版式检查一起弹窗
- 探针 `SD_SMOKE_MARP15`：8px 小字与灰底灰字（1.1:1）均检出，MARP15_OK=true

### v0.25.0 · 局域网分享页跟随主讲翻页
- 新增 `LANShareState` 线程安全状态与 `/s/<token>/state` JSON 端点；分享页注入轮询脚本（1s）调用 `Reveal.slide(index, 0)` 自动跟随主讲当前页
- 编辑器 `preview.onSlideChanged` 实时更新分享状态；分享弹窗提示「页面会跟随主讲翻页」
- 探针 `SD_SMOKE_MARP14`：启动带状态服务，`/state` 返回 `{"index":1}`，页面含 `fetch('state')` 跟随脚本，MARP14_OK=true

### v0.24.0 · 局域网分享页（手机/电脑浏览器直接看）
- 新增 `LANShareServer`（Network.framework，临时端口 + 64 位 hex 随机访问令牌路径 `/s/<token>/`，只读 GET/HEAD，404 其余路径，最多 24 并发连接，无缓存/no-referrer/noindex 响应头，`stop()` 立即失效）
- 文件 → 导出 → **分享到局域网…（手机浏览）**：现场把当前 deck 导出为单文件 HTML 并通过局域网提供；弹窗显示 QR 码 + 所有本机局域网 URL（含令牌），「停止分享」关闭服务
- 探针 `SD_SMOKE_MARP13`：临时端口起服务，带令牌路径返回 `LAN OK`、无令牌根路径返回 `Not Found`、token 长度 64、本机 IPv4 可用

### v0.23.0 · 导出前体检（Preflight Check）
- 新增 `DeckPreflight`：导出前检查幻灯片空页、本地图片缺失（含背景图/分屏背景）、本地链接目标缺失、重复标题、内容溢出，并输出定位到页的清单
- 文件 → 导出 → **导出前体检…**：弹窗显示通过或 N 项问题（❌/⚠️/ℹ️ + 第 N 页 + 说明）
- 探针 `SD_SMOKE_MARP12`：fixture 同时检出缺图、坏链接、溢出、重复标题、空页 5 项，MARP12_OK=true

### v0.22.0 · 内置 Marp 风格主题 default / gaia / uncover
- 新增 3 套内置主题 CSS（`Assets/SlideView/reveal/theme/{default,gaia,uncover}.css`）：
  - `default`：白底、蓝色标题与链接、浅灰引用块/代码块
  - `gaia`：暖米色底、深蓝标题、暗红强调、橙色链接
  - `uncover`：炭黑底、白色粗标题、珊瑚橙强调
- `theme: default/gaia/uncover` 不再映射到 white/beige/night，直接使用内置主题；主题列表展示名称/描述/色块，light/dark 缩略图与 mermaid 主题判定同步
- 主题 CSS 带 `/* @theme name */` 元数据，可被 `@import` 继承与单文件 HTML/导出复用
- 测试更新为 `theme: gaia` → `gaia`；探针 `SD_SMOKE_MARP11`：gaia 计算背景 rgb(255,248,231)、正文 rgb(59,59,59)、标题 rgb(31,58,95)，三主题与列表存在

### v0.21.0 · 单文件 HTML 同步 fitting header 与自动缩放
- `StandaloneHTMLExporter` 内嵌 `fitHeadings()` 与 `applyAutoScaling()`：导出后的单文件 HTML 与 App 内一致支持 `# <!-- fit -->` 标题自动缩小和 `autoScaling: true` 内容缩放，并在 resize 时重新适配
- 探针 `SD_SMOKE_MARP10`：导出单文件 5.2MB，含 marp-fit/applyAutoScaling/fitHeadings；真实浏览器打开验证 `ready=true slides=2 fit=true fs=49 zoom=0.362628`

### v0.20.0 · P2 深化：Marp fitting header（`# <!-- fit -->` 自动缩放标题）
- 标题行内 `<!-- fit -->`（`# <!-- fit --> 长标题`）转成 `<hN class="marp-fit">` 并由模板 JS 测量 `scrollWidth` 后按比例缩小字号（最小 18px），一行放得下
- 模板新增 `window.Muyan.fitHeadings()`，加载后与窗口 resize 时调用；`.marp-fit { white-space: nowrap }`
- 修复 `inlineMarkdownHTML` 在 cmark SOURCEPOS 模式下未剥离 `<p data-sourcepos=…>` 的问题（同时改善 header/footer/fragment 列表内联）
- 单测 `testMarpFitHeading`；探针 `SD_SMOKE_MARP9`：fit=true fs=33 w=960 无原始 fit 文本

### v0.19.0 · P2 深化：PPTX 嵌入演讲者备注
- PPTX 现在为有备注的页生成标准 notes 部件：`ppt/notesMasters/notesMaster1.xml` + `theme2.xml` + `ppt/notesSlides/notesSlideN.xml` 及对应 rels；presentation 增加 `notesMasterIdLst`，slide rels 增加 notesSlide 关系，[Content_Types] 增加 override
- 备注按段落写入 `<a:t>`（支持多行、XML 转义），编辑器导出的 PPTX 自动携带当前页备注
- 探针 `SD_SMOKE_MARP8`：2 页带备注 PPTX，`unzip -p` 读取 notesSlide1 含“PPTX 备注一”；MARP8_OK=true；unzip -t 与全量 XML 解析通过

### v0.18.0 · Marp P2 完成（PPTX / 分段列表 / 自动缩放 / 模板分享）
- **PPTX 导出**：纯 Swift 生成 16:9 `.pptx`（PNG 每页 + 最小 OOXML 主题/母版/版式/关系，无第三方依赖，可用 `unzip -t` 验证；PowerPoint/Keynote/LibreOffice 可打开）；文件 → 导出 → 导出 PowerPoint（PPTX）…
- **分段列表**：`* item` / `1) item` 自动转为 Reveal `<ul>/<ol class="marp-fragment-list">` + `<li class="fragment">`，支持行内 Markdown、跳过代码围栏；支持全局/局部 `autoScaling` 指令
- **文字自动缩放**：frontmatter `autoScaling: true` 或幻灯片 `<!-- autoScaling: true -->`；渲染后 wrap 内容并按高度/宽度等比缩放（`.marp-autoscale`，范围 0.35–1），避免溢出
- **模板分享**：文件 → 导出 → **导出当前主题 CSS…**（输出解析后的主题 CSS，带 @import 继承），可与设置中的「导入 CSS…」配合分享；`.github/workflows/ci.yml` 已存在（macOS CI：swift test + release build + 回归）
- 新增单测 `testMarpFragmentLists`（30 项总数：MuyanTests 26 + Core 4）
- 探针 `SD_SMOKE_MARP6`：frag=4 ul=1 ol=1 wraps=2 zooms=[1,0.35] themeOK=true；`SD_SMOKE_MARP7`：PPTX 4.4MB zip magic=true；unzip -t/XML 解析通过

### v0.17.0 · Marp 借鉴 P1 收尾（批量导出 + CLI）
- **CLI 模式**（`Muyan export <input.md> [--format html|notes|all] [--out <path>]`，启动 AppKit 前处理，无需窗口）：
  - `html` 单文件 HTML；`notes` 备注 TXT；`all` 两者都出；`--out` 可给文件或目录
  - `--help` 输出用法
  - 新增 `MarkdownExports` 共享纯文本备注导出（App / CLI 共用）
- **App 批量导出**：文件 → 导出 → **批量导出到文件夹…** 一次生成 standalone HTML、备注 TXT、PDF handout（含备注+书签）、PNG 图片序列（`<base>-images/`）
- 探针 `SD_SMOKE_MARP5`：批量导出 4 类产物全部通过（html>1MB、notes 含备注、PDF 2 页、PNG 2 张）
- 回归新增 CLI 检查（html + notes）

### v0.16.0 · Marp 借鉴 P1（第四批：主题 @theme 元数据 + 继承）
- 主题文件支持 `/* @theme Name */` 元数据：主题列表中显示自定义主题名（无元数据回退文件名首字母大写）
- 主题继承：支持 `@import 'base'` / `@import-theme 'base'` / `@import url('x.css')` 递归内联，带循环保护；Marp 内置名 `default/gaia/uncover` 自动映射到 `white/beige/night`
- 自定义内置入：需要解析继承的主题在预览加载时注入解析后的 CSS（`config.__themeCSS` → `<style id="sd-theme">`），单文件 HTML 导出同样使用解析后的 CSS
- 探针 `SD_SMOKE_MARP4`：子主题继承父主题后计算样式 bg=rgb(1,2,3)、color=rgb(4,5,6)、元数据标题=ProbeChild、@import 已内联移除

### v0.15.0 · Marp 借鉴 P1（第三批：PDF 演讲备注 + 书签大纲）
- PDF 导出新增 **导出 PDF（含演讲备注与书签）…**：每页有备注时添加 PDF 文本注释（Speaker Notes），并生成以页标题（首个 h1–h6）为标签的 PDF 书签大纲
- `exportSlides(asPDF:includeNotes:)` 可选参数；原有导出不带备注的入口保持行为不变
- 探针 `SD_SMOKE_MARP3`：2 页 PDF，outline=2，首页注释含“第一页的演讲备注”，书签标题=第一页标题

### v0.14.0 · Marp 借鉴 P1（第二批：单文件 HTML 导出）
- 新增 `StandaloneHTMLExporter`：把 Reveal.js、当前主题 CSS、highlight CSS、KaTeX（含字体 base64 内嵌）、Mermaid、notes/zoom/search 插件全部内联为一个自包含 HTML 文件；附带 Marp 模板样式（header/footer/分屏背景/lead/缩进等）
- 支持单文件 HTML 里渲染幻灯片 HTML、notes、meta、vertical 堆叠；自动初始化 Reveal 并渲染 KaTeX 公式与 Mermaid
- 文件 → 导出 → **导出单文件 HTML…**；可在任意现代浏览器离线打开，无需幕演或网络
- 探针 `SD_SMOKE_MARP2`：导出体积约 5.2MB，`Reveal.initialize`/标题/header/内嵌 KaTeX 字体/无外链 `reveal.css`/`reveal.js`/`katex/dist` 全部通过
- 浏览器真实打开验证：`file:///tmp/muyan_standalone.html` → Reveal ready=true, slides=1, h1=单文件测试, marp-header=true

### v0.13.0 · Marp 借鉴 P1（第一批：背景图语法 + scoped 样式 + 备注导出）
- **背景图语法**：`![bg](url)` 单图走 Reveal 原生 `data-background-image` + `cover/contain/auto/百分比`；`![bg left:40%]` / `right` 分屏背景生成 `.marp-bg-pane` + `--marp-split`，内容自动避让；多图 `![bg](a) ![bg](b)` 全屏 flex 排列；`vertical` 纵向排列；代码围栏内不解析
- **`<style scoped>`**：提取作用域样式，自动加唯一 `marp-scope-N` class 并把选择器前缀为 `.reveal section.marp-scope-N …`，不污染其他页；`section.xxx` 选择器特殊处理
- **导出演讲备注（TXT）**：文件 → 导出 → 导出演讲备注（TXT）…，输出每页备注稿（Marp `--notes` 风格）
- 新增单测：无 `marp: true` 兼容、背景图三种形态、scoped 作用域；测试总数 29（MuyanTests 25 + Core 4）
- 新增探针 `SD_SMOKE_MARP1`：分屏背景 + scoped + header + 备注导出

### v0.12.0 · Marp 借鉴 P0（指令子集 + 补全 + 诊断 + 溢出检测）
- 新增 `docs/MARP_BORROW_PLAN.md`（P0/P1/P2 路线图）与开发前备份
- **Marp 风格指令子集**（`MarkdownPipeline`）：
  - 全局 frontmatter：`marp`、`theme`（`default/gaia/uncover` → `white/beige/night` 映射）、`paginate`、`header`、`footer`、`headingDivider`、`style`、`math`
  - 幻灯片局部注释：`_class`/`class`、`_backgroundColor`/`backgroundColor`、`_backgroundImage`/`backgroundImage`、`_backgroundSize`、`_backgroundPosition`、`_backgroundRepeat`、`_transition`/`transition`、`_header`/`header`、`_footer`/`footer`；支持单行/多行 YAML 与单引号/无引号 `#hex` 颜色
  - 局部非下划线指令延续后续页，下划线为仅当前页；`headingDivider` 自动按标题级别分页（跳过代码围栏）；`header`/`footer` 注入 `.marp-header`/`.marp-footer`（模板新增样式与 `.lead` 居中）；`style` 注入全局 CSS；新增内联正文中的 Marp 指令注释提取（移出正文不进备注）
- **补全**：frontmatter 补全扩展 Marp 全局键与值（`paginate`/`marp`/`math`/`headingDivider`、Marp 主题别名）；HTML 注释中 Marp 指令键/值补全（`_class:`、`_backgroundColor:`、`_transition:` 等），复用 `CompletionPopup`
- **诊断**：未知主题、重复全局指令、`headingDivider` 非法级别、未知 `_` 前缀 Marp 指令、非法 `transition`；新增**幻灯片内容溢出检测**（渲染后 JS 测量 `Reveal.getSlides()` 尺寸，超出安全区加入 `⚠` 诊断并定位页首行）
- 验证：`swift test` 26/26（新增 4 个 Marp 单测）；`SD_SMOKE_MARP0`：`slides=2 theme=beige slideNumber=c/t meta0=[class=lead, data-background-color=#123456] header=true overflow=[1] diag=1`；回归新增 MARP0 探针

## 2026-12-16

### v0.11.9 · PDF 演讲保留侧边栏大纲
- 修复 PDF 进入演讲模式时 `leftPane?.isHidden = isPDFMode` 把整个左侧栏隐藏的问题
- PDF 演讲时左侧保留紧凑大纲/页面侧边栏（宽 168、隐藏 Markdown 源码面板、全高显示），右侧 HUD 与中间预览不变；点击大纲条目仍跳页
- `applyPresentationResponsiveLayout` / `windowDidResize` 在 PDF 演讲时保持侧边栏 168（不再误走 236 编辑布局）
- 退出演讲恢复 PDF 编辑布局（侧边栏 236，`setPreviewOutlineSidebar(false)`）
- 验证 `SD_SMOKE_PDFPRESENTSIDE`：演讲中 leftHidden=false previewHidden=false sideHidden=false outlineHidden=false outlineW=168 rows=3 splitX=206 preview=675x685；退出后 splitX=274 outlineW=236

## 2026-12-16

### v0.11.8 · 安全加固（P1 + 指针颜色校验）
- `PreviewWebView` 导航白名单（`WKNavigationDelegate.decidePolicyFor`）：仅允许 staged 模板及资产目录 `file://`、`about:blank`、`muyan-pdf://` 与 HTTP(S) 子 frame（背景 iframe）；主 frame 外链改为 `NSWorkspace.open` 并取消导航，防止恶意 Markdown/链接替换预览 UI
- `PDFSchemeHandler`：只服务当前打开的 PDF（`setAllowedPDF` 白名单，`open`/`openPDF` 更新）；`w` 限制 320–2400（split 渲染上限 4800）；split 仅接受 off/notesRight/notesLeft/notesTop/notesBottom
- 手机遥控：
  - API 认证只接受 `X-Muyan-Token`、`Authorization: Bearer` 或 `HttpOnly; SameSite=Strict` cookie，**不再接受 `?t=` URL query**
  - 配对/轮换响应下发 HttpOnly cookie；手机页面改用 `muyan_paired` 标记 + 同源 cookie，不再把 token 存 localStorage / URL
  - `RemoteControlServer` 跟踪活动连接（上限 32）、`stop()` 取消所有连接；移除 SSE `Access-Control-Allow-Origin: *`，API 响应加 `Cache-Control: no-store` / `X-Content-Type-Options: nosniff`
  - 旧手机需重新输入 6 位配对码（旧 token/cookie 方式不兼容）
- `importPointerConfig` 校验 `color`/`borderColor` 必须为 `#RRGGBB` 或 `#RRGGBBAA`
- 验证：`SD_SMOKE_SECURITY`：PDF allowlist none=false/pdf=true/other=false，clampHi=2400/clampLo=320；导航 template/asset=allow、outside/webMain/link=deny、iframe/pdfScheme=allow；远端实测 header=200/cookie=200/query=401/old=401/new=200；`bash Scripts/regression.sh` PASS=14 FAIL=0

## 2026-12-16

### v0.11.7 · 编辑器自动补全（P0+P1+P2）
- 新增 `CompletionPopup` 光标旁浮动候选面板（非激活、不抢焦点、↑/↓/Tab/Enter/Esc、鼠标点击）
- P0 斜杠命令输入过滤：
  - 任意光标位置输入 `/` 弹出命令候选，继续输入中文/英文关键词实时过滤（含 table/image/code/note 等别名），默认显示常用前 40 条
  - 选中后删除整段 `/query` 并从原位置执行插入/命令
- P1 frontmatter 自动补全：
  - 在 YAML 内输入键前缀或 `theme: ` / `transition: ` / `slideNumber: ` 自动弹出候选，不再需要 ⌥Esc（仍保留 ⌥Esc）
  - 修复 `frontmatterCompletions` 在最后一行行尾 caret 等于 `bodyStart.location` 时返回 nil 的边界问题
- P2 上下文补全：
  - 代码围栏 ``` / ~~~ 行自动提示常见语言（swift/python/js/...），仅开围栏行触发
  - `![](` 自动提示 `assets/` 与文档目录图片；`[…](` 提示同目录其他 `.md` 文件
- 定向验证 `SD_SMOKE_AUTOCOMPLETE`：
  - FRONTMATTER session=frontmatter visible=true count=1 → 接受后 theme: white / session=none
  - CODE_FENCE session=code visible=true count=1 → 接受后 ```swift / session=none
  - PATH session=path visible=true count=1 → 接受后 assets/cover.png / session=none
  - SLASH_FILTER session=slash visible=true count=1（/表）→ 接受后插入表格且 /表 已移除

## 2026-12-16

### v0.11.6 · 斜杠命令可在任意光标位置触发
- `MarkdownTextView.shouldTriggerSlash`：不再要求“当前行只有 `/`”，在行首、行中、中文后、空格后、数字后等任意光标位置输入 `/` 都会弹出插入菜单；仅屏蔽 `//` 与 `://` 避免 URL/路径误触发
- 触发后仍自动删除输入的那一个 `/`，菜单选项从当前光标处插入；演示期间编辑栏同样可用（移除 presentationMode 拦截）
- 定向验证 `SD_SMOKE_SLASH2`：MID_CJK=true、AFTER_SPACE=true、URL=false、LINE_START=true、AFTER_DIGIT=true

## 2026-12-16

### v0.11.5 · 演讲编辑自动冻结当前页，保存后自动释放
- 演示期间在编辑栏修改文字：立即自动冻结观众画面（`isAudienceFrozenAuto`），冻结期间 `publish(deck:)` 暂存到 `pendingDeckWhileFrozen`，观众画面不跟随重渲染变化
- 停止输入后自动保存（默认 2s 防抖；若自动保存关闭则 2.3s 后强制保存），保存完成后自动释放本次自动冻结并推送最新 deck 到观众窗
- 手动冻结不会被自动释放：手动按 F/按钮冻结后编辑仍保持冻结（`auto=false`）
- 退出演讲清理待推送 deck 与冻结标记；定向验证 `SD_SMOKE_AUTOFREEZE`：
  - BEFORE frozen=false auto=false dirty=false
  - FROZEN frozen=true auto=true dirty=true pendingDeck=true
  - RELEASED frozen=false auto=false dirty=false pendingDeck=false
  - MANUAL frozen=true auto=false dirty=false pendingDeck=true

## 2026-12-16

### v0.11.4 · 演讲分栏可由用户选择：左右并排 / 上方预览下方编辑
- 设置中心 → 通用新增「演讲分栏」下拉：`左右并排（编辑 | 预览）` / `上方预览 · 下方编辑`（默认左右并排，持久化 `muyan.presentSplitVertical`）
- 演示菜单新增 `演讲分栏 ▸` 快捷入口（带勾选状态），演讲中切换立即生效
- 上方预览下方编辑：预览占上方约 58%（16:9 居中可拖分隔线，比例记忆 `muyan.presentVerticalRatio`），编辑器在下方；左侧幻灯片列表保留为独立左栏（宽 168）全高；HUD 固定右侧全高；HUD 改为挂在根视图避免重排约束丢失
- PDF 演示不受影响（无源编辑器）；退出演讲恢复原分栏与侧边栏宽度
- 验证 `SD_SMOKE_SPLIT2`：vertical 时 split=724x720，sideFrame=168x720 root，preview=609x342，hud=360x688；切回 side 时 side 回 leftPane，hud 仍 688；退出恢复 preview 627x353

## 2026-12-16

### v0.11.3 · 菜单栏整理：显示精简 + 新增演示菜单 + 文件导出导入归并
- 「显示」从 38+ 项精简为 9 项：切换分栏、页面大纲、专注模式、焦点预览、打字机模式、本页设置、主题与动画、重新渲染、编辑器窗口
- 新增「演示」菜单（位于 显示 与 编辑 之间）：
  - 开始演讲 / 结束演讲
  - 演讲控制 ▸（黑屏、白屏、白画布、冻结、休息倒计时）
  - 绘图与指针 ▸（总览、激光、激光外观、画笔、画笔颜色、画笔粗细、撤销、重做、清除全部批注）
  - 观众与遥控 ▸（观众窗 ▸、手机遥控、刷新配对码、已配对设备）
  - PDF ▸（分屏备注、上下帧、全文搜索、缩略图、重新运行 OCR、放大/缩小/实际大小）
  - 跨页淡入、整份自动轮播 ▸、返回上一页
  - `validateMenuItem`：非演讲状态禁用演讲控制/工具/观众遥控，PDF 项仅在 PDF 文档启用，开始/结束演讲按状态启用
- 「批注文件」「文档数据」从显示移入「文件」：新增 导出 ▸（PDF/图片/带批注 PDF/可编辑墨迹 PDF/PNG/批注 JSON/数据包）与 导入 ▸（批注 JSON/数据包），保留已存文档数据
- 「编辑当前页」移到「编辑」菜单
- 验证 `SD_SMOKE_MENU2`：显示 9 项、演示含 4 个子菜单、文件含 导出[9]/导入[2]、编辑含编辑当前页

## 2026-12-16

### HUD 备注焦点修复
- 在备注框写完后鼠标移出备注框时：立即 flush 备注保存，并把第一响应者交回预览 WebView，键盘翻页/快捷键无需再点预览即可恢复
- 新增 `NotesTextField`（NSTrackingArea 检测 mouseExited）+ `onNotesEditingFinished`；仅当备注实际处于编辑状态时触发，避免鼠标经过误切换
- 定向验证 `SD_SMOKE_NOTEBLUR`：`NOTEBLUR_FOCUSED: fr=NSTextView textInput=true notesEditing=true previewFR=false` → `NOTEBLUR_EXITED: fr=PreviewWebView textInput=false notesEditing=false previewFR=true`

## 2026-12-16

### v0.11.2 · 移动到其他桌面自动全屏
- `AppModel.moveAudience(toSpaceID:)`：移动到**非当前桌面**（同一主显示器，如 桌面 2）时，观众窗自动切换为无边框全屏（填满该桌面，`styleMask=0`, `level=25`, `filled=true`）；移动回**当前桌面**时恢复 16:9 可移动窗口（titled，16:9 尺寸）
- `AudienceWindowController.enterDedicatedDesktopFullscreen(on:)` + `fillScreen(on:orderFront:)`：可在不抢当前桌面的情况下把窗口填满目标桌面
- `canMoveBetweenDesktops`：本地全屏状态仍允许通过 `观众窗 ▾ → 移动到` 切回其他桌面；跨显示器保持原有 borderless 全屏逻辑
- 验证 `SD_SMOKE_SPACES`：桌面 1(current) → 桌面 2：windowSpaces=[3], filled=true, style=0, frame=1512×982；回桌面 1：filled=false, style=32779, frame=635×357, windowedAud=true
- 修复隐藏/显示丢失桌面与全屏：`观众窗 ▾ → 隐藏观众窗` 改为 `orderOut` 而非 `close`，并记录 `audienceDedicatedSpaceID`；再次显示时恢复桌面 2 的无边框全屏（验证 `SD_SMOKE_SPACEHIDE`：隐藏后 spaces=[3] visible=false；显示后 visible=true spaces=[3] filled=true style=0 frame=1512×982）

## 2026-12-16

### v0.11.1 · 真正统一为编辑器原生按钮风格
- 上一版 v0.11.0 用的是自定义浅底卡片按钮（自绘圆角 44pt 白框），不是编辑器工具栏的 NSButton 原生 rounded 样式
- 本次全部改用与编辑器相同的原生按钮：`NSButton` `.rounded` + `.large` + 13pt medium（主操作为 14pt semibold + 蓝底白字），保留原生描边/高光；去掉自绘 layer 背景与阴影
- `观众窗 ▾`、`幕布 ▾`、`总览`、页码、计时下拉、暂停/重置、画笔/激光、上下文按钮、上一页/下一页/结束演讲全部统一
- 保持较松间距：顶栏 10、计时行 10、画笔/激光 12、底部翻页 10
- 验证：V3/回归 13/13，单测 22/22
- 补充：按钮 `imageHugsTitle = true`，图标紧贴文字（不再左边缘图标 + 居中标题造成大空隙），HUD/顶栏图标排布统一居中成组

## 2026-12-16

### v0.11.0 · 按钮风格统一编辑器 + 观众窗/移动合并下拉
- 按钮统一成编辑器工具栏风格：白色/浅底圆角、细描边、轻微阴影、深色图标+文字（13.5pt）、主按钮蓝底白字（下一页 / 类似「开始演讲」）、结束演讲红字；高度保持 44pt 大按钮
- 按钮间距加大：顶栏按钮间距 10、HUD 计时行 10、画笔/激光 12、底部翻页 10，取消紧凑排布
- 顶栏合并「观众窗 + 移动」为单个 **观众窗 ▾** 下拉：
  - `隐藏观众窗 / 显示观众窗`（按当前可见状态切换）
  - `移动到 ▸` 子菜单：显示器 + 各显示器桌面列表（观众窗在此 / 主窗口 / 当前标记）
  - 观众窗不是可移动窗口时子菜单提示「观众窗未以可移动窗口打开」
- 顶栏现为：`第 N / M 页 ▾`、`总览`、`幕布 ▾`、`观众窗 ▾`
- 回归与单测全部通过

## 2026-12-16

### v0.10.0 · 方案 A4-D：大按钮布局 + 下拉整理
- 顶栏高度 64；所有顶栏按钮 44pt 高、13.5pt 字、18px 图标、浅底+描边：页码 ▾、总览、幕布 ▾、观众窗、移动 ▾
- 右侧 HUD 宽 360：
  - 计时行：30pt 大时间 + 模式标签；点击时间下拉/弹层（秒表/倒计时、目标时长、重置）；`暂停`/`重置` 44pt 大按钮
  - 工具行：`画笔`/`激光` 44pt 等宽大按钮；画笔开启时两行上下文：`圆珠笔/荧光笔 ▾` + `颜色 ▾`，以及 `撤销/重做/白画布/清除本页` 38pt 按钮
  - 备注：固定 150px 高，标题行「展开 ↑」可切到 230px，内容多时内部滚动；不再拉伸占满右栏
  - 底部：`← 上一页 / 下一页 → / 结束演讲` 44pt 大按钮；下一页预览保持 16:9
- `移动 ▾`：位于顶栏最右侧、`观众窗` 之后；下拉菜单分「显示器」「桌面」两组；始终显示，观众窗不可移动时置灰，菜单项含观众窗/主窗口/当前标记
- 颜色下拉接入 AppModel.setInkColor（红/黄/绿/蓝）；验证：单测 22/22，回归（含新增 V3）= 全部通过

## 2026-12-16

### v0.9.0 · 方案 A3：去小框体 + 按频率分层 + 顶栏「幕布」菜单
- 新增全宽演讲顶栏（复用原空白顶部栏）：左侧标题信息 + 可点击页码（第 N / M 页 ▾，含跳转/搜索/缩略图）；右侧扁平幽灵按钮：总览、幕布 ▾、观众窗、移动
- 顶栏「幕布 ▾」菜单合并冻结 / 黑屏 / 白屏 / 休息倒计时（5/10/15/30/自定义、结束休息）；有任一状态时顶栏按钮高亮，休息中显示剩余分钟
- 右侧 HUD 精简为扁平高频区，不再使用卡片/小框体：计时大数字 + 秒表/倒计时标签 + 暂停/重置/⋯、画笔、激光；画笔上下文条（笔刷/撤销/重做/白画布/清除）扁平滑出，默认隐藏
- 备注区变为弹性填充，实测高度 364px（原约 140px）；HUD 宽度 352（窄窗口自适应），顶部/底部对齐填满演讲区
- 验证 V3：顶栏初始/冻结/黑屏/休息(幕布 · 05:00)/结束后状态同步正确；回归 12/12 + 单测 22/22

## 2026-12-16

### v0.8.0 · 演讲控制台 HUD 改版（方案 A · 分组工具台）
- 控制台由多行等权按钮改为分组布局：头部（演讲控制 + 时钟 + 观众窗/移动幽灵按钮）→ 页码步进器 + 计时卡片（时间/模式标签/暂停/重置/⋯ 菜单）→ 演示工具分段条（总览/画笔/激光）→ 观众画面四宫格（冻结/黑屏/白屏/休息）→ 备注/下一页/三键操作
- 计时目标/模式/倒计时时长收进计时卡片 `⋯` 菜单；画笔上下文条仅在画笔开启时出现
- 按钮统一圆角/图标/选中态；HUD 宽度 372，窄窗口自适应（<360 隐藏模式标签）；备注区可弹性收缩，展开画笔条时不超出窗口
- 验证：UIDEMO 布局 panel=372，stepper=82，timerCard=257，tools=348（112/113/112），tiles=82，ink 条 idle 隐藏 / 激活显示且面板高度不溢出；22 项单测 + 回归探针 13/13

## 2026-12-16

### v0.7.1 · 一键回归脚本 + CI 探针
- 新增 `Scripts/regression.sh`：一次跑完 `swift test`（22 项）+ fixture + 10 个核心 GUI 探针（FRAGSYNC/CLICKADV/BLACKLOGIC/P9/P9B/P10/P10ANNOT/P10FRAME/P10NAV/P10SPLIT）+ 实时手机遥控配对/轮换/401/200；任意检查失败退出码 1，日志落 `$TMPDIR/muyan_regression`
- 新增 `SD_SMOKE_FIXTURE` 探针生成 3 页测试 PDF；CI 增加 `bash Scripts/regression.sh --skip-tests --no-build`
- 本机实测：`PASS=13 FAIL=0`
- 文档：README 增加一键回归命令说明

## 2026-12-16

### v0.7.0 · 可编辑墨迹注释 PDF + MuyanCore 模块 + CI
- **真实 PDF 墨迹注释导出**：`PDFInkExporter.exportWithAnnotations` 为每笔生成一条 `PDFAnnotationInk`（真实 Ink 注释，可在预览中查看/编辑/打印）；白画布笔迹放在追加的纯白页上；批注文件菜单新增「导出可编辑墨迹注释 PDF…」；验证：2 页导出，p1/p2 各 1 条 Ink 注释，p1 中心蓝线 (59,130,247)/红底，p2 中心绿线 (92,201,87)/白底
- **MuyanCore 模块**：新增 SwiftPM 库 target `MuyanCore`；提取 `PresentationTimerModel`（秒表/倒计时文本与分级颜色）与 `RemotePairingPolicy` + `PairingAttemptLimiter`（配对码过期/校验/限流）；HUD 计时、RemoteControlServer 改用 Core 实现
- **测试与 CI**：新增 `MuyanCoreTests`（4 项 XCTest），共 22 测试通过；新增 `.github/workflows/ci.yml`（macos-15：swift test + release build）
- P10 全部条目完成（数据包、分屏备注、手机增强、帧分组、遥控安全、导航器、可编辑墨迹导出）

## 2026-12-16

### v0.6.7 · P10-6 导航器升级（列表/网格 + 单输入框页码/搜索）
- PDF 缩略图浮动面板新增「列表 / 网格」分段控件（存 `muyan.pdfNavigatorGrid`）；网格用 NSCollectionViewFlowLayout + PDFGridItem（缩略图、页码、帧步骤、备注点、当前页高亮边框）
- 单一输入框：纯数字显示「回车跳到第 N 页」并回车跳转（清空字段）；越界提示；其他文字走全文搜索（OCR/高亮不变）
- 网格点击与搜索命中跳转接入现有逻辑；选中项在列表与网格间同步
- 验证 P10NAV：列表 rows=3 items=3；网格 grid=true items=3；pageQuery 2 状态提示；提交后 page=1 字段清空；越界 9 提示；切回列表 rows=3；单测 18/18

## 2026-12-16

### v0.6.6 · P10-5 手机遥控安全增强
- 配对码有效期 10 分钟（`pairingTTL`，`/api/pair` 过期返回 403 code_expired）；显示菜单新增「刷新手机遥控配对码…」，重开/刷新弹窗显示有效期与二维码
- `/api/pair` 限流：60 秒内 5 次错误后返回 429 too_many_attempts；手机配对页按错误类型显示中文提示（过期/错误/过多尝试）
- 新增 `/api/rotate?t=旧token`：颁发新 token、移除旧 token、持久化并立刻广播；手机/旧 token 失效
- 配对后旧 `?k=` 仍不能直接访问 API（保持 v0.6.3 语义）
- 验证 P10SEC：pair 32 位；rotate 新旧不同，旧 401/新 200；6 次错误码 403×5→429；P10SECEXP：TTL 1s 过期 403 code_expired → refresh 654321 后配对 200；单测 18/18

## 2026-12-16

### v0.6.5 · P10-4 Beamer 帧分组（build steps）
- `PDFDeck.frames()`：文本层 token 包含度 ≥85% 且共享 ≥3 tokens 的同尺寸连续页自动归为一帧（Beamer overlay）；`frame(forPage:)` / `frameStep` / `frameNumber` / `nextFramePage` / `previousFramePage`
- 快捷键 ⇧→ / ⇧← 按帧跳转（演讲中且非输入状态）；显示菜单新增「PDF 下一帧 / 上一帧」
- 同帧共享备注：HUD 编辑备注写入整帧所有步骤；`deck` 构建时步骤页回退到帧首页备注
- 预览信息栏显示「帧 X/Y · 步骤 a/b」；非多步骤帧保持原样
- 验证 P10FRAME：4 页 PDF frames=[0-2],[3-3]；step1=1/3；applyNote 写入 keys 0,1,2 且 s0/s2=共享备注、s3 空；info「帧 1/2 步骤 1/3」；next 3 → prev 0；单测 18/18

## 2026-12-16

### v0.6.4 · P10-3 PDF 分屏备注（Split Notes）
- `PDFSplitNotesMode`：off / notesRight / notesLeft / notesTop / notesBottom；显示菜单「PDF 分屏备注」子菜单选择，按 PDF 路径存 UserDefaults
- `PDFDeck` 支持 splitMode：图片 URL 带 `split=`；链接与搜索高亮按 slideClip 重映射；提取备注半区文本层到 `splitNotesByPage`，HUD 备注下方以「分屏备注：」显示（与内嵌 `/Text` 合并）
- `PDFSchemeHandler`：split 模式全页按 2× 分辨率渲染后裁剪出幻灯片半区（notesRight→左半、notesLeft→右半、notesTop→下半、notesBottom→上半），缓存键含 split；保持分辨率
- `.muyan` 数据包设置新增 `splitNotesMode`，导入后自动应用
- 验证 P10SPLIT：基础 1600x900；notesRight 后 1600x1800 且 src 含 split=notesRight；notes=[NOTES SIDE TEXT]；HUD 显示分屏备注；关闭后回到 1600x900；单测 18/18

## 2026-12-16

### v0.6.3 · P10-2 手机遥控增强（指针 / 缩放 / 设置计时）
- 遥控服务 `actionHandler` 改为接收 query 参数；新增 `/api/pointer?x=&y=&on=`、`/api/zoomin|zoomout|zoomreset`、`/api/settimer?minutes=`
- 手机页面：顶部大触控板拖动显示远程激光指针（audience + presenter 同步，松手消失）；🔍 放大/缩小/1:1 按钮；⏲ 设置倒计时按钮；状态栏显示缩放与倒计时目标
- AppModel：`showRemotePointer` 在观众窗与演讲者预览同步激光；翻页自动隐藏；远程缩放仅 PDF；远程设置计时切到倒计时并重置计时
- 验证 P10REMOTE：state zoom=1 → zoomin 1.25 → zoomreset 1；settimer 5 → timerMode=countdown target=300；pointer HTTP 200 且 debugLastRemotePointer=[0.4,0.6,true]；单测 18/18

## 2026-12-16

### v0.6.2 · P10-1 `.muyan` 数据包 + 已存文档数据管理
- 新增 `MuyanDataPackage.swift`（format=muyan-data · version=1）：导出 PDF 的备注、笔迹 JSON、OCR 缓存、演示设置（crossfade/timerMode/timerTarget）为单个 `.muyan`；导入校验格式/版本，来源文件/页数不一致时交互确认；替换旁车并同步编辑器/观众窗与 OCR 通知
- 显示菜单新增「文档数据」子菜单：导出数据包 / 导入数据包 / 已存文档数据…
- 设置中心新增「数据」页签（导出/导入/打开数据管理）
- 新增 `StoredDataWindowController`：扫描当前 PDF 文件夹的 `*.muyan-{notes,ink,ocr}.json`，按文档分组显示类型/大小/修改时间，标记「PDF 缺失」，移入废纸篓删除
- 验证 SD_SMOKE_P10：导出 491 bytes 含 format/notes/ocr/segs；变异后导入恢复 notes=2 ink=true ocr=2 crossfade=true timerMode=countdown；scan n=2 含 lost.pdf（PDF 缺失）与 fake.pdf（备注+笔迹）；管理窗口 visible=true；单测 18/18

## 2026-12-16

### v0.6.1 · P9b 计时器升级 / 高清缩放 / 结束页
- 计时器：新增墙钟（HH:mm）+ 秒表/倒计时模式切换大按钮（⏱ 秒表 / ⏳ 倒计时）；倒计时分级颜色（>5 分钟绿、≤5 分钟橙、≤1 分钟紫、超时红并显示 -mm:ss）；目标菜单修复分钟→秒换算；模式存 UserDefaults
- PDF 高清缩放：PDF 页增加 data-muyan-hd（分辨率翻倍，最高 3200px）；缩放 >125% 停止 220ms 后切换高清图，回到 100% 恢复原图；实测 1600→3200→1600
- 结束页：最后一页时 HUD 下一页区显示黑底「演示结束 / End of presentation」遮罩，标题同步；非末页隐藏
- 验证 SD_SMOKE_P9B：倒计时 green/orange/purple/red（elapsed=4 target=2 → -00:02 red）；HD 2x naturalWidth 3200 并回退 1600；last slide overlayHidden=false；4 个计时按钮 79x50/96x50；单测 18/18

## 2026-12-16

### v0.6.0 · P9 演讲控制力（第一批：参照 SlidePilot 思路）
- Freeze Screen（F / HUD「❄ 冻结画面」/ 显示菜单）：观众屏停在当前页，演讲者可继续翻页/操作；解除后同步当前页、笔迹、白画布与屏幕状态；观众窗重开仍恢复当前页
- Break 倒计时（HUD「☕ 休息 Break」/ 显示菜单）：5/10/15/30/自定义分钟；观众窗黑底大字倒计时；Space/Return/Esc 或按钮结束；与黑/白屏/冻结互斥
- 统一输入上下文 `isTextInputActive()`：HUD 备注/搜索框/弹窗输入时禁用 plain 快捷键且 Esc 不结束演讲（修复备注键入被 B/W/L/P 捕获隐患）
- 演示期间防息屏：IOKit NoDisplaySleep 断言，随演讲/观众窗持有与释放
- 手机遥控状态增加 frozen/breakRemaining，新增 freeze 动作与「❄ 冻结 / 恢复」按钮
- 新增 docs/SLIDEPILOT_DIFF_AND_BORROW_PLAN.md；README 手机遥控旧 ?k= 段落修正
- 验证 SD_SMOKE_P9：冻结时 audPage 保持 1、演示者到 2、解除后观众同步 2；Break overlay flex/01:00→none；awake true→false；notes 输入上下文 true；单测 18/18

## 2026-12-15

### v0.5.2 · 计时控制条放大与文字标签
- 演讲 HUD 计时区重排：状态行只留页码 + 大号计时数字，下方新增三枚等高填充的 **大按钮**（约 107×50）：「⏸ 暂停 / ▶ 继续」「↺ 重置」「◎ 目标」
- 暂停/继续时按钮文案自动切换；目标按钮 tooltip 显示当前目标时长
- 验证 SD_SMOKE_TIMERUI：107x50×3、暂停→「▶ 继续」、继续→「⏸ 暂停」；单测 18/18

## 2026-12-15

### v0.5.1 · 观众窗误关闭恢复
- 演讲 HUD 顶部新增可见「观众窗」按钮（显示/隐藏）
- 修复 toggleAudienceWindow：演讲期间重开观众窗时恢复当前页、黑/白屏、白画布、笔迹与文档；单屏恢复为 16:9 本窗，外接屏恢复为无边框全屏；关闭观众窗不结束演讲
- 验证 SD_SMOKE_AUDIENCE_RESTORE：hudBtn=[观众窗] close 后 presenting=true visible=false → 点击按钮恢复 visible=true audPage=1 titled=true；单测 18/18

## 2026-12-15

### P8 · 打磨与发布 v0.5.0
- 版本号升级 0.5.0（build_app.sh / README 中英文 / PROGRESS）
- 新增 docs/RELEASE_v0.5.0.md 发布说明（中英）
- 构建 build/Muyan-0.5.0-arm64.dmg 并上传 GitHub Release v0.5.0
- 回归：swift test 18/18

## 2026-12-15

### P7 · 手机遥控可信设备配对
- 6 位配对码 + `/api/pair` 颁发随机 token；API 只认已配对 token（无/错 401/403）；旧 `?k=` 不再直接授权
- 手机端单页含配对视图 + 控制视图；localStorage 免再次输入；扫码首次自动配对；401 自动回到配对页；SSE 自动重连
- `RemotePairingStore` 持久化可信 token（UserDefaults `muyan.remoteTokens`，避免 ad-hoc 重建 Keychain 弹窗）；显示菜单「已配对遥控设备…」查看/移除
- 验证：SD_SMOKE_REMOTEPAIR curl 配对/401/403/SSE/移除失效 + SD_SMOKE_PAIRSTORE；单测 18/18

## 2026-12-15

### P6 · 扫描件 OCR + 大 PDF 懒加载
- 新增 PDFOCRService（Vision，zh-Hans/en-US），后台逐页识别无文本层页；<pdf>.muyan-ocr.json 缓存（mtime/size 校验）；PDFDeck.search 回退 OCR，SearchHit.isOCR；预览信息栏显示 OCR n/N；菜单「重新运行 PDF OCR」
- PDF 页面图片改为 data-muyan-src，模板 Muyan.loadPDFPageImages 仅加载当前页 ±1 并释放远处页面的 src
- 验证：SD_SMOKE_PDFOCR（扫描 PDF 识别 SCANNED KEYWORD OCR TEST，search hits=1 isOCR=true，旁车 loaded=1）；SD_SMOKE_PDFLAZY（4 页 1100 → jumpToSlide(3) 0011）；单测 18/18

## 2026-12-15

### P5 · PDF 缩放平移 + 白画布导出
- 缩放：`.pdf-zoom-layer` 包裹 PDF 页；模板 Muyan.setPDFZoom / zoomAt / zoomScale(1–4) / 归一化 pan；⌘+/⌘-/⌥⌘0 菜单、预览左上角 `− 100% + 1:1` 控件、⌥/⌘+滚轮、捏合、放大后拖拽平移；笔迹/链接/高亮通过 inkFrame 坐标自动跟随
- 同步：预览/观众窗 scale+pan 同步（pdfZoom message 回传主窗口广播）；翻页自动重置 100%
- 白画布导出：PDFInkExporter.export(includeWhiteCanvas:) 追加纯白页 + sNw 笔迹；菜单新增「导出带批注 PDF（含白画布）…」
- 验证：SD_SMOKE_PDFZOOM（2x 双窗缩放一致、frame 921→1842、翻页重置）；SD_SMOKE_P5EXPORT（2 页导出：页1蓝线/红底，页2白底/绿线）；单测 18/18

## 2026-12-15

### P4 · PDF 链接 / 内嵌 /Text 注释 / 搜索高亮
- PDF 链接：解析 GoTo / URL 注释 → data-links + 固定热区覆盖层；内链跳页（计入 Go Back 路径）、外链系统浏览器打开；观众窗可点；画笔模式下禁点
- 内嵌 PDF 注释：`/Text` 注释只读显示在 HUD 备注框下方「PDF 注释：…」，侧边栏/缩略图备注圆点包含内嵌注释，手机遥控 notes 拼接
- 搜索高亮：SearchHit 带 range；PDFSelection → 归一化矩形；预览/观众窗黄色高亮（当前命中橙色）；翻页/清搜索/结束演讲清除
- 探针：SD_SMOKE_P4（注释/搜索/高亮/清除）、SD_SMOKE_P4LINK（内链点击 h=2）；单测 18/18

## 2026-12-15

### PDF 左侧固定侧边栏大纲/页面列表
- PDF 编辑/预览模式左栏改为固定侧边栏（236pt 区域，splitX≈274）：显示 PDF 书签大纲（有书签时按层级缩进），无书签时回退为「第 N 页」页面列表
- 侧边栏行显示 PDF 页面缩略图（懒加载 360px）、书签/页码标题、备注圆点；当前页高亮，点击行跳转预览页；PDF 模式禁用拖拽排序
- 仍保留右上「缩略图」悬浮导航面板（含全文搜索/全部页面）
- 修复 `jumpToSlide` 在 PDF 模式下仍隐藏左栏的问题；reload/showWindow/setEditorMode/windowDidResize/退出演讲都恢复侧边栏布局
- 验证（SD_SMOKE_PDFOUTLINE）：2 个书签 PDF → rows=2 pages=[0,2] selected=0 leftHidden=false outlineHidden=false scrollHidden=true splitX=274；jumpToSlide(2) → selected=1 leftHidden=false

## 2026-12-15

### Markdown 预览模式显示侧边栏大纲
- `setEditorMode(.preview)` 不再隐藏整个左栏：保留窄侧边栏（236pt 大纲/幻灯片列表），只隐藏 Markdown 源码编辑区与前栏/状态栏
- 预览模式下点击大纲项直接跳转到对应预览页（不聚焦隐藏的源码编辑器）；可切回 编辑/分屏 恢复源码布局
- 隐藏源码区同时降低其子视图横向压缩阻力、收起 savedPill 最小宽度，避免隐藏视图把侧边栏撑宽
- 验证（SD_SMOKE_MDPREVIEW）：mode=2 时 leftHidden=false scrollHidden=true frontHidden=true sideHidden=false outlineHidden=false outlineRows=3 splitX=274；截图侧边栏显示「幻灯片/演示库」+「1 标题」

## 2026-12-15

### PDF 编辑模式界面专属整理
- PDF 模式下隐藏 Markdown 专用控件：编辑|分屏|预览分段、✦ 主题与动画、☾ 外观切换；新增「缩略图」按钮（文件夹网格图标，打开 PDF 缩略图导航面板）
- PDF 模式强制隐藏 leftPane：reloadDocument / setEditorMode / showWindow / windowDidResize 都重新收起并 layout，预览全宽显示，消除截图里的空白白色编辑栏与重复 chips/状态栏
- 顶栏新建/打开保持 large 尺寸（82pt 最小宽度，高 32）与开始演讲按钮同级
- 验证（SD_SMOKE_PDFSWITCH）：MD→PDF 切换 leftHidden=true、mode/quick/appearance 隐藏、pdfThumb 显示；切回 MD 全部恢复；截图 PDF 红页居中全宽（约 15%–85%），OCR 顶栏只出现「缩略图」「▶ 开始演讲」

## 2026-12-15

### 修复：顶栏「新建/打开」按钮偏小；PDF 编辑模式残留空白左栏
- 顶栏：新建/打开改成 `.large` 控件（13pt），高度 32、最小宽度 82，与模式分段（高 32）/ ☾✦ / ▶ 开始演讲同一档尺寸
- PDF 编辑模式：`showWindow` 之前在 PDF 模式下仍按 45% 设置 splitView 位置，导致左侧空白编辑栏出现在预览左边；现 PDF 模式 showWindow 直接隐藏 leftPane/preview 全宽
- 验证：HEADER 新建/打开 frame 94x44 与开始演讲 132x44 同级；打开测试 PDF 截图预览红页居中全宽（x 20%–80%），无白色空栏；单测 18/18

## 2026-12-15

### P3-5：远程 SSE 实时推送 + 指针配置导入导出 + PDF 懒加载
- RemoteControlServer 新增 `/api/events`（text/event-stream，350ms 推送状态）；手机页面 EventSource 实时刷新；口令校验仍生效（无口令 403）
- 激光外观子菜单新增「导出外观配置…」「导入外观配置…」，JSON 校验与 clamp，导入即应用 custom
- PDFDeck 文本惰性提取（首次搜索）、导航缩略图按需渲染缓存；打开大 PDF 不再遍历所有页
- 验证：POINTERIO export/import 成功且字段一致；SSE 无口令 403、带 k=2468 持续输出 data 行；单测 18/18

## 2026-12-15

### P3-3 自定义激光/指针外观编辑器
- 新增 PointerSettingsWindowController：形状（圆点/圆环/靶心/方形）、颜色、大小 8–80px、边框粗细/颜色、阴影、实时预览、恢复默认
- 模板 setLaserStyle 支持 custom 内联样式；AppModel 持久化 muyan.pointerCustom / muyan.laserStyle=custom 并同步预览/观众窗
- 入口：显示菜单 → 激光外观 ▸ 自定义外观…；验证 SD_SMOKE_POINTER（40px 绿方形 6px 白边双窗一致，面板 visible=true）；单测 18/18

## 2026-12-15

### P3-1 / P3-2：大 PDF 按需渲染缓存 + 手机遥控口令/二维码/备注计时同步
- 新增 `PDFSchemeHandler.swift`（`muyan-pdf://page/<i>?file=...&w=...`）：按需 PDFPage 渲染 PNG + 全局 NSCache（128MB/80 张）；PDFDeck 改用 `data-src` 懒加载，去掉每页 base64 内联
- 手机遥控：4 位口令 `?k=` 校验（无/错口令 403）；CoreImage 二维码弹窗；state 增加 notes/elapsed/timerRunning；手机端显示备注+计时，新增 `/api/timer` 与「⏯ 计时」按钮
- 新增 `docs/PDF_P3_PLAN.md`；验证：PDFVIEW 1600px 正常加载；curl 无口令 403、带口令 state notes/elapsed 正确、next/timer 生效；单测 18/18

## 2026-12-15

### P2 收尾：跨页淡入 + 激光外观 + 手机遥控 + 大 PDF 自适应分辨率
- 跨页淡入开关（View 菜单，0.4s fade），loadCall 注入 transition=fade；即时生效
- 激光外观三档：红色激光 / 白色圆点 18px / 红色圆环 30px；预览+观众窗同步；菜单子项勾选
- 手机遥控：RemoteControlServer（Network.framework，端口 8765），手机浏览器控制页 + state/next/prev/back/black/white/whitecanvas/end API；View 菜单开启/停止并显示局域网 URL
- PDFDeck 按页数自适应渲染分辨率（1600/1200/1000）
- 验证：SD_SMOKE_P2R（slide→fade→slide；dot 18px/ring 30px 双窗一致）；SD_SMOKE_REMOTE_SERVER + curl（state1→next2→next3→prev2→white true/false→HTML→end）；单测 18/18

## 2026-12-15

### 修复：Markdown 模式顶栏双工具栏重叠
- 原因：`reloadDocument()` 在 Markdown 分支重新打开原生 `NSToolbar`（`window.toolbar?.isVisible = true`），而窗口内容顶部还有自绘 `headerBar`（文件名/路径、编辑|分屏|预览、☾、✦、开始演讲）；`.fullSizeContentView` 下两者同处窗口顶部互相重叠，导致「新建/打开」「主题/动画」「开始演讲」文字与按钮压在一起
- 修复：
  - 原生 `NSToolbar` 始终隐藏（PDF 模式此前已隐藏），只保留自绘 headerBar 一条顶栏
  - 把「新建」「打开」按钮并入自绘 headerBar 左侧（SF Symbol + 文字，⌘N/⌘O tooltip），标题/路径随之后移，与模式分段/右侧按钮互不遮挡
- 验证（SD_SMOKE_HEADER）：`toolbarVisible=false barSize=1280x60 | 新建@79,9,73x40 | 打开@144,9,76x40 | 新幻灯片标题… | SEG1 | ☀ | ✦ | ▶ 开始演讲`；全屏 OCR 顶栏文字无重复、无重叠

## 2026-12-15

### P2-4 白画布（每页独立白色画布）
- 模板：`#muyan-whiteboard` 白色全屏层 + `html.muyan-whitecanvas`；每页双画笔层（`sN` / `sNw`）；`setWhiteCanvas`
- AppModel `isWhiteCanvasOn` / `toggleWhiteCanvas`；HUD 画笔栏「白画布」按钮、显示菜单、⌃⇧K；观众窗同步 + inkRedraw 带 white 标记
- 侧车白画布键 `sNw`；导出带批注 PDF 忽略白画布笔迹
- 验证（SD_SMOKE_WC）：editor/audience `muyan-whitecanvas`、key=s0w；画一笔侧车含 s0w；关/开切换 0↔1；undo0→redo1；快照白色 (255,255,255)

## 2026-12-15

### PDF P2：全文搜索 + 白屏 W + 画笔重做 ⇧Z
- PDF 全文搜索：`PDFDeck` 提取 `page.string` 并跨页匹配（大小写不敏感/上下文片段/上限 100）；缩略图面板顶部搜索框 + 结果列表 + 下一个循环 + 回车/点击跳页；入口：显示菜单「PDF 全文搜索…」与 HUD 页码 ▾ →「搜索 PDF…」
- 白屏 W：Reveal `muyan-whiteout` 白色遮罩 + JS setWhiteout + 导航冻结；HUD 第 5 个工具「白屏」/ 显示菜单 / W 键；只白观众窗、与黑屏互斥
- 画笔重做 ⇧Z：JS 按页 redo 栈（undo/redo/新笔画/清页/loadInkMap 逻辑）；HUD 画笔栏「重做」按钮、显示菜单、⇧Z 快捷键
- 新增 `docs/PDF_P2_PLAN.md`；探针 SD_SMOKE_P2NEW：搜索 hits=2 pages[0,1]、UI 2 结果、next h=1；白屏 editor locked/audience whiteout=true、HUD 恢复 state1；redo 2→undo1→redo2；单测 18/18

## 2026-12-15

### PDF P1-4 / P1-5：缩略图导航面板 + 导出带笔迹 PDF（矢量）+ 画笔坐标统一
- 新增 `PDFNavigatorController.swift`：悬浮缩略图面板（页面缩略图/当前页高亮/备注圆点/点击跳页）；入口：显示菜单「PDF 页面缩略图」、HUD 页码 ▾ 菜单「页面缩略图…」
- `PDFDeck` 缓存 360px 缩略图页图；`notesByPage` 参与缩略图备注标记
- 新增 `Muyan.inkFrame()`：画笔坐标改为相对当前页实际内容矩形（PDF 的 object-fit contain 区域 / Markdown Reveal 舞台），预览/观众窗/导出一致
- 新增 `PDFInkExporter.swift`：CoreGraphics 保留原 PDF 矢量页 + 叠加按页笔迹（颜色/粗细/荧光笔透明度）；无笔迹直接复制；菜单「批注文件 → 导出带批注 PDF…（PDF 演示）」
- 验证：SD_SMOKE_PDFEXPORT（2 页红/绿，蓝线 y=0.25 → 导出页1 y25% 蓝 (59,130,247)、页2 绿）；SD_SMOKE_PDFP1B（缩略图面板 visible rows=3 sel1→2→关闭）；单测 18/18

## 2026-12-15

### PDF P1：备注 sidecar + PDF 书签/页面跳转
- `PDFDeck`：`notesByPage` 备注注入 deck（按需构建 slides）；`PDFOutline` 递归读取为 `outlineEntries`（标题/页码/层级）
- PDF 备注旁车 `<pdf>.muyan-notes.json`：打开自动加载；HUD 备注在 PDF 模式恢复可编辑；`applyNote` PDF 分支写入并保存；PDF 自动重载保留备注
- HUD 页码旁新增 `▾` 跳转按钮：菜单 = PDF 书签（层级缩进）+ 分隔线 + 全部页面；选择跳页并同步观众窗；Markdown 无 PDF 时隐藏
- 新增 `docs/PDF_P1_PLAN.md` 记录 P1 计划/进度/下一步
- 验证（SD_SMOKE_PDFP1）：outline=2、menu=7、notesEditable=true、pageJumpVisible=true；写备注→旁车生成、HUD 显示；跳到 h=3；重开 PDF 备注恢复

## 2026-12-15

### PDF P0 参照 SlidePilot 打磨
- **PDF 变化自动重载（SlidePilot DOC-08）**：FSEvents 触发 `externalFileChanged` → 比较 mtime/size → 重新 `PDFDeck` 渲染，保留当前页并同步预览/观众窗/HUD（已测 3 页红 → 覆盖为 4 页蓝：total=4、当前页保持 1/4，即页 2）
- **PDF 专属界面清理**：
  - 隐藏 Markdown 工具栏（theme/transition 下拉不适用）
  - 预览信息显示 `PDF · 第 N/M 页 · 只读`（不再显示 16:9 实时）
  - 状态栏显示 `PDF · 第 N/M 页 · 只读源文件`，右侧 pill 显示 `PDF`，不再显示 0 字/主题/动画
  - HUD 备注框在 PDF 模式禁用编辑并提示「PDF 备注将在后续版本支持」
- **返回上一页 Go Back（SlidePilot NAV-03）**：演讲中 ⌃G 或显示菜单「返回上一页」在当前页与上一访问页之间切换（再按返回），支持 PDF 与 Markdown
- 验证（SD_SMOKE_PDFPOLISH）：打开红 3 页 → status/preview PDF 只读、toolbar=false；覆盖为蓝 4 页并触发 → `{h:1,total:4}`、PDF 第 2/4 页；HUD notes editable=false；演讲推进到 h=2 后 ⌃G → h=1 → 再 ⌃G → h=2

## 2026-12-15

### 修复：打开新 PDF 后 HUD「下一页」缩略图仍是旧文件
- 原因：`PresentationHUD` 用 `deckLoaded` 只推一次 nextView；切换文档（新 PDF/Markdown）后 `update(deck:)` 仅 `goToSlide(target)`，nextView 仍持有旧 deck
- 修复：新增 `invalidateDeck()`；`EditorWindowController.reloadDocument()` 与 `renderToPreview()` 在 deck 更新时失效缓存并在演讲中立刻 `updateHUD` → 新 deck 重新 push 到 nextView；顺带修复 Markdown 文档切换/实时编辑时下一页缩略图滞后
- 验证（SD_SMOKE_PDFNEXTHUD）：打开 PDF A（3 页红）→ next `{h:1,total:3,col:252,67,70}`；结束并打开 PDF B（2 页蓝）→ next `{h:1,total:2,col:0,144,255}`

## 2026-12-15

### 修复：PDF 页面预览/下一页缩略图黑屏
- 原因：`.pdf-slide` 用 `position:absolute; inset:0` 脱离文档流，Reveal 的 `section` 在 `top:0; padding:0` 下高度塌陷为 0 → 图片可见但高度 0（整块显示黑底），下一页缩略图同样黑屏
- 修复：`.reveal .slides section:has(.pdf-slide){ height:100% !important; }`，`.pdf-slide` 改为 `position:relative; width:100%; height:100%`
- 验证（SD_SMOKE_PDFVIEW）：section/img 高度从 0 → 645/613px；快照中心与四周像素为 PDF 页面红色 (253,67,70)，页面真正渲染可见

## 2026-12-15

### PDF 演示 P0：打开 PDF、复用集成演讲界面 + 观众窗
- 备份：开发前已创建 `~/Backups/Muyan/Muyan-backup-20261215-1522/`（git bundle + source tar.gz + SHA256SUMS）
- 方案文档：`docs/PDF_PRESENTATION_PLAN.md`（技术分析/可复用库/架构/风险/验收）+ `docs/PDF_ARCHITECTURE.md`（模块契约/文件清单/测试计划）
- 新增 `Sources/Muyan/PDFDeck.swift`：PDFKit 打开 PDF，逐页 thumbnail 长边 1600px → PNG data URI → `MarkdownDeck`（`.pdf-slide` 图片页，config 1280×720 margin0 center false transition none）
- `Document` 增加 `pdfDeck/isPDF`，`deck` 对 PDF 返回 PDFDeck.deck；`save()`/`Editor.save()`/`applyNote`/`externalFileChanged` 对 PDF 只读保护；`openPDF(url:)` + `openFolder/openPath` 支持 `.pdf`；`build_app.sh` Info.plist 增加 PDF 文档类型
- `EditorWindowController` PDF 模式：隐藏左侧源码/大纲、源码只读置空、预览全宽、页脚 chip 显示「PDF · N 页」；`renderToPreview` 使用 `doc.deck`；进入/退出演讲保持左栏隐藏；`jumpToSlide` PDF 路径直接切页；预览翻页事件跳过源码光标/大纲同步
- Reveal 模板新增 `.pdf-slide` CSS：全幅居中 `object-fit:contain`、`section:has(.pdf-slide)` 去 padding
- 复用全部现有能力：HUD/计时/下一页、观众窗同步与双向操作、黑屏冻结、激光、画笔（按页旁车 `<pdf>.muyan-ink.json`）
- 验证（SD_SMOKE_PDF）：3 页测试 PDF 打开 slides=3、DOM total=3、开始演讲 editor/audience h0→h1→h2 同步、PDF 上画一笔旁车生成且 PDF 字节不变、黑屏冻结 h=2、退出后左栏隐藏、chips 显示 PDF · 3 页；Markdown 回归 AUDIT2 通过；单测 18/18

## 2026-12-15

### 批注保存与导出：旁车 JSON + 自动恢复 + 导出含批注 PNG
- 模板新增 `inkChanged` 通知（落笔结束/撤销/清除本页/清除全部）与 `loadInkMap` / `resetInkSilently`
- 旁车文件 `<deck>.muyan-ink.json`：AppModel `persistAnnotations()` 自动写入（空则删除）；演讲开始前 silent 清空后加载旁车到预览+观众窗；结束演讲 silent 清空界面但保留文件（避免退出误删）
- View 菜单「批注文件」子菜单：导出当前页（含批注）PNG…、导出批注数据（JSON）…、导入批注数据…（导入同时更新预览/观众窗/旁车）
- 清除全部批注会通知保存并删除旁车文件；清除本页/撤销更新旁车
- 验证（SD_SMOKE_ANNOTPERSIST）：画一笔→旁车生成含 s0；结束→旁车仍在；重开演讲→预览/观众窗 alpha=255 恢复；导出 JSON ok；清除全部→旁车删除；导入→strokes=1 且旁车重建；导出含批注 PNG 51221 字节

## 2026-12-15

### 画笔工具完善：笔刷类型 + 上下文工具条 + 清除本页
- 新增笔刷类型 `pen`（圆珠笔：实色圆头）与 `highlighter`（荧光笔：0.35 alpha、3 倍笔画宽度），笔画对象记录 brush，预览重绘/观众窗同步都按笔画样式还原；偏好持久化 `muyan.inkBrush`
- HUD 开启画笔时显示上下文工具条：笔刷下拉（圆珠笔/荧光笔）、撤销（Z）、清除本页；关闭画笔或黑屏自动隐藏
- 新增按页清除 `clearPageInk`（HUD 清除本页）广播空 strokes 给观众窗；显示菜单原「清除批注」改名「清除全部批注」
- 模板 `load()` 重置 `inkBySlide` 并清空画布：演示过程中重渲染/退出演讲都不会残留笔迹；批注始终不写入 .md 文件
- 验证（SD_SMOKE_BRUSH）：初始 inkBarHidden=true；开画笔后显示 brush=highlighter；荧光笔画一笔 preview/audience 有像素；清除本页后 preview strokes=0、audience alpha=0、md 文件内容未变

## 2026-12-15

### 修复：画笔批注按页面隔离
- 原因：批注笔迹存在全局 `inkStrokes`，画布又覆盖整个窗口，翻页后上一页笔迹仍残留
- 修复：模板改为 `inkBySlide` 按扁平页索引 `s<flat>` 存储；`inkList()` 取当前页笔迹
- 翻页 `Reveal slidechanged` → `Muyan.onSlideChangedInk()`：预览重绘当前页并发 `inkRedraw {slide, strokes}`；观众窗 `setInkStrokesForSlide(slide, strokes)` 按页保存并重绘
- 撤销 `undoInk` 只撤当前页最后一笔，并带 slide 同步观众窗；清除批注清空全部页
- 验证（SD_SMOKE_INKPERPAGE）：第 1 页画一笔 preview/audience alpha=255；翻到第 2 页双方 strokes=0 alpha=0；翻回第 1 页双方 strokes=1 alpha=255；撤销后双方 strokes=0 alpha=0

## 2026-12-15

### 开源许可证
- 新增根目录 `LICENSE`：MIT License（Copyright © 2026 zlizpro）
- README 增加 License 区块并移除“未附自定义 LICENSE”说明；`docs/RELEASE_v0.4.0.md` 同步补充 License 说明

## 2026-12-15

### 黑屏逻辑修正：只黑观众窗 + 冻结导航
- `toggleBlackout` 不再黑本机预览：只让观众窗变黑，演讲者继续看到当前页预览、HUD 备注、下一页缩略图与计时
- 黑屏时锁死导航：`advancePresentation/retreatPresentation/presentationJump/audienceNav` 统一 guard `!isBlackedOut`；HUD 上一页/下一页改走带守卫的方法；预览 webview `setNavLock(true)` 在 keydown 捕获阶段拦截 Reveal 键盘导航；观众窗点击/键盘/右键全部无效
- 黑屏时关闭并禁止画笔/激光（进入黑屏自动释放当前笔/激光模式；`toggleInk/toggleLaser` guard）；恢复后回到黑屏前原页
- HUD 按钮 tooltip 改为「观众窗黑屏（B）」/「恢复观众画面（B）」；恢复后显示「黑屏」state0
- 验证（SD_SMOKE_BLACKLOGIC）：ON 时 editor black=false、navLock=true、audience black=true、HUD 恢复 state1；advance/audienceNav/点击/键盘/画笔/激光全部无效，仍停留在 h=1；OFF 后按钮恢复、advance 正常到 h=2

## 2026-12-15

### HUD 演讲工具栏：总览/画笔/激光/黑屏 大按钮
- 右侧 HUD 顶部原先的小图标按钮（▦ ✎ ◉ ■）改成独立一行四等分大按钮（图标在上 + 文字在下，46–60pt 高）：总览 / 画笔 / 激光 / 黑屏
- 画笔/激光/黑屏支持 pushOnPushOff 开启态高亮（state=1），黑屏开启时按钮变为「▶ 恢复」；tooltip 反映当前开/关状态
- 顶部行只保留「演讲控制」标题与「⇥ 移动…」；计时 ⏸/↺/◎ 点击区域放大到 26×26（字号 14）
- 新增 HUDTOOLS 探针：初始四按钮 总览/画笔/激光/黑屏；开画笔后 state1；开黑屏后变「恢复」state1

## 2026-12-15

### 安装包：DMG 构建脚本 + 本机安装
- 新增 `Scripts/make_dmg.sh`：调用 build_app.sh 生成/安装 `/Applications/Muyan.app`，把 app + Applications 链接打进 `build/Muyan-0.4.0-arm64.dmg`（UDZO），`hdiutil verify` 校验
- 从 DMG 挂载后拷贝安装到 `/Applications/Muyan.app`：`codesign --verify --deep --strict` 通过，版本 0.4.0，启动进程路径正确

## 2026-12-15

### 观众窗可直接操作（脱离本机也能掌控演讲）
- 模板新增 `Muyan.setRemoteNav(true)`：观众窗捕获键盘导航（→/↓/Space/PageDown/Enter/N 下一页；←/↑/PageUp/Backspace/P 上一页；Home/End 首尾页），通过 `nav` 消息回传原生；输入框聚焦时不拦截
- 模板新增右键（contextmenu）= 上一页（仅 remoteNav 模式），左键继续 = 下一页；触屏点按同样推进
- PreviewWebView 新增 `setRemoteNav` / `onNav`；AudienceWindowController 开启 remoteNav 并接 `AppModel.audienceNav`
- AppModel 新增 `audienceNav(action)` → `editorWindow.advancePresentation/retreatPresentation/presentationJump`；所有窗口以主演讲界面为唯一状态源，观众窗键盘/点击不再只动自己
- 外接屏 `present(on:)` 改为 `ignoresMouseEvents = false`，观众窗可直接点击/按键操作（点击后成为 key window）
- 验证（SD_SMOKE_AUDOP）：audience remoteNav=true；ArrowRight 推进片段 editor/audience 同步 f0/vis1；ArrowLeft 回退 f-1/vis0；左键推进同步；右键回退同步；继续推进到 h1 v0；外接样式 ignoresMouseEvents=false

## 2026-12-15

### 清理：只保留集成演讲者界面，移除独立演讲者窗
- 删除 `PresenterWindowController` 整个独立演讲者窗口（约 400 行：独立 deck/下一页预览/备注/快速编辑面板）
- AppModel：移除 presenterWindow/presenterScreen/presenterFill/presentationIntegrated 分支；startPresentation/endPresentation/finishPresentation 只走"编辑器内集成演讲界面 + 观众窗"路径；single-screen 旧提示弹窗一并删除；advancePresentation 固定走 editorWindow
- 显示 → 观众窗 子菜单移除「使用独立演讲者窗」「独立演讲者窗铺满本机屏」；AppDelegate 移除 closePresenterAction/openPresenterWindow/ensurePresenterWindow/toggleIndependentPresenterAction/togglePresenterFillAction
- EditorToolbar 移除未使用的 muyanPresenter 工具栏项与 toolbarPresenter；开始/继续演讲 tooltip 改为「集成演讲界面」
- SettingsStore 移除 presenterFill/presentationIntegrated 键
- DebugProbes 删除 10 个依赖 presenterWindow 的旧探针块；SD_SMOKE_AUDIT2 复测通过（集成模式公式/片段/观众窗点击/搜索）
- 现只需维护一个演讲者界面（截图所示：左提纲+Markdown / 中预览 / 右 HUD 备注·下一页·计时控制）

## 2026-12-15

### 全面核查 + 独立演讲者窗同步修复
- 新增 SD_SMOKE_AUDIT（集成模式全链路）：解析 count=4 / vertical / auto-animate / background-transition；DOM top=3 nested=2 aa=2 bgt=1；编辑预览 fragment 计算样式 opacity=1、edit class=true；演讲 START → STEP1/2 fragment 同步 → STEP3 进入 S2 → STEP4 垂直 S2v(h1,v1) → STEP5 S3(h2,v0)；黑屏、激光、画笔像素、结束复位全部一致
- 新增 SD_SMOKE_AUDIT2：KaTeX `.katex`=1、math 插件 id 为 katex（非 math）、编辑预览 fragment 可见；观众窗 DOM 点击推进成功（双方 vis=1/f=0）；搜索插件打开出现输入框且 search/katex 插件存在
- 新增 SD_SMOKE_LEGACY2（独立演讲者窗）并修复缺口：PresenterWindowController
  - deckView 开启 clickAdvance、接 onFragmentChanged/onClickAdvance/onLaserMoved/onInkSegment/onInkClear/onInkRedraw
  - 补 setBlackout/setLaser/setInk/clearInk/setInkStyle/advance/debugEval
  - AppModel.advancePresentation 按 integrated 开关路由到 editorWindow 或 presenterWindow；
    黑屏/激光/画笔/颜色粗细/退出复位同时作用于 presenterWindow；笔记/快速编辑聚焦时 L/P/B/Z 不触发
- 重跑 SD_SMOKE_FRAGSYNC / P0 / P1B / P2 / INK / INKSTYLE / LASERTRAIL / VERTEXPORT 均通过（历史提交已验）

## 2026-12-15

### 演示打磨：激光笔拖尾 + 垂直页导出回归
- 模板新增 `#muyan-laser-trail` canvas 与 `Muyan.laserTrail`（最近 12 点渐隐红晕，随移动重绘）；`laserAt` 同步画拖尾；关闭激光/鼠标离开清空；观众窗同路径重绘
- 验证（SD_SMOKE_LASERTRAIL）：观众窗 {n:3,px:115}；关闭后 {n:0,disp:none}
- 垂直页导出回归（SD_SMOKE_VERTEXPORT）：含 `--` 的 4 页文档 → PNG 4 张、PDF 4 页（与扁平索引一致）

## 2026-12-15

### 演示打磨：画笔颜色与粗细
- 模板按笔画存 {color,width,segs}；Muyan.setInkStyle 切换后续笔画样式；ink 消息带 color/width；inkRedraw 保留每笔样式重绘
- PreviewWebView.onInkSegment 带 color/width → AppModel → 观众窗 drawInk 同色同粗绘制；setInkStrokes 支持按笔画颜色重绘
- 显示菜单新增「画笔颜色 ▸」（红黄绿蓝紫白黑）与「画笔粗细 ▸」（细/中/粗）；偏好存 UserDefaults `muyan.inkColor`/`muyan.inkWidth`，开讲时恢复
- 验证（SD_SMOKE_INKSTYLE）：预览 {c:#0a84ff,w:8}；观众窗画布像素 10,132,255,255

## 2026-12-15

### 演示打磨：批注撤销
- 模板 Muyan 维护 inkStrokes 笔画历史；新增 redrawInk / undoInk / setInkStrokes；clearInk 清空历史
- PreviewWebView 新增 inkRedraw 消息（strokes JSON）→ Editor.onInkRedraw → AppModel.presenterInkRedraw → 观众窗 setInkStrokes 重绘
- 演讲中按 Z 或显示菜单「撤销上一笔批注」；编辑器聚焦时不触发
- 验证（SD_SMOKE_INK）：2 笔 → Z → 预览 1 笔；观众窗像素 第一笔 255 / 被撤销笔 0

## 2026-12-15

### Reveal P2：垂直子页、搜索插件、激光笔/画笔批注、右键 fragment
- 垂直幻灯片：`--` 分隔符；Slide.vertical；MarkdownPipeline 所有分隔符辅助函数支持 `--`；桥接 load 将前一页改造成 Reveal 垂直栈 wrapper（父子 sections）；flatMap 扁平索引 ↔ (h,v)；goto/slidechanged/fragmentchanged/初始跳转全部映射；目录/斜杠命令新增「垂直子页（--）」
- Search 插件：vendor plugin/search/search.js（reveal.js 4.3.1），模板加载并注册插件（RevealSearch）；编辑菜单「在幻灯片中搜索…（⌃⇧F）」调用 plugin.open() 或派发快捷键
- 激光笔与画笔批注：Reveal 模板新增 #muyan-laser 与 #muyan-ink canvas；Muyan.setLaser/setInk/drawInk/clearInk/laserAt；PreviewWebView 新消息 laser/ink/inkClear → AppModel → 观众窗镜像；HUD ◉/✎ 切换按钮、显示菜单项、演讲中 L/P 快捷键、清除批注；结束演讲复位
- 右键菜单：MarkdownTextView 增加「设为逐条出现 ▸」子菜单 10 项，Editor.fragmentSelection 包裹选中文本
- 验证（SD_SMOKE_P2）：垂直解析 flags、DOM top/nested、flat↔(h,v)、搜索插件 true、fragment 包裹 true、激光预览/观众窗、画布 alpha 255→清除 0

## 2026-12-15

### Reveal P1：背景视频/iframe、自动轮播、计时升级、总览入口
- RevealCatalog + `/` 本页背景：新增 背景视频（`data-background-video` + loop/muted 无值属性）、背景 iframe、背景切换动画
- 显示菜单新增「整份自动轮播 ▸」（0/3/5/10/30 秒，写 frontmatter autoSlide）；本页设置弹窗新增「自动翻页」下拉（跟随整份/关闭/3/5/10/30 秒 → data-autoslide）
- HUD 计时隐藏属性升级为真实计时状态：⏸/▶ 暂停继续、↺ 重置、◎ 目标时长菜单（0–60 分钟，超时变红），`muyan.timerTarget` 持久化
- HUD 标题栏新增 ▦ 总览按钮 + 显示菜单「总览模式（O）」，调用 Reveal.toggleOverview()
- 验证（SD_SMOKE_P1B）：目录 37 条含 bg-video；data-autoslide=5 只影响本页；autoSlide=7 写入 frontmatter；计时 1s 目标变红、暂停保持、重置归零；isOverview=true

## 2026-12-15

### Reveal P0：Auto-Animate、Fragment 动效、代码逐行高亮、黑屏
- `parseSlideMeta` 支持无值布尔属性（如 `data-auto-animate`）；`setAttribute(k,"")` 满足 Reveal 的 hasAttribute 判断
- RevealCatalog 新增 13 条：自动动画两页示例 / 本页开启自动动画、9 种 fragment 动效（fade-up/down/right/left、zoom-in、grow、strike、highlight-red、fade-out）、代码逐行高亮 `data-line-numbers`
- `/` 菜单：基础项新增「代码逐行高亮」；本页动画新增「文字出现方式 ▸」9 项与「自动动画（两页平滑变形）」
- 黑屏：Reveal 模板 `Muyan.setBlackout` + `html.muyan-blackout body::after` 全屏黑色遮罩；AppModel `toggleBlackout`，演讲中按 B（编辑源码聚焦时不触发）或 HUD 标题栏 ■ 按钮；同步编辑器预览与观众窗；退出演讲自动复位
- 验证（SD_SMOKE_P0）：auto-animate meta 存在且值为空、fragment/代码行目录插入成功、黑屏开关双方 class 同步

## 2026-12-15

### 修复：观众窗不同步片段（fragment）变化
- 原因：观众窗只在 `slidechanged` 时同步页码；片段在**同一页内**变化，没有事件通知，所以观众窗看不到 fragment 出现
- 修复：Reveal 4.3 没有 fragmentschanged 事件 → 模板同时监听 `fragmentshown` / `fragmenthidden`，把 `Reveal.getIndices()` 的 `h` 与 `f`（含 -1 表示片段全隐藏）通过 `fragmentchanged` 消息发给原生；`PreviewWebView.onFragmentChanged` → `AppModel.presenterFragmentMoved` → 观众窗 `Reveal.slide(h, v, f)`
- 观众窗（本机浮窗）也开启 clickAdvance：点观众窗画面同样调用 `AppModel.advancePresentation()` → 编辑器预览 `Reveal.next()`
- 验证（SD_SMOKE_FRAGSYNC）：步骤1 编辑器 visible=1、观众 `{h:0,f:0,visible:1}`；步骤2 编辑器 visible=2、观众 `{f:1,visible:2}`

## 2026-12-15

### 演讲中点击画面即可推进片段/翻页
- Reveal 模板：`Muyan.setClickAdvance(true)` 时点击任意位置（链接除外）向原生发 `clickAdvance` 消息；编辑模式仍保留「点击预览元素跳源码行」
- `PreviewWebView` 新增 `onClickAdvance` 与 `clickAdvance` 消息处理；编辑器进入演讲时开启，退出演讲关闭
- 触发逻辑：点击画面 / HUD「下一页 →」/ →、空格、PageDown 都调用 `Reveal.next()`：先逐条显示 fragment，再翻到下一页
- 验证（SD_SMOKE_CLICKADV）：放映中 `adv=true edit=false visible=0`；模拟点击后 `visible=1 cur=1`

## 2026-12-15

### 修复：编辑预览里 `<span class="fragment">` 内容不可见
- 原因：Reveal 默认把 `.fragment` 设为 opacity:0 / visibility:hidden，等放映时逐步显示；编辑状态下用户只看到空白
- 修复：Reveal 模板新增 `html.muyan-edit-preview .reveal .fragment { opacity:1 !important; visibility:visible !important; transform:none !important; }`；编辑预览开启该 class，进入演讲/观众窗/HUD 缩略图保持真实 fragment 行为
- `PreviewWebView.setEditingPreview(_:)` 在 didFinish 和模式切换时应用；编辑器预览与 HUD「下一页」缩略图开启，演讲中关闭
- 验证（SD_SMOKE_FRAG）：编辑状态 `preview:true op:[1/visible,1/visible]`；关闭后 0.4s 采样 `0/hidden/fragment` 恢复逐条出现

## 2026-12-15

### 图片排版：6 种布局加到 `/` 菜单与速查表
- RevealCatalog 新增「图片排版」分类：图片居中放大、左文右图、两张图并排、三图/四图网格、图片+图注、图片铺满背景
- `/` 菜单新增「图片排版 ▸」子菜单；选中插入 HTML 骨架（flex/grid/figure），光标定位到图片路径占位
- 封面/背景图用 `data-background-image` + `data-background-size="cover"`；正文图用 `<img style="...">` 控制宽度/圆角/阴影

## 2026-12-15

### `/` 命令人话化：不再让用户面对 zoom / #111827
- 斜杠菜单改为子菜单结构：本页动画 ▸（逐条出现、按编号出现、本页换页：平移/淡入/缩放/凸面/凹面/跟随全局）、本页背景 ▸（背景色：深蓝/暖白/浅灰/纯黑/暗红/墨绿/紫色、渐变背景、背景图片、清除背景）、排版与提示 ▸（两栏/三栏/提示框）、本页设置…
- 背景色与换页动画选择直接调用 `updateSlideMeta` 写入当前页并刷新预览，用户看不到十六进制与 data-* 属性
- 验证：编译通过；底层 updateSlideMeta 已有 SLIDEMETA 探针覆盖；安装版重建

## 2026-12-15

### `/` 命令补齐 Reveal 全部单页功能
- 斜杠菜单 Reveal 分组扩展为：片段动画、分步编号片段、单页换页动画、背景色、背景图、渐变背景、两栏/三栏布局、提示框，以及新增的「本页设置…（动画 / 背景色）」直接打开当前页设置弹窗
- 基础项（表格/图片/公式块/代码块/Mermaid/分页/演讲者备注）保持不变；所有 RevealCatalog 条目（除 frontmatter 文档级配置外）均可在 `/` 菜单找到

## 2026-12-15

### 单页独立动画与背景色
- 解析器：每页开头的多条 `<!-- .slide: … -->` 注释现在会合并（以前只处理第一条），备注注释可共存
- 新增 `MarkdownPipeline.updateSlideMeta`：按页设置/清除 `data-transition` / `data-background` / `data-background-gradient`，保留其他页与正文
- 编辑器 UI：侧栏幻灯片右键「本页设置…」、显示菜单「本页设置…」→ 弹窗选 换页动画（跟随全局/slide/fade/zoom/convex/concave/none）与 背景颜色（跟随主题/自定义色/深蓝/纯黑/纯白/浅灰/暗红/墨绿/紫色）；只写当前页注释并实时刷新预览
- 修复模板「Reveal 功能总览」渐变+zoom 页：两条 slide 注释现在都生效（SLIDEMETA_TPL zoomSlide=true bgGradient=true）
- 验证（SD_SMOKE_SLIDEMETA）：多条注释合并、设置/清除属性、其他页与正文保持不变

## 2026-12-15

### Reveal 速查表 + 一键插入 + 功能总览模板
- 新增 `RevealCatalog`（16 条 Reveal 写法：分页、备注、fragment、分步编号、单页动画、背景色/图/渐变、两栏/三栏、提示框、行内/块级公式、Mermaid、代码块、frontmatter）与 `⟪cursor⟫` 占位符机制
- 新增 `RevealHelpWindowController`：帮助 → **Reveal 速查表… ⌘/**，搜索框 + 分类下拉 + 功能/写法两列表格 + 语法预览 + 「插入到编辑器」按钮（双击/回车也可插入），浮动窗口不随失焦消失
- 斜杠命令菜单追加 Reveal 分组：片段动画、分步编号片段、背景色、背景图、单页换页动画、两栏布局
- 插入菜单新增「Reveal 功能」子菜单（按分类分组，直接插入并定位光标到占位处）
- 新建模板新增「Reveal 功能总览」（reveal-kit），一份可播放样例覆盖全部特性（片段、背景、两栏、公式、Mermaid、代码、备注）
- 验证（SD_SMOKE_REVEAL）：fragment 插入光标在占位、bg/columns 插入成功、模板 15 个且含 fragment/bg/mermaid、速查窗口 visible=true

## 2026-12-15

### 修复：输入 `---` 被系统智能替换破坏
- 原因：NSTextView 默认开启 macOS 智能破折号/智能引号/文本替换，`---` 会被自动改成单个长破折号，影响分页符 `---`、YAML 与代码示例
- 修复：编辑器关闭 `isAutomaticDashSubstitutionEnabled` / `isAutomaticQuoteSubstitutionEnabled` / `isAutomaticTextReplacementEnabled` / `isAutomaticSpellingCorrectionEnabled` / `isAutomaticLinkDetectionEnabled`（拼写检查下划线保留）
- 验证（SD_SMOKE_DASH）：`dashOff=true quoteOff=true`；整段输入 `---` → `[---]`，逐字符输入 → `[---]`

## 2026-12-15

### 编辑器三期：表格键盘编辑、代码块智能、/ 命令、打字机、全库搜索
- `MarkdownTextView`：表格内 Tab/Shift-Tab 在单元格间移动、行尾 Tab 自动新增同列数空行；代码块内回车延续缩进（`{`/`:` 自动 +4 空格）、输入 ```lang 回车自动生成空白行+收尾 ```；块内 Tab 4 空格；`/` 行首触发斜杠命令回调；打字机模式居中滚动
- 插入菜单新增「格式化表格」「Mermaid 图」；`MarkdownEditing.formatTable` 对齐列宽并补齐分隔行
- 斜杠命令菜单：表格/图片/公式块/代码块/Mermaid/分页/演讲者备注（先删掉 `/` 再插入，锚定光标位置弹出）
- 显示菜单新增「打字机模式」开关（muyan.typewriter 持久化）
- `LibrarySearchWindowController`：编辑菜单「在演示库中搜索… ⇧⌘F」，递归搜库内 .md，显示 文件:行+内容，双击/回车打开并跳到该行/页
- 验证（SD_SMOKE_EDITOR3）：FENCE autoClosed=true、INDENT kept=true、TAB selected=[B] 行数 4、格式化表格对齐、typewriter=true、全库搜索 hits=2 窗口可见

## 2026-12-15

### 编辑器二期：智能粘贴、选区格式条、Markdown 诊断、版本快照
- `MarkdownTextView`：新增 `paste` 拦截（截图/图片→`assets/<文档>-时间.png` 并插入；TSV→GFM 表格；选中文字粘贴 http(s) URL→`[文字](url)`）、右键上下文菜单（加粗/斜体/行内代码/链接）、`onFormat` 回调
- `SelectionFormatBar`：选区上方浮动胶囊（B/I/</>/🔗/H1/H2/•/❝），按钮 `refusesFirstResponder` 不丢选区；滚动/取消选区自动隐藏
- `MarkdownEditing`：`markdownTable(fromTSV:)`、`toggleLinePrefix`（标题按层级切换、列表/引用切换）
- `MarkdownDiagnostics` + 状态栏 ⚠ N：未闭合围栏、frontmatter 异常、`$` 不成对、本地图片缺失；菜单点击跳到对应源码行
- `DeckHistory`：保存前把磁盘旧版快照到 App Support（每文档保留 10 版）；文件 → 历史版本 ▸ 可恢复（恢复前当前版本也会先入快照）
- 验证（SD_SMOKE_EDITOR2）：TSV 表格、图片写入 assets、诊断 ⚠1、选区条显示、H2 切换全部通过

## 2026-12-15

### 菜单整理：去重 + 观众窗收进子菜单
- 显示菜单重排为四段：布局（分栏/大纲/专注/焦点到预览）、演示（开始/结束/编辑当前页 ⌘E/主题与动画）、观众窗子菜单、编辑器窗口/重新渲染
- 删除重复/遗留项：`观众窗（全屏放映）`（与 打开/关闭观众窗 重复）、`演讲者窗 ⌘P`、`关闭演讲者窗`、`演讲中编辑内容 ⌘E`（与 编辑当前页 重复，保留一个 ⌘E 聚焦实时编辑器）；移除无用的 `quickEditAction`
- 高级选项（使用独立演讲者窗 / 独立演讲者窗铺满本机屏）和 `移到…`（显示器/桌面）收进 **显示 → 观众窗 ▸** 子菜单
- 文案更明确：`打开目录…` → `打开文件或目录…`；`用户模板目录…` → `打开用户模板目录…`
- 验证：AX 读出显示菜单 14 项、观众窗子菜单 6 项，结构与预期一致

## 2026-12-15

### P0/P1 收口：多屏桌面分组、响应式 HUD、语言即时生效、探针迁移、导出回归
- `DesktopSpaces`：Space 增加 `displayID / displayLabel`，通过 CGDisplay UUID 匹配 SkyLight 显示器；HUD 与菜单的桌面按显示器分组；`moveAudience(toSpaceID:)` 跨显示器时先切到目标屏（外接→全屏 / 主屏→浮窗）再设置 Space
- HUD 宽度响应式：窗口 ≥1200 → 320、≥1020 → 280、否则 240；窗口 <1150 时自动收起 168pt 提纲，窗口放大恢复（`windowDidResize` 实时重算）
- 设置切换语言即时生效：`L10n.changedNotification` → 重建菜单栏、刷新编辑器 chrome（模式/侧栏/开始演讲/状态栏/预览信息）与 HUD 文案，并重开设置窗；不再弹「重启后生效」
- 冒烟探针收口：AppDelegate 中 1200 行 `SD_SMOKE_*` 迁入 `Sources/Muyan/DebugProbes.swift` 的 `installDebugProbes()`，AppDelegate 1646→446 行
- 导出回归通过：PNG 序列 6 页、PDF 6 页 950,583 字节
- ROADMAP/PROGRESS 同步当前行为（单屏观众浮窗、多屏移动等过时描述已修正）

## 2026-12-15

### 应用名本地化：中文系统显示「幕演」，英文系统显示「Muyan」
- `build_app.sh` 生成 `Contents/Resources/zh-Hans.lproj/InfoPlist.strings`（CFBundleDisplayName/CFBundleName=幕演）和 `en.lproj`（Muyan），并写入 `LSHasLocalizedDisplayName=true`、`CFBundleDevelopmentRegion=en`、`CFBundleLocalizations`
- Info.plist 基础值改为 Muyan（英文回退），同时修正文档类型名本地化
- 安装后重新注册 LaunchServices；验证：Finder `displayed name` = 幕演，系统菜单栏应用菜单 = 幕演（进程名仍为 Muyan，bundle 文件名 Muyan.app 不变）

## 2026-12-15

### 演讲中顶栏重新支持双击缩放
- 原因：进入演讲时顶栏 `headerBar` 和面包屑 `frontBar` 都被隐藏，顶部 60pt 成了空白死区，双击没有视图接收
- 修复：演讲时在窗口顶部安装透明 `presentZoomStrip`（`ZoomHeaderView`，left 留 86pt 给红绿灯，盖住 60pt 标题区），双击即 `window.zoom(nil)`；退出演讲隐藏
- 面包屑行在演讲中保持可见（`frontBar.isHidden = false`），其上的双击/拖动同样生效
- 真机验证（放映中 CGEvent 双击空白顶栏 (400,90)）：1280×780 → 1512×949 → 1280×780

## 2026-12-15

### 修复：接副屏不自动转移 + 可手动选副屏
- 根因：屏幕变化通知的 observer 只注册在非集成演讲路径，集成演讲提前 return → 从未监听。现在注册移到 `startPresentation` 开头，`endPresentation` / `finishPresentation` 都注销
- HUD「⇥ 桌面…」改为「**⇥ 移动…**」，菜单分两组：**显示器**（内建/外接，标出观众窗在主窗口所在）与**当前显示的桌面**；点某个显示器即把观众窗移过去：外接屏→无边框全屏，主窗口所在屏→本地浮窗
- 菜单栏「将观众窗移到」子菜单同步加入显示器列表
- 真机双屏（Built-in Retina + SSN-24）实测：通知触发后观众窗自动到 SSN-24 `external=true level=25 frame=(1512,-98,1920,1080)==screenFrame match=true`；手动选主屏回到浮窗 `(857,20,635,357)`

## 2026-12-15

### 观众窗全屏：真正盖住菜单栏 + 顶部悬停控制条
- 本地全屏观众窗窗口层级提升到 `.mainMenu + 1`（25），铺满屏幕时盖住系统菜单栏，不再看到顶部系统工具栏
- 全屏时在窗口顶部装 44pt 透明悬停条 `AudienceHoverBar`：鼠标移到最上方时滑出 macOS 风格红/绿圆点（关闭观众窗 / 退出全屏），移开即隐藏
- 修复退出全屏丢位置：`exitFill` 先保存 `savedWindowedFrame` 再 teardown，实测恢复到 (857,20,635,357)
- 验证：`AUD_FILL level=25 hoverBar=true frame=(0,0,1512,982)`；退出 `frameRestored=true`

### 接上副屏自动转移到副屏并全屏
- 演讲中监听 `NSApplication.didChangeScreenParametersNotification`：检测到第二块屏（非编辑器所在屏）时，观众窗自动 `present(on: external)` 无边框全屏到副屏并同步当前页，HUD「⇥ 桌面…」按钮随之隐藏
- 副屏拔出时自动回到本机浮窗（保留当前页），HUD 按钮恢复
- 验证：单屏下投递通知无异常（`SCREENCHANGE presenting=true audVisible=true`）

## 2026-12-15

### 观众窗点绿色缩放按钮 = 真全屏（无边框铺满屏幕）
- 单屏浮窗观众窗拦截绿色缩放按钮（重设 zoomButton target/action + `windowShouldZoom`）：点击后切为无边框（borderless）铺满当前屏幕，覆盖菜单栏与标题栏，不进入系统原生全屏 Space
- 再点菜单 显示 → 切换观众窗全屏、或按 Esc 恢复原浮窗位置和大小；Esc 只退出全屏不结束演讲，再按一次才结束
- 无边框全屏时也装了本地 Esc 监听（演示外手动打开观众窗也能退出）
- 验证：`AUD_FILL filled=true style=0 frame=(0,0,1512,982)==screen`；`AUD_UNFILL style=32779 titled=true frameRestored=true`

## 2026-12-15

### 观众窗可移动到指定桌面（列出桌面后选择）
- 新增 `Sources/Muyan/DesktopSpaces.swift`：通过 SkyLight `CGSCopyManagedDisplaySpaces` 列出各桌面，`CGSMoveWindowsToManagedSpace` 把窗口移到指定 ManagedSpaceID（私有 API 走 dlsym，符号缺失时降级为空/无操作）
- HUD 按钮改为「**⇥ 桌面…**」：点击弹出桌面菜单（「桌面 1（当前）」「桌面 2」…），选哪个就移到哪个桌面
- 菜单栏 **显示 → 将观众窗移到** 改为同样列出桌面的动态子菜单（用 `menuNeedsUpdate` 刷新）
- 验证：`SPACES: 桌面 1[id=1,current] | 桌面 2[id=3]`；移到桌面 2 后 `windowSpaces=[3]`，移回后 `windowSpaces=[1]`，按钮可见

## 2026-12-15

### HUD 增加「⇥ 本桌面」按钮
- 演讲控制面板标题栏右侧新增 `⇥ 本桌面` 按钮（仅单屏浮窗模式显示）：一键把观众窗移到当前桌面
- 双屏/全屏无边框观众窗时该按钮自动隐藏
- 坑：`NSWindow.StyleMask.borderless` 是空集合，`styleMask.contains(.borderless)` 恒为 true → 用 `contains(.titled)` 判断是否普通窗口
- 验证：`moveHidden=false moveFrame=(227,-7,75,27) windowedAud=true`；点击路径 `SINGLEAUD_MOVED visible=true behavior=4`

## 2026-12-15

### 观众窗归属单个桌面（Space）
- 单屏观众浮窗不再 `canJoinAllSpaces`（以前会同时出现在每个桌面）：窗口只属于一个 Space，可在调度中心拖动，或切到目标桌面后用菜单 **显示 → 将观众窗移到当前桌面**
- 观众窗恢复可见标题栏，方便拖动换桌面
- 全屏观众窗也去掉 `canJoinAllSpaces`（保留 `fullScreenAuxiliary`），不再所有桌面都显示
- 验证：`SINGLEAUD behavior=4 (.managed) titleVis=0(visible)`；调用移动后 `visible=true behavior=4`，翻页同步正常

## 2026-12-15

### 单屏模式：本机可见的观众窗（16:9 浮窗）
- 集成演讲在只有一块屏幕时，不再只有编辑器里的预览：同时打开「观众窗」为普通可移动/可缩放 16:9 浮窗（floating、不抢键盘焦点），默认停在右下角
- 翻页仍由编辑器驱动，观众窗同步跳页；关闭观众窗不会结束集成演讲（编辑器里的预览/HUD 仍在）
- 双屏仍走原来的全屏无边框观众窗
- 验证（SD_FORCE_SINGLE=1）：`SINGLEAUD audVisible=true audKey=false frame=(857,20,635,357) editorVisible=true hud page=1`，翻到第 3 页 `audIndex=[2,...] hudPage=3`

## 2026-12-15

### 安装位置改为 /Applications
- `Scripts/build_app.sh` 默认目标从 `~/Applications` 改为 `/Applications`，系统「应用程序」文件夹里可直接看到（之前装在用户目录 Applications，Finder 侧栏「应用程序」看不到）
- 旧 `~/Applications/Muyan.app` 移入废纸篓；重新注册 LaunchServices 并启动验证：进程 `/Applications/Muyan.app`，欢迎窗正常

### 应用图标（Assets/AppIcon.icns）
- 新图标：深灰圆角方底（参考 Presenter-Dark.icns）+ 青蓝渐变叠层幻灯片与播放三角、支架、右上 ✦ 星芒（参考 AppIcon.icns 的青色系）
- 生成脚本 `Scripts/make_icon.py`（PIL 绘制 3x 超采样 → 10 档 iconset → `iconutil`），1024 预览在 `build/AppIcon-1024.png`
- `build_app.sh` 拷贝 icns 并写入 `CFBundleIconFile` / `CFBundleIconName`；启动时设置 `NSApp.applicationIconImage`，欢迎页图标同步生效
- 验证：plist 读回 `AppIcon`、bundle 内 icns 550KB、codesign --deep --strict 通过

## 2026-12-14

### 清理死代码：删除本页编辑面板与演讲中快速编辑浮层
- 删除 `SlideEditPanel.swift`；移除 EditorWindowController 中的 `slidePanel` / `slideEditFreeze` / 快速编辑浮层
  （`quickContainer`、`quickTextView`、`showQuickEdit`、`commitSlideSource` 等）及对应 NSTextViewDelegate 扩展
- 移除依赖这些入口的旧探针（POINT / WATCH / PANELJUMP / SAVECHECK / EDITSLIDE / QE）
- 保留 `presentationIndex` 供开讲同步观众页；⌘E 仍聚焦实时编辑器
- 回归：CARET_SYNC、LIVEEDIT 通过；安装包重建成功

### 取消演讲 HUD 的「编辑本页 / 全文」弹出式入口
- PresentationHUD 头部只保留「演讲控制」标题，删除「编辑本页」「全文」两个按钮及回调
- 演讲时源码编辑器本来就可见可写：⌘E / 菜单「演讲中编辑内容」现在直接把焦点放进编辑器并定位到当前页（`focusEditorForLiveEdit`）
- 演讲中点击预览画面里的元素：光标定位到对应源码行，不再弹小面板
- 验证：`LIVEEDIT present=true hud page=3 caretSlide=2 inMem=true onDisk=true`（放映中直接打字、页面不跳、自动保存成功）
- 独立演讲者窗口（非集成模式）自带的快速编辑面板保留，因为那种模式下看不到编辑器

### 顶栏双击缩放窗口
- 新增 `ZoomHeaderView`：顶栏 / 面包屑行的空白处双击（clickCount == 2）调用 `window.zoom(nil)` 放大到屏幕可用区域，再双击还原
- 控件（模式分段、✦、☀、开始演讲、侧栏按钮）仍各自响应单击，不受影响
- 验证：真实 CGEvent 双击 (500,102)：1280×780 → 1512×949 → 1280×780

### 演讲时常驻窄提纲（168pt）
- 进入演讲时不再收起侧栏：显示 168pt 宽的「幻灯片」提纲，隐藏分段/＋/‹ 头部控件，顶部内缩到 4pt
- 翻页时高亮当前页并滚动可见（与编辑器光标同步跳转联动）
- 退出演讲恢复 236pt 侧栏与头部控件；原本收起的侧栏保持收起
- 验证：CARET_SYNC 仍通过；集成演讲截图 present_outline

### 演讲时编辑器光标 / 提纲随翻页自动跳转
- Reveal 翻页（键盘、按钮、点画面）触发 `previewSlideChanged` 时，编辑器光标移到该页源码起点并滚动到可见（不改焦点，不打断放映）
- 左侧「幻灯片」提纲同步选中当前页并滚动显示
- 结束演讲后光标就停在最后讲的那一页，便于继续改稿
- 验证：`CARET_BEFORE line=1 slide=0` → 第 4 页 `line=39 slide=3 outlineRow=3` → 第 2 页 `line=15 slide=1 outlineRow=1`

### 顶栏控件加大：模式切换 / ☀✦ / 开始演讲更显眼
- 模式分段：`controlSize .large`、字号 13、每段宽 58、高 30
- ☀ / ✦ 圆形按钮：32×32（原 26×20 级），字号 17
- 「▶ 开始演讲」：高度 32、最小宽 120、字号 14 semibold
- 侧栏「幻灯片 | 演示库」：字号 12、每段宽 66、高 28；＋/‹ 同步放大
- 验证：AX 实测 Present 122×34（原 74×18），✦ 34×34（原 28×20）

### 设置中心：外观模式移到通用页第一行
- 设置 ⌘, → 通用 最上方即「外观」下拉：跟随系统 / 白天（浅色）/ 黑夜（深色），持久化到 `muyan.appearance`
- 同步联动 `NSApp.appearance` 与编辑器纸面、顶栏/侧栏/预览舞台配色
- 验证：AX 读取首个下拉值为当前外观，选项含三项

### 修复：黑夜模式下演讲者 HUD 面板发白、备注看不清
- 根因：HUD 用 `NSColor.windowBackgroundColor.cgColor` 给 layer 设背景，**cgColor 在赋值时快照当前外观**，深色模式下仍是浅色底，白字不可读
- 修法：`viewDidChangeEffectiveAppearance` 里用 `performAsCurrentDrawingAppearance` 重算 layer 背景与下一页边框；备注文字改 `.labelColor`
- 验证：`SD_SMOKE_PRESENT` 集成模式截图 hud_dark（深色面板、备注/下一页可读）

### 修复：白天模式仍有黑色块
- 根因：顶栏(0.145)/面包屑条(0.165)/已保存胶囊(0.24)/预览舞台(0.12) 背景色写死深色
- 修法：统一由 `refreshChromeColors(dark:)` 按明暗取色（白天 0.965/0.925/0.86/0.90），外观切换时实时刷新
- 顺带：演讲 HUD 备注文字 `.black` → `.labelColor`（深色模式下也清晰）
- 验证：白天截图 editor_light2；切回默认黑夜

### 白天 / 黑夜模式
- 新增 `muyan.appearance`（system / light / dark）：控制 `NSApp.appearance`，编辑器纸面（`editorDark`）随外观联动
- 顶栏 ✦ 左侧新增 **☀ / ☾ 切换按钮**（一键白天↔黑夜）；设置 ⌘, → 通用 → **外观**（跟随系统 / 白天 / 黑夜）；显示 → 外观 同步入口
- 行号槽与当前行高亮随纸面明暗自适应；移除窗口写死的 darkAqua 与 ✦ 弹层强制深色
- 验证：`APPEARANCE_INIT dark/darkPaper=true` → `LIGHT aqua/false` → `DARK darkAqua/true`

### UI P2：缩略图导航 · 悬浮画布 · 行号与当前行高亮
- 侧栏每页改为 **84×47 缩略卡片**（按主题明暗着色 + 页标题）+ 标题/备注两行，行高 56
- 预览改为 **深色舞台上居中的 16:9 悬浮画布**（627×353 @ 683×685 舞台，四周留白）；进入演讲时自动切回铺满布局，退出恢复
- 编辑器左侧 **行号**（LineNumberRulerView，按行片段对齐）+ **当前行淡色高亮**（随光标刷新）
- 修复：画布约束优先级导致窗口被压到 1280×545 → 弱约束降到 250 后恢复 1280×780
- 说明：缩略图是按主题着色的卡片式预览（非每页离屏渲染）
- 验证：P1 preview=627x353 stage=683x685；演示模式 AF/恢复 正常；窗口 1280×780

### 再次核对草图：顶栏只留 ✦ 图标，侧栏加宽到 236
- 顶栏里的主题/动画下拉框在草图中不存在 → 收进 **✦ 图标弹层**（点击弹出主题/动画选择）
- 顶栏顺序对齐草图：红绿灯 → 文件名+路径 → 编辑/分屏/预览 → ✦ → 蓝色「▶ 开始演讲」
- 侧栏宽度 176 → **236**，贴近草图比例
- 仍未一致（如实记录）：缩略图导航、预览悬浮画布留白、行号/当前行高亮
- 验证：`✦` 位于 (1277,91)，Present (1313,92)，右侧留白 9pt；窗口 1280×800

### 布局对齐草图：full-size 内容 + 自绘顶栏（红绿灯在顶栏内）
- 窗口改为 `.fullSizeContentView` + 透明标题栏 + 隐藏系统标题，内容延伸到标题栏下
- 顶栏加高到 60pt，标题左侧留 86pt 让开红绿灯；第二行加高 40pt，并在侧栏与面包屑之间加竖分割线
- 效果：一条顶栏（红绿灯 · 文件名/路径 · 编辑/分屏/预览 · 主题/动画 · 蓝色开始演讲）+ 第二行（幻灯片/演示库 ＋ ‹ | 📄 文件/Markdown · 已保存胶囊）
- 验证：安装版窗口 1280×800；AX 查询主按钮位于右上（1313,92）右侧留 9pt

### 视觉对齐草图：深色顶栏 + 面包屑 + 侧栏 ＋/‹
- 编辑器窗口改用深色外观（`darkAqua`），编辑器默认深色纸面（首次启动；仍可在设置里改回浅色）
- 顶栏：文件名加粗 + 路径、居中 编辑/分屏/预览、右侧主题/动画下拉 + **蓝色「▶ 开始演讲」**
- 第二行：左侧保留 `幻灯片 | 演示库` 并新增 **＋（新建）** 与 **‹（收起侧栏）**；右侧为 `📄 文件 / Markdown` + **已保存 HH:mm** 胶囊
- frontmatter 详情移入状态栏（主题 · 动画），面包屑只保留文件身份
- 验证：安装版窗口 1280×828，深色外观与草图结构一致

### 对齐草图：去掉双层工具栏，统一为一条顶栏
- 隐藏系统 NSToolbar，把 **主题 / 动画 / 开始演讲** 并入窗口内顶栏（右侧），与 编辑/分屏/预览 同一行
- 顶栏按钮随状态变化：开始演讲 ↔ 继续演讲 ↔ 结束演讲
- `showWindow` 时强制 `adjustSubviews()`，修掉侧栏与摘要条顶部被裁切的问题
- 验证：安装版窗口 1280×828（工具栏隐藏后高度），示例文档正常显示

### 热修复：新建/打开后编辑器窗口 0×0（看不见）
- 根因：P0 顶栏 `header` 参与 Auto Layout 但未设 `translatesAutoresizingMaskIntoConstraints = false`，
  autoresizing 生成的 0 尺寸约束与手动约束冲突，AppKit 把窗口宽度压成 0（进程在、窗口“打开”但不可见）
- 修法：header 关闭 autoresizing 约束转换；内容根视图给定初始 frame
- 验证：`P1 win=1280×880 content=1280×828 visible=true`；安装版打开示例窗口 1280×880 可见

### UI P1：侧栏行信息与预览工具条
- 幻灯片侧栏行高 34，两行显示：`序号 标题` + `● 有备注 / 无备注`（备注徽标青色）
- 预览区顶部新增状态条：`16:9 · 第 x/y 页 · ● 实时`，随翻页实时更新
- 说明：本轮是信息型导航（标题+备注），真正渲染缩略图需要离屏截图，留作 P2 可选项
- 验证：`P1 info=[16:9 · 第 1/6 页 · ● 实时] rowH=34 notes=[1,1,0,0,0,1]`

### UI P0：顶栏模式切换、frontmatter 条、预览舞台、状态栏
- 新增窗口内顶栏：左侧文件名 + 路径，中间 **编辑 / 分屏 / 预览** 分段（⌘1/⌘2/⌘3，可在显示菜单切换）
- 编辑区顶部新增 **frontmatter 摘要条**（主题 · 动画 · 页码）+「跳到正文」；打开文档自动滚过 frontmatter
- 预览区改为 **深色舞台 + 圆角画布**，与编辑区视觉分离
- 状态栏补充当前主题/动画；演示开始/结束时自动隐藏与恢复顶栏，并保留用户视图模式
- 验证：`MODES_SPLIT/EDIT/PREVIEW/BACK` 四种状态左右面板显隐与 chips/status 正确

### 移除独立「演示库」窗口（入口与侧边栏重复）
- 删除 `LibraryWindowController` 与菜单「演示库…（⌘⇧L）」、欢迎页「浏览演示库…」
- `DeckNode` 抽到独立文件，继续供编辑器侧边栏使用
- 演示库根目录仍可在 设置 → 演示库、侧边栏右键、文件 → 设置演示库文件夹… 中配置
- 验证：侧栏 `SIDEBAR decks=2`、设置 `SETTINGS_LIB`、模板 14 全部照常

### 取消「多窗口 / 多文档标签页」计划
- 按用户决定正式取消该功能：不引入窗口级 Document、不做多编辑器窗口
- 多份演示的切换统一走 **编辑器侧边栏文件树 + 演示库窗口**（单文档模型，打开即切换）
- 代码中不存在多窗口实现，无需回滚；文档状态标记为「已取消」以防再次排期

### 修复：模板列表点不中、界面混乱 → 改为下拉选择
- 根因：模板行放在高度写死的滚动容器里，行落在容器可视高度之外，点击命中不到；搜索重建还残留「没有匹配的模板」
- 改法：模板区换成单个 **NSPopUpButton**（「模板名 — 结构说明」），原生滚动、任意行都可点；移除搜索框与空状态
- 验证：`NEWDECK_SELECT: 4:tech`（下拉切到技术分享并刷新预览）

### 模板库扩充到 14 个（新增 10 个场景）
- 新增：技术分享、学术报告、开题答辩、产品发布、项目汇报、数据故事、培训工作坊、叙事演讲、复盘总结、闪电演讲
- 全部中英双语、含备注位；技术分享带 Mermaid 架构图，学术报告带 LaTeX 公式，项目汇报/数据故事/复盘带表格
- 每份 5–7 页，模板列表可滚动 + 搜索；用户模板目录保持不变
- 验证：`TEMPLATES all=14`，逐份渲染 `TPL <id> slides=N` 全部成功
- 按哥的决定：**不做多窗口**，聚焦模板与单文档体验

### 新建面板：模板可搜索、可滚动
- 模板列表从写死的竖排改为 **NSScrollView + NSStackView**，模板再多也不会溢出
- 增加 **搜索框**（按标题/副标题过滤，无结果有提示）
- 现状数据：内置模板 4 个（空白 / 经典结构 / 教学课件 / 产品提案）+ 用户模板；Reveal 自带主题 **11 套**
- 用户模板目录：`~/Library/Application Support/Muyan/templates/`（放 .md 即出现在列表）
- 验证：`TEMPLATES all=4 themes=11`

### 设置中心新增「演示库」页签
- 设置（⌘,）现在有 **通用 · 演示库 · 编辑器 · 主题** 四个页签
- 演示库页签显示当前根目录（缩略路径 + 完整 tooltip），提供「选择…」「在 Finder 中显示」「使用默认位置」
- 改根目录立即广播 `MuyanLibraryChanged`，侧边栏与演示库窗口实时刷新；页签内的路径同步更新
- 说明文字明确：新建演示默认存到这里，侧边栏/演示库窗口显示这里的 .md
- 验证：`SETTINGS_LIB path=~/dev/Muyan/sample`

### 新建演示默认落在演示库；库外保存会提示
- 新建演示的保存面板**默认目录 = 演示库根目录**（`AppModel.newDeckSaveDirectory()`）
- 若用户存到库外，保存后弹窗询问「要把该文件夹设为演示库吗？」（设为演示库 / 保持现状）
- 根目录统一由 `AppModel.libraryRootURL()` 提供：侧边栏、演示库窗口、新建默认位置共用；默认当前文档目录，无文档则 `~/Documents/幕演`（自动创建）
- 新增菜单 文件 → 设置演示库文件夹…；根目录变更会广播 `MuyanLibraryChanged`，侧栏与演示库窗口实时刷新
- 验证：`NEWDECK_DIR sample inside=true outside=false`

### 编辑器侧边栏加「演示库」文件树
- 左栏顶部改为 **幻灯片 / 演示库** 分段切换；演示库页签直接显示根目录文件树（文件夹可展开，.md 为叶子）
- 单击/双击演示文件即载入编辑器，随手就能换一份演讲；右键菜单可「选择演示库文件夹…」「刷新」
- 根目录沿用 `muyan.libraryRoot`（与演示库窗口共用），默认当前文档目录
- 演讲开始/结束时侧栏保护逻辑不变（隐藏/恢复整块侧栏）
- 验证：sample 根目录 `SIDEBAR decks=2 sidebarVisible=true`

### 演示库（文件树）
- 新增「演示库」窗口：以文件树展示一个根目录下的所有 `.md` 演示（文件夹可展开，双击/回车打开）
- 根目录可「选择文件夹…」并记住（`muyan.libraryRoot`），默认取当前文档所在目录（无文档则 `~/Documents`）
- 底部显示「N 份演示」；「刷新」重新扫描
- 入口：菜单 文件 → 演示库…（⌘⇧L）、欢迎页「浏览演示库…」
- 验证：sample 目录 → `LIBRARY root=…/sample decks=2 visible=true`

### 欢迎页增加「最近演示」列表
- 欢迎页在三个入口下方列出最近打开过的演示（最多 5 个，文件名 + 目录），点击即打开；窗口高度随条目自适应
- 打开文档后会自动从列表移除过期路径（不存在的过滤掉）
- 验证：打开示例后重开欢迎页 `RECENTS count=1`
- 说明：当前仍是**单文档模型**（同一时刻只编辑一份），「最近」是入口而非并存的多标签；真正的多文件并存见后续计划

### 冷启动总是先给选择（欢迎页）
- 启动时若无文档：**只显示欢迎页**（新建 / 打开 / 示例），不再弹出空白编辑器；编辑器在选完后才出现
- 移除「下次启动直接进入编辑」开关与 `didOnboard` 标记——每次都让用户选
- 打开文档（含示例、最近文件）时自动关闭欢迎页并显示编辑器；Dock 重开在无文档时回到欢迎页
- 「新建演示」在欢迎页上也能用（sheet 挂在欢迎窗口）
- 验证：WELCOME_WINDOWS only 欢迎页 editorVisible=false；示例路径 EXAMPLE_OPEN 正常打开编辑器

### 调整：关闭讲者窗 ≠ 结束演讲
- 按哥的意见改为：关掉讲者视图只是收起控制台，**演讲继续**、观众屏停在当前页、编辑器主窗保留
- 重新开讲（⌘⏎/工具栏）会**恢复讲者视图**并回到最后讲的那一页；工具栏按钮会变成「继续演讲」
- 只有 Esc / 结束演讲 / 关掉编辑器且未在演讲时才会真正结束
- 验证：关窗后 presenting=true、viewActive=false、audience=true、page=4；恢复后 viewActive=true、page=4、audience=3；工具栏标签「继续演讲」

### 修复：演讲中关闭讲者窗后程序「失联」
- 根因 1：演讲中关掉编辑器窗口（内建模式的讲者窗）不会结束演讲 → 观众屏还在全屏、程序无主窗
- 根因 2：`applicationShouldTerminateAfterLastWindowClosed` 返回 true，且没有实现 `applicationShouldHandleReopen` → 最后窗口关闭后 Dock 点击无反应（进程已退出）
- 修法：编辑器 `willClose` 时若在演讲中则结束演讲；App 改为「最后窗口关闭不退出」；实现 Dock 重开 → 自动 `showEditorWindow()`
- 验证：EDITOR_CLOSE presenting=false、audience=false、editor=true；EDITOR_REOPEN key=true

### 修复：结束演讲后再次开始，窗口只剩全屏预览（HUD 消失）
- 根因：HUD 的分栏约束只在首次 `hud == nil` 时装配；退出时约束被禁用，第二次进入没有重建 → HUD 零尺寸
- 修法：每次进入演讲都重新 `activate` HUD 约束与 `preview → HUD` 的尾部约束（对象复用），退出时统一禁用
- 验证：两轮 start/stop：CYCLE2_ON hud=true splitX=0、931+320、工具栏隐藏；关闭后恢复 576

### 修复：编辑本页的内容没有落盘
- 根因：冻结期用 `textView.string = ...` 做静默更新，程序赋值**不触发 onChange**，因此没有调度自动保存，只改了内存
- 修法：静默更新后显式调度 1.5s 防抖保存；关闭面板时若 `isDirty` 且开了自动保存，再兜底 `save()` 一次
- 验证（磁盘读取）：输入后 2s 文件已含修改（DISK_SAVE inFile=true），关面板后仍为 true

### 修复（续）：关闭编辑闪第 1 页 —— 转场动画所致
- 探针证实：编辑器侧顺序为 hide → 初始化(第1页) → slide(目标) → show(目标)，隐藏逻辑本身没问题
- 真正可见的是 **Reveal 从第 1 页到目标页的转场动画**：重建期间强制 `transition: none`，落页后再恢复原转场；手动翻页动画不受影响
- 顺带修：从非首页开讲时，观众窗此前会先停在首页——现在开讲即对齐到当前演讲页
- 探针改为 `SD_DEBUG_PROBE=1` 才输出，避免污染日志

### 修复：关闭编辑时闪一下第 1 页
- 根因：Reveal 初始化总在第 1 页完成，之后才 `Reveal.slide(目标页)`；重渲染时肉眼看到一帧第 1 页
- 修法：模板在重建期间给 `#slides` 设 `visibility:hidden`，落到目标页后 `requestAnimationFrame` 再显示；关闭面板时去掉多余的二次 `Reveal.slide`
- 验证：加载完成后 `slidesVis=visible`、`ready=true`；页编辑后 page=2、其他页不动

### 编辑期间不再重渲染（消除「自动播放」观感）
- 之前每次输入都会整页重渲染（Reveal destroy/initialize），视觉上像在不停重播
- 现在冻结期只做**静默缓冲更新**（文本框 + doc.text + 防抖自动保存），不触发 render；HUD 页码/缩略图保持
- 关闭面板时只渲染一次，并把三块画面钉在编辑页；验证：输入 4 个字符期间 renders 恒为 1，Esc 后变 2 且 page=5

### 编辑本页期间冻结画面 + Esc 语义修正
- 面板打开期间进入 `slideEditFreeze`：忽略一切 `slidechanged`，预览/观众屏/HUD 钉在正在编辑的那一页；每次回写后再强制 `Reveal.slide(页)` 并对齐观众窗
- Esc 修正：本地监听按**安装顺序**调用（演讲总闸先于面板），所以总闸先判断「页编辑面板是否打开」——打开则只关面板，否则才结束演讲；`endPresentation` 也会兜底关闭面板
- 验证（真机点击+输入+按键）：freeze=true 期间 page/audience 恒定；Esc 后 panel=no-panel、presenting=true；→ 键翻到第 6 页且观众同步

### 修复：打开「编辑本页」后放映跳回第 1 页
- 根因 1：面板 `editor.string = source` 在成为 delegate **之后**赋值，触发一次“幽灵编辑”；300ms 后回写并重渲染
- 根因 2：演讲期间的重渲染用**隐藏的 markdown 光标**决定跳页（光标在第 1 页 → 整个 deck 被推回第 1 页）
- 修法：①面板先装载内容再设 delegate ②演讲模式下 `renderToPreview` 一律以 HUD 当前页为目标（光标不再参与）③演讲启动时主动 activate 应用
- 验证（真实鼠标点击 + 输入）：page 全程 5，面板长度 101→102 实时同步，观众屏不动

### 编辑本页改为独立小面板
- 点 HUD「编辑本页」不再用覆盖式浮层，而是弹出 560×439 的**浮动小窗口**（可移动、置顶、不影响放映）：只装当前页源码，标题显示「第 N / M 页」，底部「完成（⌘⏎）/ 关闭（Esc）」
- 边打字边同步：300ms 防抖 → `replaceSlide` 只替换本页 → 预览/HUD 实时刷新，页码不变
- 新增菜单「编辑当前页（⇧⌘E）」；演讲中点击预览元素也打开该面板并定位到对应行
- 验证：panelVisible=true slide=2 len=139；page2 改 / page1·3 不动；关闭后 presenting=true

### 演讲中编辑：可见入口 + 只改当前页
- HUD 顶部新增可见按钮 **编辑本页** / **全文**（不再只靠 ⌘E 记忆快捷键）；菜单项文案同步
- 页级编辑：`MarkdownPipeline.slideSource` 取出当前页源码 → 编辑 → `replaceSlide` 只替换该页块。frontmatter、分隔符、其他页**逐字节不动**（单测 18/18；冒烟：page2HasEdit=true / page1Untouched=true / page3Untouched=true）
- 修竞态：整段重渲染时旧页的 `slidechanged` 会晚到并把 HUD 页码打回第 1 页 → 程序性换页后 0.8s 内忽略迟到事件（验证 hudPage page=2 保持）

### 演讲中编辑内容（⌘E）
- 演讲界面按 ⌘E 滑出**快编面板**：只覆盖预览区（HUD 的备注/缩略图/计时保持可见），等宽源码、自动滚到当前页
- 350ms 防抖回写共享缓冲；`applyTextReplacementPreservingCaret` + 屏蔽 slidechanged → **不丢当前页**
- Esc 只收起编辑器（快编面板的监听注册在演讲总闸之后，优先生效）；再按 Esc 才结束演讲
- 演讲中点预览任意元素 → 直接打开快编面板并定位到那段源码
- 菜单文案改为「演讲中编辑内容（⌘E）」
- 验证：QE_OPEN qeOpen=true → QE_COMMIT contains=true（page 仍 1/6）→ QE_CLOSED presenting=true

### 修复：控制台缺「下一页」按钮、两框不等宽
- 「下一页」按钮创建了却没加进按钮行（被 spacer 顶出布局）→ 恢复为 上一页 / 下一页 / 结束演讲
- 下一页缩略图宽度写死 280pt，与 296pt 的备注框错位 → 改 `equalTo: stack.widthAnchor`，高度按 16:9 自动推导，两框严格等宽

### 演讲布局改版（P0+P1）
- **不再遮挡画面**：HUD 从覆盖层改为预览面板内的**真实分栏**（预览 931pt + 控制台 320pt，实测 931+320+28=1279=pane 宽），本机所见即观众所见
- **死白收掉**：控制台高度 hugs 内容，备注区固定 150pt；底部不再留 40% 空白
- **缩略图净化**：下一页缩略图用 `clean` 配置（无页码/进度/控件），左下图内的页码只剩 HUD 一处
- **信息层级**：顶部一行 `1/6`（22pt 半粗）+ 计时（等宽数字）；上一页/下一页大按钮、结束演讲红色弱化；备注空时显示「本页无备注」
- **沉浸**：演讲中隐藏编辑工具栏（新建/打开/主题/动画），只留播放画面与控制台；结束恢复
- 坑：HUD 里的 `NSTextView` / `NSScrollView` 在此面板中**不绘制**（glyphs 存在、像素为空，独立摆放也一样）→ 备注改用多行 `NSTextField`（原生占位符、可编辑），像素验证通过

### 修复：内建演讲模式里备注框不可见
- 根因 1：HUD 里的 `NSTextView` 没有初始 frame（演讲者窗里当年是显式设过尺寸的），文档视图高度 0 → 不绘制
- 根因 2：HUD 挂在 NSSplitView 上会被其布局直接拉伸，宽度约束失效；改挂到预览面板内部，并用固定 344pt 书写列宽 + `widthTracksTextView`
- 可见性：备注滚动视图改实底 `textBackgroundColor` + 1px 描边，深浅色模式下都清晰
- 验证：debug 输出 notesLen=15（首页备注）、notesW=344=scrollW、hudW=368

### 内建演讲模式：演讲者控制台并入编辑器窗口
- 新增默认演示方式：开讲时编辑器收掉 Markdown 面板与大纲，**实时预览铺满窗口**，右侧浮出演讲控制台（可编辑备注 / 下一页缩略图 / 计时 / 页码 / 上一页·下一页·结束演讲），外接屏仍单独放映——本机不再多一个窗口
- 「显示 → 使用独立演讲者窗」可切回原来的独立窗口模式（默认关）
- 修联动 bug：HUD 改备注会走整段替换，导致光标跑到文末、预览跳到末页；改为 `applyTextReplacementPreservingCaret` 保存光标与当前页，并屏蔽期间的 slidechanged（验证 caretSlide=3 不再变成 5）
- 验证：INTEGRATED_ON hud=true splitX=0 presenterVisible=false audienceMask=0；INTEGRATED_NAV page=4；HUD_NOTE_WRITTEN=true；结束后 splitX 还原 576

### 精简演讲者面板：撤掉重复的关闭按钮
- 删除面板顶部「关闭本窗」「观众窗 开/关」——演讲者窗已恢复标题栏，红叉就是关闭入口；投影窗仍可在「显示 → 打开 / 关闭观众窗」控制
- 面板只保留演讲控制：上一页 / 下一页 / 重置计时 / 结束演讲（PRESENTER_BUTTONS 验证）

### 编辑器内的「结束演讲」入口
- 工具栏 `开始演讲` 按钮改为**双向开关**：演讲中变成红点「结束演讲」，点即结束并回编辑器（验证 label 结束演讲 → 开始演讲）
- 状态通过 `AppModel.onPresentationChange` 回调实时同步；Esc 仍全局可用
- 工具栏显示模式改 `.iconAndLabel`，图标下显示文字，避免只剩符号（辅助功能树确认「新建/打开/结束演讲」）

### 调整：演讲者窗恢复普通可调窗口 + 关窗后编辑器始终可回
- 演讲者窗默认回到 **有标题栏的可调整窗口**（最小 900×600），「显示 → 演讲者窗铺满本机屏」仍保留为可选（默认关）
- 不再自动最小化编辑器（仅在选择铺满时才收起）；关闭任一演示窗都会把编辑器带回前台（去最小化 + orderFront），演讲本身继续
- 「显示 → 编辑器窗口（⌘0）」随时可把编辑器叫到前面
- 探针修正：`NSWindowStyleMask.borderless` 原始值为 **0**，`contains(.borderless)` 恒真，之前的 borderless 判断全是假象；改用 mask 数值判断（presenter=11 / audience=0）
- 验证：presenterMask=11 resizable=true、audienceMask=0、关讲者后 presenting=true 且 editorVisible=true

### 修复：铺满后找不到关闭窗口的地方
- 问题：演讲者窗铺满是无边框窗口，标题栏（含红叉）随之消失，用户无处可关
- 处理：演讲者窗右侧面板顶部新增两个可见按钮 **关闭本窗** / **观众窗 开/关**；「显示」菜单新增 **关闭演讲者窗**、**打开 / 关闭观众窗**
- 观众窗仍保持点击穿透（只由演讲者窗或菜单控制），Esc 依旧是「结束整场」总闸
- 验证：PRESENTER_BUTTONS 列出 6 个按钮，铺满截图中可见

### 修复：开讲后鼠标光标消失
- 原因：`CGDisplayHideCursor(displayID)` 的 display 参数在多个 macOS 版本上并不隔离，实际把所有屏幕的光标一起藏了（本机演讲者窗也失去鼠标）
- 处理：移除放映期的光标隐藏逻辑（投影屏保留箭头无碍），启动时对每块屏 `CGDisplayShowCursor` 兜底恢复
- 验证：FILL_ON 布局与关窗行为不变（borderless / editorMini=true / 结束后正常还原）

### 修正：三个窗口完全独立关闭
- 按哥的要求改回独立语义：编辑器 / 观众窗 / 演讲者窗各自关闭，互不牵连
- 演讲状态跟随「还有没有演示窗」：最后一个演示窗关掉后自动回到编辑器（恢复非最小化并定位到最后讲的页）
- 演讲中重开演讲者窗（⇧⌘P）会沿用铺满布局
- 坑：`windowWillClose` 触发时该窗口 `isVisible` 仍是 true，判断「是否已无演示窗」必须只看**另一个**窗口，否则最后关窗时不会收尾

### 演讲者窗铺满 + 窗口关闭的相互影响（已被上条取代）
- 开讲时演讲者窗默认**铺满本机屏**（borderless 伪全屏，非原生全屏；实测副屏仍正常放映，平均亮度 250），编辑器自动最小化；结束全部还原（验证 FILL_ON editorMini=true → AFTER_END editorMini=false）
- 新增「显示 → 演讲者窗铺满本机屏」开关（默认开，带勾选状态），演讲中切换实时生效
- 关闭行为改为非对称：**关演讲者窗 = 结束整场**（观众窗一起关，避免无人控制的放映）；**关观众窗 = 演讲继续**（演讲者窗保留，⇧⌘A 可重开投影窗）——验证 AFTER_CLOSE_AUDIENCE presenting=true
- 原因备注：演讲者原生全屏会让副屏全黑（实测亮度 0），故只能用伪全屏

### 修复：多屏放映时本机屏黑屏
- 原因：macOS 关闭「显示器各自拥有单独空间」时，窗口进原生全屏（toggleFullScreen）会把另一块屏一起压黑
- 方案：观众窗改为**无边框铺满副屏**（borderless + level mainMenu+1 + ignoresMouseEvents），不进全屏 Space；本机屏保持桌面，演讲者窗可见且保持 key 接收方向键
- 细节：光标只在观众屏隐藏（CGDisplayHideCursor 按 displayID），本机鼠标照常；结束演讲恢复窗口样式与光标（验证 borderless/ignoresMouse=true/key=演讲者窗，本机屏实拍无黑屏）

### 演示细节：回到最后一页 + 下一页缩略图
- 结束演讲时把编辑器定位到演讲者停留的那一页（光标 + 预览一起跳，`jumpToSlide`）——验证讲者停第 4 页、结束后 caretSlide=3
- 演讲者窗新增「下一页预览」实时缩略图：第二个 PreviewWebView 加载同一 deck 并随翻页 `goToSlide(next)`，末页钳制在最后一页（NEXT 探针 0→1、2→3、5→5）

### 演示流程收口（一个动作开始演讲）
- 工具栏把「观众窗 / 演讲者窗」两个按钮合并为 **开始演讲 ▶**（`muyan.present`），菜单加 ⌘⏎ / 结束演讲
- `AppModel.startPresentation()`：双屏时观众窗整屏落副屏（实测 1920×1080 @ x=1512）、演讲者窗居中于本机屏；单屏只开演讲者窗并给一次性提示（验证 present=true）
- 统一退出：Esc 全局监听 / 演讲者窗「结束演讲」按钮 / 关闭任一演示窗，都走 `endPresentation()` 回编辑器（PRESENT_OFF 只剩编辑器）
- 测试钩子 `SD_FORCE_SINGLE=1` 可在多屏机上验证单屏分支

### 平台 backlog + 探针打磨
- 导出 PDF / 图片序列：文件菜单两项；逐页切页 → WKWebView 快照（按 16:9 中心裁切，1280 宽）→ PNG 序列或 PDFKit 合成 PDF；导出时临时关闭转场并还原（验证 6 PNG + 6 页 PDF）
- 最近文件：打开成功即记录（最多 8 条），文件 → 打开最近 动态生成，支持清除（验证 RECENT 命中）
- 用户模板目录：`~/Library/Application Support/Muyan/templates/*.md` 自动并入新建面板，首标题作名称（验证 count=5）
- 探针诚实化：`hasHLJS` → `hljsBlocks`（pre code.hljs 数量）；`mathId` → `mathEngine`（实际 katex(local)，此前显示插件默认 mathjax2 有误导）
- 多文档标签页暂缓：需把 Document 提升为窗口级（当前 AppModel 单文档），已列 backlog

### 编辑器增强 · 第三梯队
- frontmatter 补全：⌥Esc 在 YAML 内提示 theme/transition/slideNumber 键与值（theme→11 主题、transition→6 动画、slideNumber→c/c/t/h/v），块外不触发（单测覆盖）
- 保存清理：设置新增开关（默认关），保存时去行尾空白、合并多余空行、补单个结尾换行（验证 CLEAN_SAVE 全 false + 文件已清洁）
- 修保存路径：`AppModel.save()` 改为委托编辑器 `save()` —— 此前 ⌘S 直接写 `doc.text`，绕过编辑器缓冲与清理设置
- 拼写检查开关：设置→编辑器，实时作用于 isContinuousSpellChecking/自动纠错/语法检查（验证 spell=true）
- 大纲拖动排序：拖拽行重排页面（`MarkdownPipeline.moveSlide`，frontmatter 保留、分隔符归一 `---`）（验证 0→2 顺序正确）

### M4 · 分发（进行中）
- 首启欢迎页：图标/标题/副标题 + 新建演示（↵）/打开文件夹/内置示例三入口 + 「下次启动直接进入编辑」；无文档且未标记时自动出现（验证 WELCOME_WINDOWS）
- 内置示例打进 Resources（ExampleSlides.md），示例按钮拷贝到 Application Support 并打开（验证 EXAMPLE_OPEN）
- 版本 0.4.0；App 菜单「检查更新…」打开 GitHub releases（轻量占位）
- 签名审计：`security find-identity -v -p codesigning` = 0 个有效身份 → 保持 ad-hoc；Sparkle 需 Developer ID + 公开 appcast，暂阻塞

### M3 · 渲染全覆盖与合规
- Mermaid 10.9.1 vendor 到 `reveal/mermaid/`（3.3MB），```mermaid 围栏自动转 `.mermaid` div 并本地渲染；按主题明暗自动选 mermaid theme（验证 MERMAID_SVG=2）
- 资产 staging 刷新改**清单对比**（相对路径+大小），修掉「新增目录不同步」：此前只看 reveal.js mtime（如 mermaid/ 永远进不了 App Support）
- 主题/公式/高亮抽查矩阵：black/white/league/dracula 各自 themeCss 命中、KaTeX 2 处、hljs、表格，scripts 全 file://
- `THIRD_PARTY_NOTICES.md`（Reveal/KaTeX/Mermaid/highlight/cmark-gfm/Yams/Source Sans 许可）打进 App Resources；「关于幕演」显示组件与版本

### 编辑器增强 · 第二梯队
- 点击预览跳源码：模板向 Swift 回传 `{line,col,h}`（页内局部行号），编辑器用「页基址行 + 行号-1」换算全文位置并聚焦（验证：SOURCE_CLICK_LINE=9，与段落行一致）
- 页面大纲侧栏：每页首行标题（`MarkdownPipeline.slideTitles`），点击直达、光标移动时自动高亮当前页；⇧⌘O 开关（验证：outline=6）
- 专注模式：⇧⌘D 收起预览与大纲、正文居中窄栏，再按恢复（验证：FOCUS_TOGGLED）
- 修复：`data-sourcepos` 是每页局部行号（此前误按全文行号跳转）

### M2 · 三窗正式化
- 事件级同步：PreviewWebView 挂 `slidechanged` 消息桥（弱引用 handler 防环）；演讲者换页 → 观众窗 `goto`（验证：PRESENTER page=2/6 → AUDIENCE [1,0]）
- 备注双向编辑：演讲者窗 NOTES 可直接写，400ms 防抖回写该页 `<!-- … -->`（新增 `MarkdownPipeline.updateNote`；验证：NOTE_WRITTEN_BACK=true）
- ⌘E 快编面板：演讲者窗内滑出全文档等宽编辑器（深色浮层，自动滚到当前页；350ms 防抖同步回编辑器；Esc 收起并回焦 deck）（验证：QUICK_WRITTEN_BACK=true）
- 演讲者窗控制条：页号 `2/6`、计时器、上一页/下一页；窗口打开即加载当前文档
- 踩坑：向其他窗口推送新 deck 时必须显式带 `jumpTo`，否则重载回第 1 页（模板 `current` 在 destroy/init 期间会被旧事件污染）

### 编辑器增强 · 第一梯队
- 底部状态栏：第 N/M 页 · 字数 · 保存状态（验证：STATUS 探针「第 2/6 页 · 190 字 · 未保存…」）
- 查找：⌘F 原生查找条、⌘G/⇧⌘G 下一个/上一个（Edit 菜单接 performTextFinderAction）
- Markdown 快捷键：⌘B 加粗 / ⌘I 斜体 / ⌘/ 行内代码 / ⌘K 链接（包裹选区）；回车自动续列表并递增序号、空项回车清除标记；Tab 缩进、⇧Tab 反缩进（验证：单测 11 项 + EDIT_BOLD）
- 插入菜单：分页 ---、演讲者备注、图片…、表格、公式块、代码块…（验证：EDIT_TABLE=插入含「列 1」表格）
- 拖拽图片进编辑器：自动拷入 `<deck>/assets/` 并插入 `![](assets/…)`（重名自动加 -1）
- 新模块 `MarkdownEditing`（纯函数：包裹/续列表/模板/字数），11/11 单测

### 文档体系
- 建立 `docs/`（Wiki 索引 / 架构 / 路线图 / 进度 / 维护规则 / 本文件）
- 仓库创建：https://github.com/zlizpro/muyan（private，main）

### UI 可读性
- 页码格式下拉改为说明式（3/6 · 当前页/总页数 等）+ tooltip（验证：GENERAL_POPUPS）
- 11 套主题加一句风格说明（Black · 深色 · 白字 等），下拉/列表/色卡/tooltip 同步（验证：GENERAL_POPUPS）
- 修复：语言下拉行因锚点未命中静默未插入（验证：GENERAL_LABELS 含 语言）

### 本地化
- `L10n.t(zh, en)` 运行时双语；设置→通用→语言（跟随系统/中文/English，重启生效）
- 全量替换 ~119 处 UI 文案；模板与动画名称双语（验证：en/zh 双跑 SETTINGS_TABS/WINDOWS）

### 设置
- 重做设置窗（普通 NSTabView，页签 通用/编辑器/主题；修复类名当标题的问题）
- 编辑器设置：字体家族、字号 11–20、行高 1.0–1.8、浅/深外观、自动保存（验证：Menlo@15 + dark + 1.5× 探针）
- 主题管理：内置/导入列表、导入 CSS、URL 导入、打开目录、删除导入、应用到当前文档

### 主题导入
- 主题改为目录扫描（`~/Library/Application Support/Muyan/reveal/theme/*.css`），未知 CSS 自动成卡
- 资产同步改为覆盖式拷贝（不删用户导入的主题）（验证：custom-test.css 全链路）

### 编辑器修复与体验
- 换页动画选择后自演示翻页（demoRan 验证）
- 编辑器浅色纸感 + 修复换主题后黑字黑底（高亮必须回刷基础字体/颜色）
- 预览跟随光标：`slideIndex` 索引器 + `goto` + 渲染 `jumpTo`（cur 3 场景验证）
- 修复 `slidechanged` 监听顺序、初始光标落在 EOF、插件脚本重复注入

### 命名与工程
- SlideDeck → **幕演 / Muyan**（bundle `dev.muyan.app`，App Support 迁移）
- Info.plist 注册 .md 文档类型；修复 open 事件早于窗口创建的冷启动时序

### 基础（M1）
- SwiftPM 工程、FSEvents C shim（SDK27 回调签名）、cmark-gfm/Yams 管线
- Reveal 4.3.1 + KaTeX 全量 vendor；`loadFileURL` 资产 staging
- 三窗骨架（编辑/观众/演讲者）、工具栏、示例 deck、10 项单测
