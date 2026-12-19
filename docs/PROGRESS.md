# 版本进度

> 最新发布：**v0.35.1**（2026-12-19）— 工具栏收纳 / 「⋯」分组弹层 / 斜杠补全本地化 / 补全弹窗残留修复；发布说明见 `docs/RELEASE_v0.35.1.md`。

# 进度

> 每次完成一项功能/修复，必须同步更新：本文件的「功能矩阵」与「指标」、[CHANGELOG.md](CHANGELOG.md)、[ROADMAP.md](ROADMAP.md) 的勾选框。

## 快照

> 未发布（v0.35.0 之后）：斜杠补全值标题全量中英本地化；编辑器关闭/失焦/最小化时自动收起补全弹窗。

> 未发布（v0.35.0 之后）：编辑器「⋯」改为分组弹层（页面操作/本页属性/文档与工具），属性行显示当前值。

> 未发布（v0.35.0 之后）：小尺寸/分屏编辑器工具栏 icon-only 折叠次级按钮，命令面板/文档设置在 ≥360pt 即可用。

> 未发布（v0.34.3 之后）：修复版式选择器「显示更多布局」点击不展开可见的问题（展开自动滚动到更多布局区）。

> 未发布（v0.34.3 之后）：斜杠弹窗按类别分组（常用操作/本页动画/背景/图片/媒体/幕演指令·各子类），分组标题不可选、方向键跳过。

> 未发布（v0.34.3 之后）：垂直子页斜杠入口置顶可见；slashEntries 同层命令优先；contextualSlash 旧 Marp 提示清理。

> 未发布（v0.34.3 之后）：斜杠命令全部 canonical 化——背景/全局层/图片/演示配置/data-state 均改写入 muyan 语法，无旧 .slide 模板残留。

> 未发布（v0.34.3 之后）：斜杠命令审计——可见文案全部 L10n；补齐 deck 级 autoAnimate/margin/minScale/maxScale 与页面嵌套 autoAnimate canonical 快捷项。

> 未发布（v0.34.3 之后）：DIRECTIVES_UNIFICATION_PLAN 收尾全部勾选；兼容分类改名「兼容语法（只读）」；COMPATIBILITY.md 合并入 COMPATIBILITY_MATRIX.md；README/文档引用统一。

> 未发布（v0.34.3 之后）：兼容层 Phase 2 完成——Marp/Slidev/Reveal legacy 适配器全部独立到 Compat/，MarkdownPipeline 仅保留 canonical 管线与公共 API 包装。

> 未发布（v0.34.3 之后）：兼容层收尾——scoped style 作用域 CSS 迁入 Compat/MarpCompat.swift。

> 未发布（v0.34.3 之后）：兼容层 Phase 2 继续——Marp fit/分步列表/![bg] 背景/指令延续全部迁入 Compat/MarpCompat.swift。

> 未发布（v0.34.3 之后）：兼容层 Phase 2——Marp/Slidev/Reveal legacy 适配器拆到 Compat/，MarkdownEditing 重复标签映射清理，速查兼容分类只读过滤修复。

> 未发布（v0.34.3 之后）：兼容层 Phase 1 净化——旧方言退为只读参考（补全/斜杠不推荐、速查禁插、删冗余 legacy 条目），新增兼容说明并合并入 COMPATIBILITY_MATRIX.md。

> 未发布（v0.34.3 之后）：图片图注 figure 样式、全屏图片 figure 兼容、两栏 column-count/grid 叠加清理完成。

> 未发布（v0.34.3 之后）：文档清账完成（Preflight 修复项、折叠默认值、ROADMAP 过期项）。

> 未发布（v0.34.3 之后）：排版护栏（健康提示 + 状态栏溢出/要点警告）与排版面板「整理本页」完成。

> 未发布（v0.34.3 之后）：Reveal 参数收尾完成——deck 级 autoAnimate 默认配置、补全来源标签、速查「默认差异」分类。

> 未发布（v0.34.3 之后）：layout: full 单图布局修复为真正 100% 铺满（cover，去边框/外边距）。

> 未发布（v0.34.3 之后）：所有 18 种布局统一支持骨架、排版面板、跨版式内容迁移与右键排版。

> 未发布（v0.34.3 之后）：选新布局自动迁移现有内容并打开排版面板；编辑器右键「排版本页…」支持无布局先选版式/有布局直接排版。

> 未发布（v0.34.3 之后）：新增工具栏「排版」本页表单面板（按版式字段解析/回写 Markdown，保留 extra）；「＋新页」改先选页型并插入完整骨架。

> 未发布（v0.34.3 之后）：新增 `::: col` 原生分栏语法（2/3 栏及以上自动等宽），双栏骨架与速查已改用该语法。

> 未发布（v0.34.3 之后）：紧凑「本页」菜单布局项改打开缩略图 LayoutPicker（不再弹出文字二级菜单）。

> 未发布（v0.34.3 之后）：布局选择器改缩略图卡片，常用 10 种 + 更多折叠；选布局自动为空白/占位页插入可编辑骨架，已有内容不覆盖。

> 未发布（v0.34.3 之后）：muyan 支持 width/height，补 margin/scale/媒体/视差/PDF 等 Reveal 参数，advanced 增加白名单与类型校验。

> 未发布（v0.34.3 之后）：新手模板 frontmatter 简化为 theme/transition/slideNumber，去掉 muyan 包装与冗余 size。

> 未发布（v0.34.3 之后）：新建演示封面不再硬编码蓝色渐变，跟随所选主题。

> 未发布（v0.34.3 之后）：窄宽度工具栏折叠为「本页 ▾」菜单（布局/背景/转场），字段加 tooltip，插入保留，⋯ 动态补全局入口。

> 未发布（v0.34.3 之后）：工具栏控件紧凑靠左成簇（不再分散/等间距拉开）。

> 未发布（v0.34.3 之后）：工具栏去重/改名、⋯ 菜单显示当前值+勾选、删除红色分组、边界禁用、特殊状态角标。

> 未发布（v0.34.3 之后）：全屏编辑工具栏三组等间距 + 内容最大 900pt 居中。


> 未发布（v0.34.3 之后）：工具栏改原生行内样式（去玻璃胶囊/投影、38pt 全宽编辑器顶部行、单行控件）。


> 未发布（v0.34.3 之后）：折叠设置块默认改回关闭，修复打开文档时 frontmatter 1–6 行看不见。


> 未发布（v0.34.3 之后）：移除重复编辑器 frontBar，Dock 移入编辑器顶部 50pt 行（不覆盖正文、文本 inset 14pt）。


> 未发布（v0.34.3 之后）：浮动 Dock 改手动 frame 布局，修复窗口缩到 873pt / 侧边栏收起后编辑器无法拉伸 / 预览空白。


> 未发布（v0.34.3 之后）：修复预览模式仍显示浮动 Dock（隐藏并停用约束，不撑宽左栏）。


> 未发布（v0.34.3 之后）：浮动 Dock 宽度上限 620 居中 + 两段式单 spacer + 工具阈值 560 + 浅色玻璃加厚。


> 未发布（v0.34.3 之后）：编辑器浮动 Dock 宽度跟随编辑器列自动扩展，宽列显示命令/文档设置。


> 未发布（v0.34.3 之后）：本页设置工具栏重构为编辑器列顶部浮动玻璃 Dock（自定义弹层、⋯ 收口、顶部 inset、外观跟随系统/浅色/深色）。


> 未发布（v0.34.3 之后）：新建演示窗口优化（收紧标题区、真实模板+标题实时预览、默认工作汇报、当前模板摘要）。


> 未发布（v0.34.3 之后）：新建演示窗口按方案 B 重做（两栏分组、模板卡片+更多下拉、主题/换页下拉、大预览、Auto Layout）。


> 未发布（v0.34.3 之后）：简洁视图默认开启（折叠开关默认 true，光标落到正文首行）。


> 未发布（v0.34.3 之后）：一键换风格预设（5 套主题/渐变/换页）；单测 85/85+4/4。


> 未发布（v0.34.3 之后）：合并 3 个子 Agent 成果（文档设置卡片、选区两栏按钮、缩略图联动、Preflight 非法枚举修复）；84/84+4/4。


> 未发布（v0.34.3 之后）：修复新建演示版面混乱：渐变背景走 Reveal slide-background、list: steps 支持 -/+/1.、layout:default 清空、center 列表居中、globalLayers 防重叠、默认模板修正。单测 72/72+4/4。


