# 幕演指令与功能收口优化方案（v0.34.0 · 规划）

> 来源：2026-12-16 两次分析（指令体系重复分析 + 功能重复/边界分析）。目标：以 Reveal 为唯一底层模型，收敛语法和入口，减少重复与认知负担；不破坏现有 Markdown/Marp/Reveal 兼容语法；未获推送指令前版本保持 0.33.0。

## 约束
- 不引入 Vue/Vite/Node、不引 CDN，保持离线单文件 App。
- 兼容旧语法长期保留，不做破坏性删除；菜单/速查默认只发规范写法。
- 中英双语（L10n.t）；每次变更同步 CHANGELOG / PROGRESS / ROADMAP。
- 不做（按哥决定）：Draggable、录制+摄像头、Magic Move、Live Coding、多文件/多标签、公网隧道。
- 每个节点做定向单测/探针；全量回归仅在哥明确要求时跑。

## 目标架构
1. **唯一底层模型**：幻灯片/元素属性归一化为统一 `SlideDirectives`，渲染输出 Reveal HTML 属性。
2. **三层写法**：
   - 文档 frontmatter：camelCase 全局语义键（theme/transition/backgroundTransition/globalTop/globalBottom…）
   - 幻灯片块级 YAML：camelCase 语义键（layout/class/background/transition/visibility/autoScaling/slideTop/slideBottom…）
   - 元素级：Reveal 原生 `class="fragment ..."`、`data-fragment-index`、`data-auto-animate*`、`data-id`
   - 代码 fence 属性：`maxHeight=` / `lineNumbers` / `src=` / `group=` / `title=`
   - 行内：`:icon-name:`
3. **兼容层**：Reveal `<!-- .slide: data-* -->`、Marp 指令（`_class`/`_backgroundColor`/`_transition`/`header`/`footer`/`![bg]`/`*`/`1)` 分步列表）只做输入适配，菜单不再主推。
4. **单一入口原则**：设置中心=持久配置源；导出中心=导出唯一入口；搜索入口带范围；分享中心=所有分享方式；演示状态模型=舞台状态与工具分层。

---

## 节点 N0：清查与零风险清理
- [x] catalog 去重：移除重复的 `fragment-step-same` / `fragment-step-2`（`auto-animate` 与 `auto-animate-flag` 保留：前者跨页示例、后者单页片段）
- [x] 每条 RevealCatalog 条目增加 canonical / legacy 标记（Marp/columns/img-side/code-lines/slide-transition 归 legacy）
- [x] 更新 README/README.en 过时数字（fragment 19 种等）与功能说明
- 验收：`swift test` 全绿；catalog 无重复 id 单测；无行为变化

## 节点 N1：统一指令解析模型（SlideDirectives）
- [x] 新增 `SlideDirectives`（layout/class/background*/transition/backgroundTransition/visibility/autoScaling/autoAnimate*；style/layers 仍由既有路径处理）
- [x] 输入归一化：块级 YAML、`.slide data-*`、Marp 注释指令 → 同一模型
- [x] 统一输出 Reveal attributes/class；统一 transition / backgroundTransition 6 值校验（非法值忽略）
- [x] 块级 frontmatter 补全 autoAnimate 系列别名（autoAnimate/autoAnimateDuration/autoAnimateEasing/autoAnimateUnmatched/autoAnimateId/autoAnimateRestart）
- [x] 保留 Marp/Reveal 兼容解析
- 验收：同一配置四种写法输出的 Slide.meta/html 等价单测；现有 41+ 测试全绿

## 节点 N2：入口统一与文档
- [x] 斜杠/右键/速查默认只呈现 canonical 写法；兼容写法收进「兼容语法（Marp）」分组（速查 All 隐藏 legacy）
- [~] 合并重复概念：legacy 标记完成；菜单分组进一步合并留待后续（布局/背景/过渡分组已按兼容分类隔离）
- [x] 新增 `docs/DIRECTIVES.md`：推荐写法 / 兼容写法 / 对应关系总表
- 验收：菜单项无重复、无孤立条目；中英双语校验

## 节点 N3：导出中心
- [x] 新增统一导出对话框：按文档类型（Markdown/PDF）显示可用格式
- [x] 选项：格式（PDF/图片序列/当前页 PNG/PPTX/HTML/备注 TXT/数据包/批注导出）、范围（全部/当前/自定义 1,3-5）、含备注、按 fragment 分页（含批注/白画布走对应格式）
- [~] 菜单新增「导出中心…」置顶；旧导出项暂保留为兼容快捷（后续可归入高级导出）
- 验收：导出中心定向探针（各格式/范围选项）；旧导出函数保留兼容

## 节点 N4：统一搜索
- [x] 一个主搜索入口，范围切换：当前文档 / 当前演示 / 当前文件夹（⌘⇧F）
- [~] 统一快捷键并保留旧键别名（旧库搜索 ⌥⌘⇧F；Reveal ⌃⇧F 保留）；导航器输入框仍保留既有能力
- [~] PDF 走专用搜索面板（含 OCR），当前演示范围按 slide 文本搜索；结果类型标记可继续增强
- 验收：Markdown/PDF 各范围搜索探针；快捷键冲突检查

## 节点 N5：演示状态模型 + 设置单一来源
- [x] 定义舞台状态机：StageState 已实现（normal/black/white/frozen/break）；工具层白画布仅 normal 可用；进入特殊状态自动收起白画布
- [x] 明确互斥/叠加规则：进入黑/白/冻结/休息自动收起白画布；状态矩阵测试完成；Esc 优先级 休息 > 备注/输入框 > 观众窗填充 > 结束演讲
- [x] 设置中心补齐跨页淡入/打字机开关；typewriter/crossfade 统一走 SettingsStore，菜单读写同源并即时生效（其余开关沿用 SettingsStore/UserDefaults 键）
- 验收：状态矩阵探针（黑/白/冻结/休息/白画布/画笔互斥）；设置修改各处同步

## 节点 N6：主题/分享/数据持久化统一
- [x] 主题中心：设置中心主题页签 + 右侧选中主题色板预览/风格说明（自定义 CSS 显示文字说明）
- [x] 分享中心：统一 sheet（遥控/局域网/HTML/数据包/状态摘要）已完成；二维码走局域网分享弹窗；Clicker 在手机遥控页内
- [x] Markdown 墨迹已有 .muyan-ink.json 旁车；数据包 .muyan 支持 Markdown（kind=markdown：备注/墨迹/设置）与 PDF 双向导入导出
- 验收：主题切换探针；分享入口探针；数据包往返单测

## 节点 N7：质量、文档与发布准备
- [~] 预检增强：图片 alt / 缺备注 / font-size<16px 提示已完成；对比度检查留作可选（需结合主题渲染）
- [x] README/README.en、CHANGELOG、PROGRESS、ROADMAP、DIRECTIVES 全面同步（README 更新区块 + DIRECTIVES + 变更记录）
- [ ] 全量回归（仅在哥明确要求时）→ 升版本 → 推送/Release（待哥指令）

## 推荐实施顺序
N0 → N1 → N2 → N3 → N4 → N5 → N6 → N7

其中 N0/N1 是基础（低风险、收益面最大）；N3/N4 用户感知最强；N5/N6 是体验收口；N7 发布前统一收尾。