> 未发布（v0.34.3 之后）：页面操作菜单补齐页码/列表/自动动画/备注；MORE_OK: true。


> 未发布（v0.34.3 之后）：本页设置条背景图片选择器（自动复制 assets）。


> 未发布（v0.34.3 之后）：设置中心编辑页加入「折叠设置块（简洁视图）」开关。


> 未发布（v0.34.3 之后）：可选「简洁视图」折叠 frontmatter / muyan 块；FOLD_OK: true。


> 未发布（v0.34.3 之后）：命令面板纳入新建/示例/大纲/演示/设置/体检/导出等常用操作。


> 未发布（v0.34.3 之后）：大纲一键生成多页（插入菜单入口）；单测 71/71+4/4。


> 未发布（v0.34.3 之后）：真实 Reveal HTML 离屏渲染缩略图（320px、哈希缓存、合并请求）；THUMBRENDER_OK: true。


> 未发布（v0.34.3 之后）：Preflight 一键修复 background 冲突；单测 70/70+4/4。


> 未发布（v0.34.3 之后）：Preflight 一键修复扩展（溢出 autoScaling + size 引号）；单测 69/69+4/4。


> 未发布（v0.34.3 之后）：Preflight 溢出页一键开启 autoScaling；单测 68/68+4/4。


> 未发布（v0.34.3 之后）：Muyan 诊断消息中英本地化。


> 未发布（v0.34.3 之后）：命令面板新增显示菜单入口 ⇧⌘P。


> 未发布（v0.34.3 之后）：侧栏幻灯片缩略图按背景色/渐变/布局增强显示。

> 未发布（v0.34.3 之后）：命令面板（搜索/别名/复用斜杠动作）+ 设置条「命令…」入口；单测 67/67+4/4。


> 未发布（v0.34.3 之后）：新建面板模板卡片列表（标题+说明、选中高亮）。


> 未发布（v0.34.3 之后）：首启三步引导面板 + 帮助菜单重看入口。


> 未发布（v0.34.3 之后）：选区工具条 H3/有序列表 + 侧栏页面右键操作菜单。


> 未发布（v0.34.3 之后）：新增 4 个新手模板（汇报/课件/演讲/产品）；单测 66/66+4/4。


> 未发布（v0.34.3 之后）：P0 顶部插入菜单（标题/列表/引用/图片/表格/公式/代码/Mermaid/备注）+ 新页占位标题；INSERTBAR_OK: true。


> 未发布（v0.34.3 之后）：P0 页面操作菜单（复制/删除/移动/封面章节结束）上线；单测 66/66+4/4。


> 未发布（v0.34.3 之后）：P0 新建面板标题输入 + 设置条文档设置入口。


> 未发布（v0.34.3 之后）：零门槛编辑 P0 起步——顶部「本页设置」条（布局/背景/换页/可见性/＋新页）已上线并通过 SLIDECARD 探针。


> 未发布（v0.34.3 之后）：新增 `NOVICE_EDITING_PLAN.md`（零门槛编辑方案，P0–P2）。


> 未发布（v0.34.3 之后）：斜杠菜单冗余清理（重复入口移除、Muyan 作用域命名、背景预设迁入）；SLASHMENU_OK: true。


> 未发布（v0.34.3 之后）：斜杠/速查表/右键 Muyan 菜单本地化补齐（布局预设、枚举标题、速查条目、header/footer 占位）。


> 未发布（v0.34.3 之后）：页面设置写入优先级对齐后，RDFIX / MUYANSYNTAX / SETTINGSDECK 探针复验通过。


> 未发布（v0.34.3 之后）：页面级设置写入优先级对齐 muyan > block yaml > .slide；单测 65/65+4/4。


> 未发布（v0.34.3 之后）：slideNumber 关闭统一写 false；单测 64/64+4/4。


> 未发布（v0.34.3 之后）：页面级设置/斜杠背景与换页写入 muyan 块对齐；单测 64/64+4/4。


> 未发布（v0.34.3 之后）：ThemeSheet 预览改用 updateDeckConfig，与 muyan: 写入一致。


> 未发布（v0.34.3 之后）：设置中心/主题切换改为写入 muyan: 块（修复 muyan 覆盖导致设置无效）；单测 63/63+4/4，SETTINGSDECK_OK: true。


> 未发布（v0.34.3 之后）：速查表统一「兼容语法」分类筛选所有 legacy 条目。


> 未发布（v0.34.3 之后）：设置中心 Muyan 工具提示 + Preflight 行号显示；单测 62/62+4/4。


> 未发布（v0.34.3 之后）：旧 reveal-kit 模板回归测试加入；单测 62/62+4/4。


> 未发布（v0.34.3 之后）：muyan slideTop/slideBottom 兼容映射；单测 61/61+4/4。


> 未发布（v0.34.3 之后）：已完成 Muyan 统一阶段源码备份（~/Backups/Muyan/）。


> 未发布（v0.34.3 之后）：README/README.en 顶部补充未发布 Muyan 原生语法更新摘要。


> 未发布（v0.34.3 之后）：Marp 左右双分屏背景修复 + 背景视频/iframe 探针通过；单测 61/61+4/4。


> 未发布（v0.34.3 之后）：新增 AGENTS.md AI 写作指南；设置中心提示与 muyan: 配置对齐。


> 未发布（v0.34.3 之后）：补全 COMPATIBILITY_MATRIX.md + MIGRATION_TO_MUYAN.md，并同步统一指令计划勾选状态。


> 未发布（v0.34.3 之后）：`muyan` 块内 YAML 语法高亮接入；单测 60/60+4/4。


> 未发布（v0.34.3 之后）：独立 HTML 导出一致性单测 + 未加引号 size 预设容错；单测 60/60+4/4。


> 未发布（v0.34.3 之后）：navigationMode 对齐 grid + Muyan 背景字段/层/备注顺序测试；单测 59/59+4/4。


> 未发布（v0.34.3 之后）：Auto-Animate 真实 morph 探针通过（transitionDuration 0.8s + 非单位 matrix）。


> 未发布（v0.34.3 之后）：右键菜单 Muyan 指令接入（布局/换页/可见性/页码/列表/背景）；探针 CONTEXTMUYAN_OK: true。


> 未发布（v0.34.3 之后）：局部 paginate:true 语义打通并探针验证（PAGINATELOCAL_OK: true）；单测 58/58+4/4。


> 未发布（v0.34.3 之后）：deck slideNumber/showSlideNumber 校验 + 媒体背景冗余 data-background 清理；单测 58/58+4/4。


> 未发布（v0.34.3 之后）：DeckDirectives 类型化模型完成；单测 58/58+4/4。


> 未发布（v0.34.3 之后）：新增「幕演原生语法」内置模板 muyan-kit；单测 57/57+4/4。


> 未发布（v0.34.3 之后）：scoped CSS 支持 @media/@keyframes 正确作用域 + muyan 文档 frontmatter 补全；单测 56/56+4/4。


> 未发布（v0.34.3 之后）：文档级 `muyan:` 配置入口上线（斜杠/插入菜单/速查表，插入+更新不重复）；探针 MUYANDECK_OK: true。


> 未发布（v0.34.3 之后）：背景模板入口（渐变/纯色/图片）上线 + 旧的 applyBlockFrontmatter/applyMarpDirectives 死代码清理；单测 54/54+4/4，MUYANBG_OK: true。


> 未发布（v0.34.3 之后）：muyan defaults.list 生效 + 渐变页图层 CSS 修复（GRADLAYER_OK: true）；单测 53/53+4/4。


> 未发布（v0.34.3 之后）：插入菜单 Muyan 子菜单 + 速查表 Muyan 原生分类接入；菜单入口继续收口到注册表。


> 未发布（v0.34.3 之后）：`muyan` 块内 key/枚举/嵌套补全完成（注册表驱动）；单测 53/53+4/4；下一批旧方言适配器、DeckDirectives、速查表联动。


> 未发布（v0.34.3 之后）：斜杠「Muyan 指令 ▸」子菜单（由 DirectiveRegistry 生成）+ insertOrUpdateMuyanDirective 已完成并探针验证；下一批旧方言适配器/补全/DeckDirectives。


> 未发布（v0.34.3 之后）：Muyan 指令块插入入口上线（斜杠 + 插入菜单，最小块 + 预览联动验证）；待继续旧方言适配器、DeckDirectives、完整注册表驱动菜单。


> 未发布（v0.34.3 之后）：Phase 1 继续——DirectiveRegistry、半成品 muyan YAML 回退缓存、layout 校验、Preflight 接入 diagnostics；单测 52/52+4/4，MUYANSYNTAX_OK: true。


> 未发布（v0.34.3 之后）：Phase 1 起步完成——MuyanDirectiveParser（muyan 文档 frontmatter + slide 块、嵌套 background/autoAnimate、诊断、list 策略）；单测 51/51+4/4，MUYANSYNTAX_OK: true。


> 未发布（v0.34.3 之后）：`MUYAN_SYNTAX.md` + 执行版统一指令开发计划定稿；下一步 Phase 1（muyan 解析器 + 统一模型 + 注册表）。


> 未发布（v0.34.3 之后）：新增 `docs/DIRECTIVES_UNIFICATION_PLAN.md`（统一指令体系路线 + 技术要求）；仅文档变更。


> 未发布（v0.34.3 之后）：备注围栏隔离 + Marp header/footer 与图层避让完成；用户确认不做 Slidev dragPos 与录制/摄像头。


> 未发布（v0.34.3 之后）：Slidev 第二批（5 个布局、魔法行高亮、background URL、hide:true）完成；单测 50/50+4/4，本地 App 重装。


> 未发布（v0.34.3 之后）：Reveal/Marp/Slidev 参数链路第一批修复（defaultConfig 接入、代码 fence 对齐、渐变背景、Marp color/style/paginate/多图尺寸、备注合并、垂直页码、autoScaling 重算）；单测 50/50+4/4，RDFIX_OK: true，本地 App 已重装。


> 未发布（v0.34.3 之后）：跟随系统外观切换修复（监听 AppleInterfaceThemeChanged + effectiveAppearance KVO，刷新 editorDark 与自绘界面），SYSTEMAPPEAR_OK: true，本地 App 已重装。


> v0.34.2：演讲者顶部栏侧栏开关（sidebar.left），演讲中自由收起/展开 + presentationSidebarVisible 持久化。


> v0.34.2：顶部栏 macOS 风格侧边栏开关（sidebar.left），状态持久化 + 菜单勾选。


> v0.34.1：HUD 右侧工具区视觉优化（画笔/激光等宽 40pt 分段、备注卡片、布局 ▾ 下拉菜单）— HUDPRESET/HUDNOTETYPE 通过。


| 项 | 值 |
|---|---|
| 版本 | v0.32.0（Auto-Animate 高级属性片段） |
| 更新于 | 2026-12-15 |
| 单测 | 18/18 通过 |
| 源码规模 | ~10.7k 行（Sources 10.3k + Tests 0.35k，27 个 Swift 文件） |
| 构建 | `swift build -c release` ✅ · `swift test` ✅ |
| 交付物 | `/Applications/Muyan.app`（ad-hoc 签名，arm64；中文系统显示「幕演」） |
| 仓库 | https://github.com/zlizpro/muyan |

## 里程碑进度

| 里程碑 | 状态 | 备注 |
|---|---|---|
| M1 编辑壳 | ✅ 完成 | 分栏/高亮/渲染/FSEvents/预览全链路验证 |
| M2 三窗正式化 | ✅ 完成 | 事件级同步、备注双向、⌘E 快编面板、页码/计时 |
| M3 打磨 | ⬜ 未开始 | |
| M4 分发 | ⬜ 未开始 | |

## 功能矩阵

| 模块 | 功能 | 状态 | 验证方式 |
|---|---|---|---|
| 编辑 | Markdown 语法高亮（标题/分隔/注释/围栏/行内码） | ✅ | 目测 + 字体探针 |
| 编辑 | 字号/字体/行高/浅深色外观 | ✅ | EDITOR_FONTS/LINEHEIGHT 探针 |
| 编辑 | 自动保存（2s 防抖，可关） | ✅ | 探针 + 磁盘检查 |
| 编辑 | 撤销/重做 | ✅ | 原生 NSTextView |
| 编辑 | 底部状态栏（页号/字数/保存状态） | ✅ | STATUS 探针 |
| 编辑 | 查找（⌘F 原生查找条，查找下一个/上一个） | ✅ | 菜单 + usesFindBar |
| 编辑 | Markdown 快捷键 ⌘B/⌘I/⌘/ /⌘K | ✅ | EDIT_BOLD 探针 + 单测 |
| 编辑 | 回车自动续列表、空项清除、Tab/Shift-Tab | ✅ | 单测 listContinuation |
| 编辑 | 插入菜单（分页/备注/图片/表格/公式/代码块） | ✅ | EDIT_TABLE 探针 |
| 编辑 | 拖拽图片 → assets/ + 相对路径 | ✅ | 代码路径（人工可验） |
| 导航 | 点击预览 → 跳回源码行（data-sourcepos + 页基址映射） | ✅ | SOURCE_CLICK_LINE=9（段落所在行） |
| 导航 | 页面大纲侧栏（首行标题、点击直达、跟随光标） | ✅ | OUTLINE outline=6 first=幕演 |
| 编辑 | 专注模式（收预览/大纲，正文居中窄栏） | ✅ | FOCUS_TOGGLED ok |
| 渲染 | Mermaid 图表（本地 mermaid 10.9.1，中文主题映射） | ✅ | MERMAID_SVG=2（流程图+时序图） |
| 渲染 | 主题全覆盖抽查（black/white/league/dracula） | ✅ | themeCss 各自命中，ready=true |
| 渲染 | 公式/高亮/表格回归 | ✅ | katexCount=2、hljs=language-swift、tableCount=1 |
| 合规 | THIRD_PARTY_NOTICES.md + 关于面板 credits | ✅ | 打进 Resources，菜单可开 |
| 分发 | 首启欢迎页（新建/打开/示例 + 不再显示） | ✅ | WELCOME_WINDOWS 含欢迎窗 |
| 分发 | 内置示例可打开（装 bundle 后） | ✅ | EXAMPLE_OPEN title=示例演示.md |
| 分发 | arm64 构建 + ad-hoc 签名 | ✅ | build_app.sh OK；无 Developer ID 证书 |
| 分发 | 自动更新 | ⬜ 阻塞 | 需证书 + appcast 托管，暂为 releases 链接 |
| 第三梯队 | frontmatter 补全（⌥Esc，仅 YAML 内） | ✅ | 单测：ni→night、sl→slide、块外 nil |
| 第三梯队 | 保存时清理（可开关） | ✅ | CLEAN_SAVE trailingSpace=false blankRun=false |
| 第三梯队 | 拼写检查开关（实时） | ✅ | SPELL spell=true correction=true |
| 第三梯队 | 大纲拖动排序 | ✅ | REORDER 0→2 后标题顺序正确 |
| 平台 | 导出 PDF / 图片序列（16:9 裁切） | ✅ | 6 PNG + 6 页 PDF（2560×1440） |
| 平台 | 最近文件（菜单动态、8 条、可清） | ✅ | RECENT 命中 sample 目录 |
| 平台 | 用户模板目录（templates/*.md） | ✅ | TEMPLATES count=5 hasUser=true |
| 平台 | 多文档标签页 | ❌ 已取消 | 用户决定不做（2026-12-14），保留单文档模型 |
| 打磨 | 探针诚实化（hljsBlocks / mathEngine） | ✅ | hljsBlocks=2、katex(local) |
| 演示 | 一键开始演讲（⌘⏎ / 工具栏） | ✅ | PRESENT_ON 双窗启动，presenting=true |
| 演示 | 双屏分配：观众窗→副屏 1920×1080 | ✅ | CGWindow bounds 落在 X=1512 |
| 演示 | 单屏降级（仅演讲者窗） | ✅ | SD_FORCE_SINGLE 验证 |
| 演示 | 统一退出（Esc/按钮/关窗） | ✅ | PRESENT_OFF 回到编辑器 |
| 演示 | 结束后回到最后讲的那一页 | ✅ | 讲者停第 4 页，结束后 caretSlide=3 |
| 演示 | 演讲者窗下一页实时缩略图 | ✅ | NEXT@0=[1,0]、NEXT@2=[3,0]、末页钳制 [5,0] |
| 演示 | 多屏不黑屏（观众窗无边框伪全屏） | ✅ | borderless/ignoresMouse=true，本机屏实拍演讲者窗可见 |
| 演示 | 演讲者窗默认普通可调窗口（可选铺满） | ✅ | presenterMask=11 resizable=true |
| 演示 | 开讲最小化编辑器、结束还原 | ✅ | editorMini true→false |
| 演示 | 三个窗口独立关闭（编辑器/观众/讲者） | ✅ | CLOSE_PRESENTER/CLOSE_AUDIENCE 均 presenting=true |
| 演示 | 开讲不再隐藏鼠标 | ✅ | 移除 CGDisplayHideCursor，启动兜底 show |
| 演示 | 演讲者面板只留演讲控制 | ✅ | 按钮=上一页/下一页/重置/结束；关闭走标题栏红叉 |
| 演示 | 关闭任一演示窗都会带回编辑器 | ✅ | CLOSE_PRESENTER editorVisible=true |
| 演示 | 编辑器内可直接结束演讲（工具栏双向开关） | ✅ | TOOLBAR_START label=结束演讲 → TOOLBAR_END label=开始演讲 |
| 演示 | 内建演讲模式（预览铺满 + HUD 控制台，无第二窗口） | ✅ | INTEGRATED_ON splitX=0 presenterVisible=false |
| 演示 | HUD 改备注不丢光标/不跳页 | ✅ | HUD_NOTE_WRITTEN=true，结束后 caretSlide=3 |
| 演示 | HUD 备注框可见可编辑 | ✅ | NSTextField 方案，像素验证 1562 深色点 |
| 演示 | 演讲布局：预览与控制台分栏不遮挡 | ✅ | previewW=931 + hudW=320 + 28 = paneW 1279 |
| 演示 | 控制台高度 hug 内容 / 缩略图无页码 | ✅ | 备注 150pt、clean deck |
| 演示 | 演讲中隐藏编辑工具栏 | ✅ | toolbar.isVisible=false → 恢复 |
| 演示 | 控制台三按钮齐全 + 两框等宽 | ✅ | 上一页/下一页/结束；nextBox.width=stack.width |
| 演示 | 演讲中 ⌘E 编辑内容（不丢当前页） | ✅ | QE_OPEN → QE_COMMIT contains=true，page 不变 |
| 演示 | 演讲中点击预览定位源码 | ✅ | 打开快编并选中对应行 |
| 演示 | HUD 可见「编辑本页 / 全文」按钮 | ✅ | 免记快捷键 |
| 演示 | 页级编辑小面板（浮动窗口，实时同步） | ✅ | panelVisible=true、page2 改/1·3 不动 |
| 演示 | 菜单「编辑当前页 ⇧⌘E」 | ✅ | 免记快捷键，面板可移动 |
| 演示 | 打开编辑面板不跳页 | ✅ | 真实点击+输入，page 保持 5 |
| 演示 | 编辑期间冻结画面（预览/观众/HUD） | ✅ | freeze=true 时 page·hud·audience 全恒定 |
| 演示 | Esc 先关面板再结束演讲 | ✅ | 关闭后 presenting=true，方向键恢复翻页 |
| 演示 | 编辑期间不重渲染 | ✅ | typing renders 恒 1，关闭后 +1 |
| 演示 | 关闭编辑不再闪第 1 页 | ✅ | 重建期隐藏 + transition:none，落页后恢复并显示 |
| 演示 | 非首页开讲时观众窗对齐 | ✅ | startPresentation 即 goTo(当前页) |
| 演示 | 编辑本页内容写入磁盘 | ✅ | DISK_SAVE inFile=true（2s 内），关闭后仍 true |
| 演示 | 反复开始/结束演讲布局稳定 | ✅ | 第二轮 CYCLE2_ON hud=true、931+320 |
| 演示 | 演讲中关讲者窗 → 结束演讲并回编辑器 | ✅ | EDITOR_CLOSE presenting=false |
| 应用 | Dock 点击可重新打开编辑器 | ✅ | applicationShouldHandleReopen + 不随最后窗口退出 |
| 演示 | 关讲者窗可恢复、不结束演讲 | ✅ | close→presenting=true；⌘⏎ 恢复并保页；按钮「继续演讲」 |
| 应用 | 冷启动先显示欢迎页（不弹空白编辑器） | ✅ | 仅欢迎窗可见；选完才进编辑器 |
| 应用 | 欢迎页「最近演示」列表（最多 5） | ✅ | RECENTS count=1；点击即开 |
| 应用 | 演示库（文件树浏览+打开） | ✅ | 仅编辑器侧边栏（独立窗口已移除） |
| 应用 | 编辑器侧边栏文件树（幻灯片/演示库切换） | ✅ | SIDEBAR decks=2；单击切换文档 |
| 应用 | 新建演示默认保存到演示库；库外保存提示 | ✅ | NEWDECK_DIR inside=true outside=false |
| 应用 | 演示库根目录可设置并实时同步 | ✅ | 菜单/右键/演示库窗口，MuyanLibraryChanged |
| 应用 | 设置中心含「演示库」页签 | ✅ | 选择/显示/恢复默认；SETTINGS_LIB path 正确 |
| UI | P0 模式切换/摘要条/预览舞台/状态栏 | ✅ | MODES_SPLIT·EDIT·PREVIEW·BACK 全通过 |
| UI | P1 侧栏两行（备注徽标）+ 预览状态条 | ✅ | P1 rowH=34 notes=[1,1,0,0,0,1] |
| UI | 回归：窗口 0×0 不可见 | ✅ 已修 | header 缺 translates=false；P1 frame 断言纳入冒烟 |
| UI | 单条顶栏（隐藏系统工具栏） | ✅ | 主题/动画/演讲并入 header；裁剪已修 |
| UI | 深色顶栏/面包屑/保存胶囊/侧栏＋‹ | ✅ | 与草图结构一致（editor_dark） |
| UI | full-size 顶栏（红绿灯内嵌、双行结构） | ✅ | 1280×800；主按钮右上 |
| UI | 顶栏 ✦ 弹层 + 侧栏 236 | ✅ | AX 坐标核对通过 |
| UI | 与草图残余差异（缩略图/画布留白/行号） | ✅ 已补 | 卡片缩略图、悬浮16:9画布、行号+当前行高亮 |
| UI | 白天 / 黑夜模式（跟随系统） | ✅ | APPEARANCE light→aqua / dark→darkAqua |
| 设置 | 外观模式置顶于通用页 | ✅ | 跟随系统/白天/黑夜，持久化 |
| UI | 顶栏按钮加大 | ✅ | Present 122×34、✦ 34×34、模式段 58×30 |
| 演示 | 翻页联动编辑器光标 + 提纲选中 | ✅ | CARET_SYNC slide3→line39、slide1→line15 |
| 演示 | 演讲时常驻窄提纲 168pt | ✅ | 自动高亮/滚动，退出恢复 236 |
| 演示 | 取消 HUD 编辑本页/全文按钮，改用实时编辑器 | ✅ | LIVEEDIT 放映中打字不跳页、已落盘 |
| 清理 | 删除本页编辑面板/快速编辑浮层死代码 | ✅ | SlideEditPanel.swift 与相关方法/探针已删 |
| UI | 顶栏双击缩放/还原窗口 | ✅ | 真实双击 1280×780 ↔ 1512×949 |
| 外观 | 应用图标 AppIcon.icns | ✅ | 深色底+青蓝幻灯片/播放三角，写入 bundle |
| 演示 | 单屏本机可见观众窗（16:9 浮窗） | ✅ | SINGLEAUD visible、翻页同步、关窗不结束演讲 |
| 演示 | 观众窗归属单个桌面 | ✅ | behavior=.managed(4)，菜单可移到当前桌面 |
| 演示 | HUD「⇥ 本桌面」按钮 | ✅ | 单屏浮窗时可见，一键移动观众窗，全屏时隐藏 |
| 演示 | 观众窗移到指定桌面 | ✅ | 列出桌面菜单，CGS 移动验证 [1] → [3] → [1] |
| 演示 | 观众窗缩放按钮 = 真全屏 | ✅ | borderless 铺满 1512×982，Esc 恢复浮窗 |
| 演示 | 全屏盖住菜单栏 + 顶部悬停关闭/退出按钮 | ✅ | level=25，hoverBar 安装成功 |
| 演示 | 接副屏自动转副屏全屏、拔掉回浮窗 | ✅ | observer 移入 startPresentation；真机 SSN-24 自动转移 match=true |
| 演示 | HUD「⇥ 移动…」可选显示器/桌面 | ✅ | 显示器分组 Built-in + SSN-24，主屏回浮窗验证通过 |
| 演示 | 演讲中顶栏双击缩放 | ✅ | 透明 ZoomStrip，放映中双击 1280×780 ↔ 1512×949 |
| 安装 | 应用名本地化 | ✅ | zh-Hans 幕演 / en Muyan，Finder 显示名与菜单栏验证通过 |
| 多屏 | 桌面按显示器分组 + 跨屏选桌面先切屏再移 | ✅ | Space 带 displayID/displayLabel，菜单按显示器分组 |
| 质量 | 探针收口到 DebugProbes.swift | ✅ | AppDelegate 1646→446 行，launch 仅调 installDebugProbes() |
| 演示 | HUD/提纲响应式 | ✅ | 1060 宽 → HUD280、提纲隐藏；1280 → HUD320、提纲168 |
| 本地化 | 设置内切换语言即时生效 | ✅ | LANG_EN present=▶ Present / LANG_ZH present=▶ 开始演讲 |
| 导出 | PNG+PDF 回归 | ✅ | EXPORT_IMAGES 6 files / EXPORT_PDF pages=6 bytes=950583 |
| UI | 菜单整理（去重、观众窗子菜单） | ✅ | 显示菜单 14 项 + 观众窗子菜单 6 项，AX 验证 |
| 编辑器 | 智能粘贴（图片→assets / TSV→表格 / URL→链接） | ✅ | ED2_TSV hasTable=true；ED2_IMG assets=1 inText=true |
| 编辑器 | 右键菜单 + 选区浮动格式条 | ✅ | ED2_BAR bar=true hidden=false；ED2_FMT heading=true |
| 编辑器 | Markdown 诊断 linter + 状态栏 ⚠ 跳转 | ✅ | ED2_DIAG ⚠1 图片不存在：missing.png 可跳转 |
| 编辑器 | 版本快照 + 文件→历史版本恢复 | ✅ | ED2_HIST snapshots≥2，首条时间标签正常 |
| 编辑器 | 表格 Tab 导航/加行 + 格式化表格 | ✅ | ED3_TAB1 selected=[B]；rows=4；ED3_FMT_TABLE 对齐 |
| 编辑器 | 代码围栏自动收尾 + 缩进延续 | ✅ | ED3_FENCE autoClosed=true, ED3_INDENT kept=true |
| 编辑器 | 斜杠命令菜单 | ✅ | 行首 / 触发 insertText 回调（菜单 7 项） |
| 编辑器 | 打字机模式 | ✅ | ED3_TYPEWRITER on=true，居中滚动 |
| 编辑器 | 演示库全库搜索 ⇧⌘F | ✅ | ED3_SEARCH hits=2 a.md:2,b.md:2；搜索窗 visible=true |
| 编辑器 | 修复 `---` 被智能破折号替换 | ✅ | DASH_FLAGS dashOff=true；输入保持 [---] |
| Reveal | 速查表窗口 ⌘/ + 分类/搜索/预览/插入 | ✅ | REVEAL_HELP visible=true；16 条目录 |
| Reveal | 斜杠菜单/插入菜单 Reveal 子菜单 | ✅ | REVEAL_INSERT fragment=true caret 位于占位符 |
| 模板 | Reveal 功能总览（reveal-kit） | ✅ | REVEAL_TPL has=true total=15 fragment/bg/mermaid 全含 |
| Reveal | 单页换页动画 + 背景色（大纲右键/显示菜单） | ✅ | SLIDEMETA merge/set/clear 通过，reveal-kit zoom 页双属性生效 |
| Reveal | `/` 斜杠命令覆盖全部 Reveal 项（含本页设置…） | ✅ | 片段/背景/渐变/两栏三栏/提示框/单页动画/本页设置 |
| Reveal | `/` 命令人话化（子菜单直接应用，无 hex/zoom 术语） | ✅ | 动画/背景/排版子菜单，颜色与动画直接写入当前页 |
| Reveal | 图片排版：6 种布局（/ 菜单 & 速查表） | ✅ | 居中/左文右图/并排/网格/图注/背景，HTML 骨架 + 占位光标 |
| Reveal | 修复编辑预览 fragment 不可见 | ✅ | 编辑预览强制可见；演讲模式恢复 0/hidden |
| 演示 | 演讲中点击画面推进片段/翻页 | ✅ | CLICKADV visible 0→1；HUD 下一页/键盘同 Reveal.next() |
| 演示 | 观众窗同步 fragment 步骤 + 点观众窗也能推进 | ✅ | FRAGSYNC 步骤1/2 双方 visible 一致；fragmentshown/hidden 桥 |
| Reveal | Auto-Animate 布尔属性 + `/` 两页示例 | ✅ | P0_AUTOANIM slide1Has/slide2Has；目录 34 条 |
| Reveal | Fragment 动效 9 种 + 代码逐行高亮 `/` 命令 | ✅ | P0_CATALOG fadeUp/codeLines 插入成功 |
| 演示 | 黑屏 B + HUD ■ + 观众窗同步 | ✅ | P0_BLACKOUT_ON 双方 blackout=true；OFF 双方 false |
| Reveal | P1：背景视频/iframe/背景切换 + 自动轮播/单页自动翻页 | ✅ | P1_CATALOG 37 条；P1_AUTOSLIDE meta=5；P1_DECK_AUTO autoSlide=7 |
| 演示 | HUD 计时暂停/重置/目标时长变红 | ✅ | P1_TIMER_TARGET red=true；paused 保持 00:03；reset 00:00 |
| 演示 | 总览模式入口（HUD ▦ / 显示菜单） | ✅ | P1_OVERVIEW isOverview=true |
| Reveal | P2：垂直子页 `--`（二维导航） | ✅ | P2_VERTICAL top=3 nested=2 h1 v1 flat=2 |
| Reveal | P2：Reveal 搜索插件（⌃⇧F） | ✅ | P2_VERTICAL search=true |
| 演示 | P2：激光笔 L + 画笔批注 P（观众窗镜像）+ 清除 | ✅ | P2_LASER_AUD display=block；P2_INK_AUD_ALPHA 255→clear 0 |
| 编辑器 | P2：右键选中文字设为逐条出现（10 种效果） | ✅ | P2_CTX_FRAG true |
| 演示 | 批注撤销 Z（预览+观众窗重绘同步） | ✅ | INK_SETUP strokes=2 → 预览 1；观众窗像素 diag,horiz=255,0 |
| 演示 | 画笔颜色 7 色 + 粗细 3 档（按笔画记忆） | ✅ | INKSTYLE_PREVIEW {c:#0a84ff,w:8}；观众窗像素 10,132,255,255 |
| 演示 | 激光笔运动拖尾（预览+观众窗） | ✅ | LASERTRAIL_AUD {n:3,px:115}；关闭后 {n:0,disp:none} |
| 导出 | 垂直页 PNG/PDF 回归 | ✅ | VERTEXPORT_IMAGES 4 files=4；VERTEXPORT_PDF pages=4 |
| 核查 | 集成模式全链路（片段/垂直/黑屏/激光/画笔/结束复位） | ✅ | AUDIT：编辑 DOM top3 nested2 aa2 bgt1 code2；STEP1-5 双方 h/v/f/vis 一致；BLACKOUT/LASER/INK_PIXEL 通过 |
| 核查 | 集成模式公式/编辑预览/观众窗点击推进/搜索 | ✅ | AUDIT2：katex .katex=1 编辑 fragment opacity=1；观众窗点击后双方 vis1 f0；搜索 input=1 |
| 界面 | 只保留集成演讲者界面（独立演讲者窗已删除） | ✅ | 删除 PresenterWindowController 与全部独立窗入口（菜单/工具栏/设置键）；AUDIT2 通过 |
| 观众窗 | 可直接操作：左键下一页 / 右键上一页 / 键盘 / 触屏 | ✅ | AUDOP：remoteNav=true；ArrowRight/Left、左键/右键双向同步；external ignoresMouseEvents=false |
| HUD | 工具栏：总览/画笔/激光/黑屏 大按钮一行四等分 + 开启态高亮 | ✅ | HUDTOOLS_INITIAL 四按钮 83×60；INK_ON 画笔 state1；BLACK_ON 恢复 state1 |
| 演示 | 黑屏只作用于观众窗 + 冻结翻页/键盘/批注/激光 | ✅ | BLACKLOGIC_ON：editor black=false navLock=true audience black=true；各种推进尝试后仍 h1；OFF 后推进到 h2 |
| 演示 | 批注按页面隔离（翻页不串页、翻回复原、撤销按页） | ✅ | INKPER：S1 画→翻 S2 双方 alpha0→翻回 S1 alpha255→undo alpha0 |
| 演示 | 笔刷：圆珠笔/荧光笔 + HUD 上下文笔刷条（撤销/清除本页）+ 不落盘 | ✅ | BRUSH：inkBarHidden true→false；高亮笔 audience 像素 255,215,9,147；清除本页后 alpha0，md 未变 |
| 演示 | 批注旁车 JSON 自动保存/恢复 + 导出含批注 PNG + 导入导出 JSON | ✅ | ANNOT：旁车 s0 写入→重开恢复 1/255→导出 JSON→清除删旁车→导入恢复→PNG 51221B |
| PDF | 打开 PDF → PDFDeck 图片页 → 集成演讲界面/观众窗/HUD/黑屏/激光/画笔 | ✅ | PDF_OPEN slides=3；PDF_STEP h0→1→2 双窗一致；INK_SIDECAR=true pdfUnchanged=true；BLACK_FROZEN h=2 |
| PDF | 修复 PDF 页面 section 高度为 0 导致的黑屏/缩略图黑屏 | ✅ | PDFVIEW：section/img 高度 0→645/613；快照像素红色 (253,67,70) |
| PDF | 打开新 PDF 后 HUD 下一页缩略图刷新（invalidateDeck） | ✅ | PDFNEXT_A：total3 col 252,67,70 → PDFNEXT_B：total2 col 0,144,255 |
| PDF | SlidePilot 式打磨：自动重载保留页码、PDF 只读界面、Go Back ⌃G、备注禁用 | ✅ | POLISH：reload {h:1,total:4}；chrome 只读；notesEditable=false；Back h2→h1→h2 |
| PDF | P1：每页备注旁车 + PDF 书签/页面跳转菜单 | ✅ | PDFP1：outline=2 menu=7；notesEditable=true；备注旁车写入/HUD显示/重开恢复；jump h=3 |
| PDF | P1-4 页面缩略图导航面板 + P1-5 导出带笔迹 PDF（矢量）+ 画笔坐标统一 | ✅ | PDFP1B：panel visible rows=3 sel 1→2；PDFEXPORT：页1 y25% 蓝/页2 绿，2页矢量导出成功 |
| PDF | P2：全文搜索 + 白屏 W + 画笔重做 ⇧Z | ✅ | P2NEW：search hits2 pages[0,1] next h1；whiteout audience=true HUD 恢复 state1；redo undo1→redo2 |
| PDF | P2-4 白画布（每页独立白色画布 sNw + 观众窗同步） | ✅ | WC：whitecanvas key=s0w；侧车含 s0w；0↔1 切换保留；undo0→redo1；快照白色 |
| UI | 修复 Markdown 顶栏自绘 headerBar 与原生 NSToolbar 重叠；新建/打开并入 headerBar | ✅ | HEADER：toolbarVisible=false，header 1280x60 各控件位置无重叠；屏幕 OCR 顶栏文本无重复 |
| UI | 顶栏新建/打开按钮尺寸对齐；PDF 编辑模式 showWindow 不再保留空白左栏 | ✅ | HEADER 新建/打开 94x44 对齐；PDF 截图红页居中全宽无白栏 |
| UI | PDF 模式专属界面：隐藏 Markdown 控件 + 缩略图按钮 + 强制全宽预览 | ✅ | SWITCH_UI：mode/quick/appearance 隐藏、pdfThumb 显示、leftHidden=true；OCR 顶栏仅缩略图/开始演讲 |
| UI | Markdown 预览模式保留侧边栏大纲（隐藏源码区） | ✅ | MDP_PREVIEW：scrollHidden/frontHidden/outline 可见 rows=3 splitX=274；OCR 侧栏「幻灯片/演示库 + 1 标题」 |
| UI | PDF 左侧固定侧边栏大纲/页面列表 + 缩略图 + 书签高亮 | ✅ | PDFOUTL：书签 rows=2 pages=[0,2]，jump 后 selected=1，leftHidden=false outlineHidden=false splitX=274 |
| PDF | P4：PDF 链接 / 内嵌 /Text 注释 / 搜索命中高亮 | ✅ | P4：内嵌注释读取；hits 2 ranges；HUD PDF 注释；高亮双窗 n=1 清除=0；P4LINK：内链点击 h=2 |
| PDF | P5：缩放平移双窗同步 + 白画布导出 PDF | ✅ | ZOOM：2x 双窗一致 frame 921→1842，翻页重置；P5X：plain 1页/white 2页，页1蓝线/页2白底绿线 |
| PDF | P6：扫描件 Vision OCR 搜索 + 大 PDF 懒加载 | ✅ | OCR：hits=1 isOCR=true 旁车 loaded=1；LAZY：1100 → 0011（当前页±1） |
| Remote | P7：6 位配对码 + 设备 token + 已配对设备管理 | ✅ | 无 token 401；错码 403；配对→token state 200；next 1→2；SSE data；移除后 200→401；PAIRSTORE true |
| P9 | 冻结观众画面 / Break 倒计时 / 输入上下文 / 防息屏 | ✅ | P9：FREEZE_ON audPage=1，演示者 2；解除 audPage=2；BREAK overlay flex 01:00→none；awake true→false；notes textInput=true |
| P9b | 倒计时/秒表 + 分级警告 + 高清缩放 + 结束页 | ✅ | 倒计时 -00:02 red；HD nw 1600→3200→1600；nextEnd last overlayHidden=false；TIMER 4 按钮 79x50/96x50 |
| P10-1 | .muyan 数据包导出/导入 + 已存文档数据管理 | ✅ | EXPORT 491B；IMPORT notes=2 ink=true ocr=2 crossfade=true timerMode=countdown；STORED n=2 含 PDF 缺失标记；MANAGER visible=true |
| P10-2 | 手机遥控增强：指针 / 缩放 / 设置计时 | ✅ | zoom 1→1.25→1；settimer→countdown 300；pointer [0.4,0.6,true] 状态同步 |
| P10-3 | PDF 分屏备注（Split Notes） | ✅ | BASE 1600x900；notesRight→1600x1800 src含split；notes=[NOTES SIDE TEXT]；HUD 分屏备注；off→1600x900 |
| P10-4 | Beamer 帧分组 / ⇧→⇧← 帧跳 / 同帧共享备注 | ✅ | frames [0-2],[3-3]；step 1/3；notes 0,1,2 共享；next 3 prev 0；info 帧 1/2 步骤 1/3 |
| P10-5 | 遥控安全：限时配对码 / 刷新 / token 轮换 / 限流 | ✅ | pair 32；rotate old 401 new 200；错误 403×5→429；过期 403 code_expired→refresh 200 |
| P10-6 | 导航器列表/网格 + 单输入框页码/搜索 | ✅ | LIST rows=3 items=3；GRID grid=true items=3；pageQuery 2 → submit page=1 field=[]；9 越界提示 |
| P10-7 | 可编辑 PDF 墨迹注释导出 + MuyanCore + CI | ✅ | ANNOT：2 页各 1 条 Ink，p1 蓝线红底/p2 绿线白底；MuyanCoreTests 4/4 + MuyanTests 18/18 = 22 |
| 回归 | Scripts/regression.sh 一键回归（单测 + 10 GUI 探针 + 实时遥控） | ✅ | 本机：PASS=13 FAIL=0；日志 /tmp/muyan_regression |
| UI v0.8.0 | HUD 方案 A 分组工具台（页码/计时卡、工具分段、观众四宫格、上下文画笔条） | ✅ | UIDEMO panel=372 stepper=82 timerCard=257 tools=348（112/113/112） tiles=82；ink hidden/active 正常，无越界；回归 13/13 |
| UI v0.9.0 | A3 扁平化：顶栏（页码/总览/幕布菜单/观众窗/移动）+ 右栏高频区；备注弹性 364px | ✅ | V3 顶栏状态 冻结/黑屏/休息标题(幕布 · 05:00)/结束恢复；回归 12/12 + 22 单测 |
| UI v0.10.0 | A4-D 大按钮 + 下拉：顶栏 64/44pt 按钮、计时时间下拉、笔刷/颜色下拉、备注 150 可展开 230、移动下拉 | ✅ | UIDEMO pause 65x44 reset 69x45 画笔/激光 166x44 notes H=150 next 340x191 nav 44；V3 顶栏状态；回归全通过 |
| UI v0.11.0 | 按钮统一编辑器风格 + 间距放松；观众窗/移动合并为「观众窗 ▾」下拉（显隐/移动到桌面） | ✅ | V3：audience=[观众窗 ▾] audienceVisible=true moveAvailable=true；回归 13/13 + 22 单测 |
| UI v0.11.1 | 修正：改为编辑器同款原生 rounded/large NSButton（去掉自绘 44pt 白卡片） | ✅ | 原生按钮 pause 71x40 reset 75x40 tools 176x40；V3/回归 13/13 + 22 单测 |
| v0.11.2 | 观众窗移到非当前桌面自动全屏；回当前桌面恢复 16:9 窗口；全屏下仍可移动 | ✅ | SD_SMOKE_SPACES: 桌面2 windowSpaces=[3] filled=true style=0 frame=1512x982；回桌面1 filled=false style=32779 frame=635x357 windowedAud=true |
| v0.11.3 | 菜单整理：显示 9 项、新增演示菜单及 4 子菜单、文件导出[9]/导入[2]、编辑当前页移入编辑菜单 | ✅ | SD_SMOKE_MENU2 输出结构核对通过 |
| v0.11.4 | 演讲分栏可由用户选择：设置中心 + 演示菜单；上下分栏保留左侧幻灯片列表全高、HUD 右侧全高 | ✅ | SD_SMOKE_SPLIT2: vertical split=724x720 side=168x720 preview=609x342 hud=360x688；side 切回 side width 回 leftPane；结束恢复 preview 627x353 |
| v0.11.5 | 演讲编辑自动冻结当前页，保存后自动释放；手动冻结不自动解除；冻结期间暂存 deck | ✅ | SD_SMOKE_AUTOFREEZE: BEFORE false/false/dirty=false → FROZEN frozen=true auto=true pendingDeck=true → RELEASED frozen=false dirty=false pendingDeck=false；MANUAL 保持 frozen=true auto=false |
| v0.11.6 | 斜杠命令任意位置触发（行首/行中/中文后/数字后/空格后），屏蔽 // 与 ://；演示中编辑栏可用 | ✅ | SD_SMOKE_SLASH2: MID_CJK=true AFTER_SPACE=true URL=false LINE_START=true AFTER_DIGIT=true |
| v0.11.7 | 自动补全 P0+P1+P2：CompletionPopup；斜杠输入过滤+键盘/鼠标选择；frontmatter 自动补全（修复行尾边界）；代码围栏语言；图片/md 路径补全 | ✅ | SD_SMOKE_AUTOCOMPLETE: FRONTMATTER count=1→theme: white；CODE count=1→```swift；PATH count=1→assets/cover.png；SLASH count=1(/表)→插入表格且 /表 移除 |
| v0.11.8 | 安全加固：WKWebView 导航白名单；PDF scheme 仅当前 PDF+尺寸 clamp；遥控 header/HttpOnly cookie、去 query token、连接上限与 stop 取消、去 CORS*；指针颜色 hex 校验 | ✅ | SD_SMOKE_SECURITY: none=false pdf=true other=false clamp 2400/320；nav template/asset/iframe/pdf=allow outside/webMain/link=deny；remote header=200 cookie=200 query=401 old=401 new=200；regression PASS=14 FAIL=0 |
| v0.11.9 | PDF 演讲保留左侧大纲/页面侧边栏（168 紧凑全高）；resize 保持；退出恢复 236 编辑侧栏 | ✅ | SD_SMOKE_PDFPRESENTSIDE: leftHidden=false sideHidden=false outlineHidden=false outlineW=168 rows=3 splitX=206 preview=675x685；after splitX=274 outlineW=236 |
| v0.32.0 | 垂直子页插入入口：斜杠/右键插入 + 插入菜单 + 速查表 vertical-break + 搜索关键词 | ✅ | swift test 35/35；SD_SMOKE_VSLIDE: hasSep=true slides=2 vertical=1；未全测 |
| v0.32.0 | 演讲者 HUD：方向罗盘（availableRoutes）、fragment 进度、垂直层位置、动态按钮文案、nextView 按下一步预览（含 fragment visible 数） | ✅ | SD_SMOKE_HUDNAV: HUDNAV_OK=true（INIT nextF 0/2 nextView fv=1/2；FRAG1 1/2；FRAG2 nextView h=1 fv=2/2；垂直栈 D=true 下一垂直子页；VERT U=true 垂直 2/2）；未全测 |
| v0.32.0 | 动画全量核对（Reveal 9 效果 + Marp 分步列表 + autoScaling 共存）；修复右键逐条出现多行/列表包裹 | ✅ | SD_SMOKE_ANIM2: n=11 steps=11 allShown=true marpLi=2 spans=9；listOK=true wordOK=true li item1:1/item2:1 MarpA/B:1；未全测 |
| v0.32.0 | 修复输入被打断：高亮 180ms 防抖 + marked text 跳过，渲染避让 IME 组合 | ✅ | SD_SMOKE_MARP25: afterInsert=true marked before=true after=true hasABC=true；定向验证，未全测 |
| v0.32.0 | 斜杠/补全/速查表文案随系统语言中英自动切换；RevealCatalog 去静态固化 | ✅ | SD_SMOKE_MARP24 zh 淡入/暖米色/左侧分屏背景，en Fade/warm cream/Split background；未全测 |
| v0.32.0 | 补全值中文说明：transition/slideNumber/math/lead/frontmatter 片段 | ✅ | swift test 34/34；SD_SMOKE_MARP23 淡入/凹面/平移/无动画/总页数/KaTeX 均中文；未全测 |
| v0.31.0 | 斜杠/补全面板跟随 App 主题：动态 updateLayer 解析颜色、appearance 变化重绘 | ✅ | SD_SMOKE_MARP22: dark=true bgLum=0.20 titleLight=true visible=true（定向验证，未全测） |
| v0.30.0 | 上下文感知斜杠：frontmatter 值/整行、Marp 指令值/快捷插入、主题友好显示 | ✅ | swift test 34/34；SD_SMOKE_MARP21 c1=[gaia] c2=[fade] c3 含 _class: lead -->（定向验证，未全测） |
| v0.29.0 | 斜杠/速查表 Marp 标题去技术符号改人话；补全候选友好显示（仅本页自动缩放/开启关闭等） | ✅ | swift test 33/33；SD_SMOKE_MARP20 labels/clean=true；回归含 MARP20 |
| v0.28.0 | 斜杠菜单新增 Marp 语法子菜单、速查表新增 14 条、补全 autoScaling/_autoScaling + frontmatter autoScaling | ✅ | swift test 32/32；SD_SMOKE_MARP19 vals=[true] fm=true catalog=true |
| v0.27.0 | 分享页暂停/恢复跟随 + 观看人数；可编辑文字 PPTX；智能备注草稿 + 版式建议 | ✅ | MARP16 s1/s2 viewers 1→2 toggle=true；MARP17 n=2 title/bullet true pic=false；MARP18 draftLen=128 issues=3；回归含 MARP16-18 |
| v0.26.0 | 导出前体检增加版式检查：字号 <14px、对比度 <3:1 | ✅ | SD_SMOKE_MARP15: count=2 检出 8px 小字与 1.1:1 低对比度；回归含 MARP15 |
| v0.25.0 | 分享页跟随主讲：/state 轮询 + Reveal.slide 同步 | ✅ | SD_SMOKE_MARP14: state={"index":1} hasScript=true；回归含 MARP14 |
| v0.24.0 | 局域网分享：临时端口 + 随机令牌路径服务单文件 HTML，QR 弹窗 + 停止分享 | ✅ | SD_SMOKE_MARP13: tokenLen=64 good=true bad=true ips=1；回归含 MARP13 |
| v0.23.0 | 导出前体检：空页/缺图/坏链接/重复标题/溢出检查 + 菜单与报告弹窗 | ✅ | SD_SMOKE_MARP12: count=5 检出 nope-missing.png、does-not-exist.md、溢出、重复标题、没有可见内容；回归含 MARP12 |
| v0.22.0 | 内置 Marp 风格主题 default/gaia/uncover CSS + 主题列表/描述/色块/元数据 | ✅ | swift test 31/31；SD_SMOKE_MARP11 gaia/uncover/default resolved=true list=true；gaia 渲染 bg=rgb(255,248,231) color=rgb(59,59,59) h1=rgb(31,58,95) |
| v0.21.0 | 单文件 HTML 导出内嵌 fitHeadings + applyAutoScaling，resize 重新适配 | ✅ | SD_SMOKE_MARP10: n=2 size=5237460 fit=true scale=true；Chrome file:// 验证 ready=true slides=2 fit=true fs=49 zoom=0.362628 |
| v0.20.0 | fitting header：`# <!-- fit -->` 标题自动缩小适配一行 | ✅ | swift test 31/31；SD_SMOKE_MARP9: fit=true fs=33 raw=false；回归含 MARP9 |
| v0.19.0 | PPTX 嵌入演讲者备注（notesMaster/theme2/notesSlides + rels + presentation notesMasterIdLst） | ✅ | SD_SMOKE_MARP8 noteOK=true；unzip -t 通过；全量 XML well-formed；notesSlide1 含“PPTX 备注一” |
| v0.18.0 | Marp P2：PPTX（纯 Swift OOXML）、fragment 列表、autoScaling、导出当前主题 CSS | ✅ | swift test 30/30；SD_SMOKE_MARP6 frag=4 wraps=2 zooms=[1,0.35] themeOK=true；MARP7 PPTX 4.4MB magic=true + unzip/XML 校验通过；回归含 MARP6/MARP7 |
| v0.17.0 | 批量导出（HTML/备注/PDF/PNG）+ 无窗口 CLI `Muyan export` | ✅ | SD_SMOKE_MARP5: html=true notes=true pdf=true pngs=2；CLI html+notes 回归通过 |
| v0.16.0 | 主题 `@theme` 元数据标题、`@import` 继承解析注入预览与单文件导出 | ✅ | SD_SMOKE_MARP4: title=ProbeChild resolvedBase=true own=true importRemoved=true style bg=rgb(1,2,3) color=rgb(4,5,6)；回归含 MARP4 |
| v0.15.0 | PDF 导出含演讲备注注释 + 以页标题生成的 PDF 书签大纲 | ✅ | SD_SMOKE_MARP3: pages=2 outlines=2 ann0 含第一页备注 label0=第一页标题；回归含 MARP3 |
| v0.14.0 | 单文件 HTML 导出：内联 Reveal/主题/KaTeX(字体)/Mermaid/插件；自带舞台样式 | ✅ | SD_SMOKE_MARP2: 5.2MB, Reveal.initialize/标题/header/KaTeX字体/无外链均 true；Chrome file:// 打开 ready=true slides=1 h1=单文件测试 header=true；回归含 MARP2 |
| v0.13.0 | Marp P1 第一批：`![bg]` 单图/分屏/多图/vertical 背景、`<style scoped>` 作用域、导出备注 TXT | ✅ | swift test 29/29；SD_SMOKE_MARP1: slides=2 meta0=[class=lead marp-bg-left marp-has-bg, style=--marp-split:40%] header=true scoped=true；notes n=2 hasNotes=true；回归含 MARP1 |
| v0.12.0 | Marp P0：全局/局部/延续指令、headingDivider、header/footer/style；frontmatter+Marp 指令补全；未知主题/重复指令/非法 transition/未知 _ 指令诊断；幻灯片溢出检测 | ✅ | swift test 26/26；SD_SMOKE_MARP0: slides=2 theme=beige slideNumber=c/t meta0=[class=lead, data-background-color=#123456] header=true overflow=[1] diag=1；regression 新增 MARP0 |
| P2 | 跨页淡入 + 激光外观 + 手机遥控 + 大 PDF 自适应分辨率 | ✅ | P2R：slide→fade→slide，dot18px/ring30px 双窗；REMOTE curl：1→2→3→2，white true/false，HTML，end false |
| P3 | 大 PDF 按需渲染缓存 + 手机遥控口令/二维码/备注计时同步 | ✅ | PDFVIEW scheme 1600px；remote 无口令 403、k=2468 state notes/elapsed、next/timer、页面 token |
| P3 | P3-3 指针自定义编辑器（形状/颜色/大小/边框/阴影/实时预览） | ✅ | POINTER：40px 绿方形 6px 白边预览/观众一致；面板 visible=true |
| P3 | P3-5 远程 SSE 推送 + 指针配置导入导出 + PDF 惰性文本/缩略图 | ✅ | POINTERIO target/52/7 导入导出一致；SSE 403/持续 data；PDF 打开不再全页缩略 |
| UI | 白天模式硬编码黑块 | ✅ 已修 | 顶栏/面包屑/胶囊/舞台自适应 |
| UI | HUD 面板 cgColor 快照（深色发白） | ✅ 已修 | viewDidChangeEffectiveAppearance 重算 |
| UI | P2 渲染缩略图/语法分色细化 | ⬜ 待定 | 需离屏渲染与视觉确认，按反馈决定 |
| 新建 | 模板下拉选择（14+用户模板） | ✅ | NEWDECK_SELECT 4:tech、预览刷新 |
| 应用 | 多窗口/标签页 | ❌ 已取消 | 用户决定（2026-12-14）：聚焦单文档 + 模板库 + 侧边栏切换 |
| 演示 | 重渲染后不跳回第 1 页 | ✅ | 0.8s 事件抑制窗，hudPage=2 |
| 演示 | 工具栏图标+文字（可见性） | ✅ | displayMode=.iconAndLabel，AX 读出「结束演讲」 |
| 预览 | Reveal 4.3.1 内嵌渲染，零 CDN | ✅ | SMOKE scripts 列表 |
| 预览 | 光标跟随（编辑哪页显示哪页） | ✅ | cur 探针 3 场景 |
| 预览 | 公式（KaTeX 本地）/ 代码高亮 / 表格 / 删除线 | ✅ | katexCount/hljsClasses/tableCount |
| 预览 | 换页动画自演示（demo flip） | ✅ | demoRan + loop 采样 |
| 联动 | FSEvents 外部热更新 + 冲突横幅 | ✅ | total 6→7 实测 |
| 主题 | 11 内置主题 + 发现导入的 CSS | ✅ | THEMES 列表含 custom |
| 主题 | 工具栏主题/动画即选即用 | ✅ | TOOLBAR_THEME 落盘 |
| 主题 | 主题/动画说明文案 | ✅ | GENERAL_POPUPS |
| 新建 | ⌘N 面板：4 模板 + 色卡 + 实时预览 | ✅ | sheet 挂载探针 |
| 设置 | ⌘, 通用/编辑器/主题管理 | ✅ | SETTINGS_TABS |
| 本地化 | 中/英，跟随系统 + 手动覆盖 | ✅ | en/zh 双跑对比 |
| 窗口 | 演讲者↔观众事件级同步（slidechanged 桥） | ✅ | PRESENTER/AUDIENCE 探针 |
| 窗口 | 备注双向编辑（面板→md 注释，400ms 防抖） | ✅ | NOTE_WRITTEN_BACK |
| 窗口 | ⌘E 快编面板（演讲中改正文，Esc 收起） | ✅ | QUICK_WRITTEN_BACK |
| 窗口 | 演讲者页号/计时/上一页-下一页 | ✅ | page=2/6, 00:00 计时 |
| 分发 | .app 打包 + ad-hoc 签名 + 文档类型注册 | ✅ | plutil + open -a 验证 |

## 已知坑（简表，详见 docs/ARCHITECTURE 与 skill）

1. FSEvents `sinceWhen` 必须 SinceNow
2. `loadHTMLString` 无法加载 file:// 子资源 → App Support + `loadFileURL`
3. `RevealMath` 默认是 MathJax2（CDN）→ 用 `.KaTeX`
4. NSTextView 裸删 font/颜色属性 → 系统字体/黑字回退
5. `slidechanged` 监听必须先挂再跳页
6. `textView.string =` 光标落 EOF → 重置到 0
7. 插件脚本每轮 initialize 重复注入 → 快照 diff 清理
8. 裸二进制与 .app 的 UserDefaults 域不同
