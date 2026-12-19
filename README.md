# 幕演（Muyan）

[English](README.en.md) | 简体中文

**本地优先的 macOS 演示 App**：内置 Markdown 编辑器 + Reveal.js 实时预览 + 集成演讲者界面 + 观众窗，同时支持把 **PDF 直接作为演示文稿** 播放。纯 Swift 实现，零 Node、零浏览器依赖，资源全部内嵌，首次启动即可完全离线使用。

> 当前版本：**v0.35.1**（macOS 14+ · Apple Silicon arm64）；main 分支持续增加功能，最新能力见下方功能说明。

> **本项目使用 Hermes + deepseek-flash 编程工具开发（Hermes Agent + DeepSeek Flash）。** 欢迎感兴趣的朋友一起来增加新的功能、完善程序——欢迎提交 Issue 和 Pull Request！

## 功能亮点

### v0.35.1 更新：工具栏收纳与斜杠补全完善

- 小尺寸/分屏编辑器工具栏：命令面板、文档设置支持 icon-only 折叠，≥360pt 仍可见；紧凑组间距收紧
- 工具栏「⋯」改为分组弹层：页面操作 / 本页属性 / 文档与工具；属性行右侧显示当前值，删除红色置底，禁用项灰显
- 斜杠补全本地化补齐：autoAnimate / arrowMode / codeTheme、代码主题、缓动、时长、背景尺寸/位置/平铺等全部中英切换；英文界面指令说明不再回落中文
- 修复编辑器关闭/失焦/最小化后斜杠补全弹窗残留桌面

### v0.35.0 更新：幕演原生指令集 Muyan Syntax v1 + 零门槛排版 + 兼容层收尾
- **一套语法，两处书写**：文档开头 `muyan:` frontmatter + 每页开头 ` ```muyan ` YAML 块；Reveal 继续作为唯一运行时后端，旧 Reveal / Marp / Slidev 写法保留只读兼容（UI 默认只推荐 muyan）
- **统一模型**：`DeckDirectives` / `SlideDirectives` / `DirectiveDiagnostic` / `DirectiveRegistry` 收口；严格校验（未知 key/非法枚举/错误类型报 error，背景冲突 warning）
- **边写边演示**：指令块可省略、整块置空行保行号、半成品 YAML 沿用上一份有效指令、不打断输入/IME/焦点；语法高亮 + key/value/嵌套补全
- **入口统一**：斜杠菜单、插入菜单、右键菜单、速查表均接入 Muyan 指令与背景/文档配置模板；新增内置模板《幕演原生语法》
- **兼容修复**：局部 `paginate: true`、渐变页图层定位、Marp 左右双分屏背景、scoped CSS `@media/@keyframes`、背景冗余属性清理、Auto-Animate 真实 morph 探针
- **文档**：`docs/MUYAN_SYNTAX.md`、`docs/DIRECTIVES_UNIFICATION_PLAN.md`、`docs/COMPATIBILITY_MATRIX.md`、`docs/MIGRATION_TO_MUYAN.md`、`docs/AGENTS.md`

### v0.34.3 更新
- 修复演讲者界面顶部栏左侧颜色不一致：新增 64pt 通栏背景，交通灯 / 侧栏按钮 / 页码区域与整体顶部栏同色（随深浅色刷新）
- 保留自定义侧边栏界面（已撤销原生侧栏方案 B）

### v0.34.2 更新
- 顶部栏新增 macOS 风格侧边栏开关（sidebar.left）：编辑界面与演讲者界面都可在顶部栏自由收起/展开侧边栏；状态分别记忆（普通编辑 / 演讲模式）；演讲者顶部栏按钮与编辑器一致为纯图标 44×44

### v0.34.1 更新
- HUD 右侧工具区视觉优化：画笔/激光等宽 40pt 分段控件、备注区卡片化（标题+编辑区统一圆角卡片）、布局改为固定宽度「布局 ▾」下拉菜单（标准/备注优先/下一页优先 + 展开/收起）；底部按钮组紧贴下一页预览，去掉中间大块空白

### v0.34.0 更新
- **统一指令模型**：块级 YAML / Marp 指令 / Reveal `.slide` 属性统一归一化为 Reveal 属性（`SlideDirectives`）；详见 `docs/COMPATIBILITY_MATRIX.md`；兼容语法归入速查表「兼容语法（只读）」分组（只读参考）
- **统一入口**：导出中心（格式/范围/选项按文档类型适配）、统一搜索（当前文档/当前演示/当前文件夹）、分享中心（遥控/局域网/HTML/数据包）、主题中心（右侧选中主题色板预览）
- **演讲者体验**：HUD 备注升级独立 NSTextView（草稿提交/保存与退出自动提交/Esc 回预览）；备注支持 `[click]` / `[click:n]` 标记并与手机遥控页同步高亮；HUD 三种布局预设（标准/备注优先/下一页优先）；同一步 `data-fragment-index` 速查/斜杠/右键入口与步骤分组预览
- **语义语法与内容**：12 种 `layout:` 语义布局；代码 fence 属性 `maxHeight/lineNumbers/src/group/title` 与代码分组标签页；22 个离线图标 `:icon-name:`；全局层 `globalTop/globalBottom`（支持 `{{page}}/{{total}}`）；块级 YAML frontmatter；Auto-Animate id/restart、背景切换 6 值与 19 种 fragment 效果
- **手机遥控**：支持演讲前提前开启/配对，手机显示等待态与「开始演讲」按钮；新增 Clicker 大按钮模式
- **数据与导出**：Markdown/PDF 均支持 `.muyan` 数据包；页码范围 PDF / 当前页 PNG；预检新增图片 alt 与缺少演讲备注提示；设置中心补齐打字机/跨页淡入开关（SettingsStore 单一来源）
- **舞台状态**：`StageState` 统一 normal/black/white/frozen/break，进入特殊状态自动收起白画布

### 历史版本更新（v0.11.x）
- **演讲分栏可选（v0.11.4）**：设置 → 通用 → 演讲分栏，或 `演示 → 演讲分栏 ▸`，可选「左右并排」或「上方预览 · 下方编辑」；上下分栏保留左侧幻灯片侧边栏全高与右侧 HUD 全高，分隔线可拖动并记住比例
- **演讲编辑自动冻结（v0.11.5）**：演讲中修改编辑栏文字自动冻结观众当前页，停止输入并自动保存后自动释放（手动冻结保留）；冻结期间新 deck 暂存不推送
- **编辑器自动补全（v0.33.0）**：斜杠 `/` 命令任意位置触发并支持中文/英文关键词实时过滤（`/表`、`/code` 等），↑/↓/Enter/Tab/Esc/鼠标选择；frontmatter 键值自动补全；代码围栏语言补全；`![](...)` 图片与 `[...](...)` Markdown 文件路径补全
- **菜单整理（v0.11.3）**：`显示` 精简为 9 项；新增 `演示` 菜单（演讲控制 / 绘图与指针 / 观众与遥控 / PDF 等子菜单，按状态启用）；`文件` 新增 `导出 ▸` / `导入 ▸` 归并批注与文档数据
- **观众窗桌面（v0.11.2）**：`观众窗 ▾ → 移动到` 选非当前桌面自动无边框全屏并保留桌面归属，隐藏/显示不丢失桌面与全屏；移回当前桌面恢复 16:9 窗口

### PDF 演示（PDF Presentation）
- **直接打开 PDF**：顶栏「打开」/ 文件菜单 / 命令行 / 拖入，复用同一个集成演讲者界面与观众窗；**源 PDF 只读**，不会被保存逻辑改写
- **左侧固定侧边栏**：PDF 书签大纲（按层级缩进，无书签时回退为页面列表），每行显示 360px 页面缩略图、页码/标题、备注圆点，当前页自动高亮、点击跳页
- **导航**：点击侧边栏或预览翻页；⌃G 返回上一页（当前页与上一访问页切换）；HUD 页码 `▾` 菜单列出 PDF 书签 + 全部页面（含「页面缩略图…」「搜索 PDF…」）；显示菜单可打开**悬浮缩略图导航面板**（页面缩略图 + 全文搜索 + 下一个循环）
- **PDF 全文搜索**：基于 PDFKit 文本层；扫描件自动用系统 Vision OCR（中/英，后台逐页，缓存 `<pdf>.muyan-ocr.json`）后可搜索；大小写不敏感、返回上下文片段，点击结果或按回车跳转
- **每页备注**：HUD 备注框在 PDF 模式可编辑，自动保存到旁车 `<pdf>.muyan-notes.json`，重新打开或 PDF 自动重载后保留
- **PDF 变化自动重载**：FSEvents 检测到 PDF 被重新编译覆盖后自动重建页面并保留当前页与备注
- **按需渲染与缓存**：页面通过 `muyan-pdf://` 自定义 scheme 按需由 PDFKit 渲染为 PNG，全局 NSCache（128MB / 80 张）淘汰旧页；长文档按页数自适应分辨率（≤60 页 1600px / 61–150 页 1200px / >150 页 1000px）；导航缩略图与文本提取均按需生成
- **复用全部演示能力**：幻灯片/观众窗同步、HUD 计时与下一页缩略图、黑屏 B / 白屏 W、激光 L、画笔批注 P、白画布 ⌃⇧K、跨页淡入、手机遥控
- **缩放与平移**：⌘+ / ⌘- / ⌥⌘0 或预览左上角 `− 100% + 1:1` 控件；⌥/⌘+滚轮、触控板捏合缩放（100%–400%），放大后拖拽平移；笔迹/链接/高亮坐标随缩放对齐，观众窗同步，翻页自动重置
- **演讲控制台 HUD 改版（v0.10.0，方案 A）**：页码步进器 + 计时卡片（暂停/重置/⋯ 菜单）、分段式工具条（总览/画笔/激光）、观众画面四宫格（冻结/黑屏/白屏/休息）；画笔上下文条仅在激活时展开，计时目标/模式收进计时卡片 ⋯ 菜单
- **导航器升级**：浮动缩略图面板支持 **列表 / 网格** 切换；单一输入框既能输入页码回车跳转，也能全文搜索（OCR/高亮）；网格显示缩略图、帧步骤、备注点与当前页高亮
- **Beamer 帧分组**：自动把连续 overlay 构建步骤页归为一帧（文本层包含度 ≥85%）；**⇧→ / ⇧←** 或显示菜单按帧跳转，同帧步骤共享一份备注，预览信息栏显示「帧 X/Y · 步骤 a/b」
- **PDF 分屏备注（Split Notes）**：`演示 → PDF → PDF 分屏备注`可选择备注在右/左/上/下半；观众与预览只显示幻灯片半区（2× 分辨率裁剪），备注半区文字显示在 HUD 备注区下方「分屏备注：」；链接与搜索高亮坐标自动重映射
- **数据包与数据管理**：`文件 → 导出 / 导入` 或 设置 →「数据」可导出/导入 `.muyan`（备注 + 笔迹 + OCR + 演示设置，不含 PDF）；「已存文档数据…」列出当前文件夹的旁车数据（标记 PDF 缺失），支持移入废纸篓清理
- **导出**：批注按页保存到 `<pdf>.muyan-ink.json`（不修改 PDF）；`文件 → 导出 → 导出带批注 PDF…`用 CoreGraphics 保留原 PDF 矢量页并叠加幻灯片笔迹；「导出带批注 PDF（含白画布）…」会在有白画布笔迹的页后追加纯白页并叠加 `sNw` 笔迹；「导出当前页（含批注）PNG…」同样可用

### Markdown 写作与实时预览
- 内置 Markdown 编辑器：行号、语法高亮、光标跟随预览、自动保存、外部修改冲突提示
- **预览模式保留侧边栏大纲**（隐藏源码编辑区），点击大纲项直接跳转预览页
- 大纲侧栏、全库搜索（⌘⇧F）、演示库模板、新建面板（模板/主题/动画实时预览）
- 编辑器增强：表格 Tab 导航与格式化、代码围栏自动收尾、斜杠命令 `/`、打字机模式
- 右键选中文字 →「设为逐条出现 ▸」19 种 fragment 效果，无需手写 HTML
- 顶栏：新建 / 打开 / 文件名与路径 / 编辑·分屏·预览 / ☾ / ✦ / ▶ 开始演讲（PDF 模式下隐藏 Markdown 专用控件，改为显示「缩略图」按钮）

### Reveal 演讲能力
- **主题与动画**：11 套 Reveal 主题、6 种换页动画，支持导入自定义 CSS 主题
- **跨页淡入**：`演示 → 跨页淡入` 可开启「跨页淡入（0.4s）」（fade），Markdown 与 PDF 演示均适用
- **片段动画**：`fragment` 逐条出现、`data-fragment-index`、19 种动效（淡入上移/下移、左右滑入、放大进入、放大强调、删除线、红色高亮、先显后隐等）
- **Auto-Animate**：`data-auto-animate` 跨页元素平滑变形（支持无值布尔属性）
- **垂直子页**：`--` 分隔二维导航，与扁平页序、大纲、HUD、观众窗保持同步
- **代码逐行高亮**：`data-line-numbers="1-2|3|4"` 分步高亮
- **公式与图表**：KaTeX 数学公式、Mermaid 流程图、highlight.js 代码高亮（全部本地）
- **单页样式**：`<!-- .slide: ... -->` 逐页设置过渡、背景色/图、背景视频、iframe、背景过渡动画、自动翻页
- **自动播放**：整份 `autoSlide` 或单页 `data-autoslide`
- **搜索**：⌃⇧F 打开 Reveal 搜索（Markdown）；PDF 模式使用「显示 → PDF 全文搜索…」
- **总览与缩放**：HUD 总览按钮 / O；Reveal zoom 插件（Alt+点击）
- **导出**：Markdown PNG 逐页图片、PDF 整份导出（含垂直子页回归）

### 集成演讲者界面（唯一演讲界面）
- 编辑器窗口即为演讲控制台：左侧大纲侧边栏、中间预览、右侧 HUD（PDF 模式左侧为书签/页面缩略图列表）
- HUD 工具栏一行等分大按钮：**总览 / 画笔 / 激光 / 黑屏 / 白屏**（图标 + 中文/英文文字 + 开启态高亮）
- **白屏（W）**：观众窗显示白色幕布，只影响观众窗、演讲者预览与 HUD 保持可见，期间冻结翻页，与黑屏互斥
- 页码、墙钟 + 计时（⏸ 暂停 / ↺ 重置 / ⏱ 秒表·⏳ 倒计时切换 / ◎ 目标时长；倒计时 ≤5 分钟橙、≤1 分钟紫、超时红并显示 -mm:ss）、可编辑备注、下一页缩略图、上一页/下一页/结束演讲、页码 `▾` 跳转菜单
- **结束页占位**：最后一页时 HUD 下一页区显示黑底「演示结束 / End of presentation」
- **PDF 高清缩放**：放大超过 125% 自动切换到 2× 高清页图（最高 3200px），缩回 100% 恢复缓存图
- **冻结观众画面（F）**：HUD「❄ 冻结画面」或显示菜单；观众屏停在当前页，演讲者继续翻页/操作，解除后同步到当前页与笔迹
- **休息倒计时 Break**：HUD「☕ 休息 Break」或显示菜单，5/10/15/30/自定义分钟；观众屏黑底大字倒计时，Space/Return/Esc 或按钮结束；与黑/白屏、冻结互斥
- **演示防息屏**：演讲/观众窗显示期间自动持有 NoDisplaySleep 断言；**输入上下文保护**：备注/搜索框输入时禁用快捷键、Esc 不结束演讲
- 演讲时点击预览画面即可推进片段/翻页
- **Go Back（⌃G）**：在当前页与上一访问页之间切换

### 画笔批注 / 白画布 / 激光
- **画笔批注（P）**：在预览画面按住拖动绘制，观众窗实时镜像；笔刷可选**圆珠笔**（实色圆头）或**荧光笔**（半透明宽笔画）；7 种颜色、3 档粗细，按笔画记忆；开启后 HUD 出现笔刷条，可**撤销上笔（Z）**、**重做（⇧Z）**、**白画布**、**清除本页**；显示菜单可「清除全部批注」
- **按页隔离 + 自动保存**：笔迹按页保存到旁车 `<文件名>.muyan-ink.json`（不修改源文件），下次开始演讲自动恢复；观众窗同步；「批注文件」菜单可导出/导入批注 JSON、导出当前页含批注 PNG、导出带批注 PDF（PDF 演示）
- **白画布（⌃⇧K）**：每页拥有独立白色画布与独立笔迹层（`sNw`），切换不丢失幻灯片或白画布上的笔迹；观众窗同步；撤销/重做/清页按当前可见画布操作
- **激光笔（L）**：带渐隐拖尾，同步观众窗；显示 → 激光外观提供 红色激光 / 白色圆点 / 红色圆环 三档预设 + **自定义外观编辑器**（圆点/圆环/靶心/方形、颜色、8–80px 大小、边框粗细/颜色、阴影、实时预览），支持外观配置 JSON 导入/导出

### 观众窗
- 单屏：16:9 浮窗（不遮挡编辑器）；多屏：外接屏无边框全屏，支持显示器热插拔与按桌面/显示器移动
- **可直接操作**：左键/触屏点按下一页，右键上一页；方向键、空格、PageUp/PageDown、Home/End 导航；所有操作回传主演讲界面，编辑器、HUD、观众窗完全同步
- 窗口可自由移动桌面、切换全屏、退出/恢复

### 手机遥控（局域网）
- 显示菜单 →「手机遥控…（局域网）」开启，弹窗显示局域网 URL、**6 位配对码**与二维码（扫码首次自动配对；也可以打开 `http://<局域网IP>:8765` 手动输入配对码）
- **配对码 10 分钟有效**；显示菜单 →「刷新手机遥控配对码…」可生成新码；同一来源 1 分钟内识别 5 次错误后限流 429
- 已配对 token 支持轮换（`/api/rotate`，旧 token 立即失效）
- 配对成功后手机会保存设备 token（localStorage），之后再次打开免输入；Mac 显示菜单 →「已配对遥控设备…」可查看并移除设备（移除后该设备需重新配对）
- 待配对页面/错误配对码返回 401/403；接口仅接受已配对 token（`?t=`），旧 `?k=` 不再直接授权 API
- 手机浏览器页面：**远程激光指针触控板**（按住拖动同步观众窗与演讲者预览）/ PDF 放大·缩小·1:1 / ⏲ 设置倒计时分钟数 / 上一页 / 下一页 / 返回上页 / 白画布 / 计时暂停继续 / ❄ 冻结 / 黑屏 / 白屏 / 结束演讲；实时显示页码、备注、计时、缩放与休息状态
- **实时推送**：`/api/events`（SSE，约 350ms 推送状态）；动作接口 `/api/next` `/prev` `/back` `/black` `/white` `/whitecanvas` `/timer` `/end` `/start`
- 权限校验：`/api/*` 仅接受已配对设备 token（`?t=` 或 cookie），无/错误 token 返回 401，配对码错误返回 403；仅用于可信局域网
- 技术：Network.framework NWListener 本地 HTTP 服务，端口 8765，无第三方库

### 其他
- 简体中文 / English 双语界面，跟随系统语言可覆盖
- 浅色/深色外观、多种编辑器字号与行高
- 文件夹级 FSEvents 监听、自动保存、冲突提示横幅

## 技术栈

| 层 | 技术 |
|---|---|
| 语言 / 构建 | Swift 6（SwiftPM）、arm64、macOS 14+ |
| 界面 | AppKit（NSWindow / NSTextView / NSToolbar）、WKWebView |
| 幻灯片运行时 | Reveal.js 4.3.1（随 App 内嵌，含 highlight / math / notes / zoom / search 插件） |
| PDF | PDFKit（打开/渲染/大纲/搜索/导出）、CoreGraphics（矢量 PDF + 笔迹叠加）、自定义 `muyan-pdf://` URL scheme handler、NSCache |
| Markdown | cmark-gfm（`swift-cmark-gfm`）+ Yams（YAML frontmatter） |
| 公式/图表 | KaTeX 0.16.11、Mermaid 10.9.1、highlight.js |
| 纯逻辑模块 | MuyanCore（计时模型 / 遥控配对策略，独立单测） |
| 手机遥控 | Network.framework（NWListener 本地 HTTP/SSE）、CoreImage（二维码） |
| 其他 | FSEvents（C shim）、SkyLight 私有 API（桌面/显示器移动，dlsym 容错降级） |
| 分发 | SwiftPM release binary + 手工 .app bundle + ad-hoc 签名 + DMG（hdiutil） |
| AI 编程工具 | **Hermes Agent + deepseek-flash (DeepSeek Flash)** |

运行期**不访问外部网络**（背景 iframe 由用户在文档中显式指定除外）；手机遥控默认关闭，仅在你主动开启后监听本机局域网端口。

## 安装（DMG）

1. 从 [Releases](https://github.com/zlizpro/muyan/releases) 下载最新 `Muyan-0.35.1-arm64.dmg`
2. 打开 DMG，把 **Muyan.app** 拖入 **Applications**
3. 首次启动若被 Gatekeeper 拦截（本应用为 ad-hoc 签名、未做 Apple 公证），在「应用程序」里**右键 → 打开**，或执行：

```bash
xattr -dr com.apple.quarantine /Applications/Muyan.app
```

当前 DMG 已带 Applications 快捷方式，拖入即完成安装。

## 从源码构建 / 打包

环境要求：macOS 14+、Apple Silicon、Xcode Command Line Tools（Swift 6）。

```bash
swift run                        # 开发运行
swift test                       # 单元测试（18 项）
bash Scripts/build_app.sh        # release 编译 + 打包 + ad-hoc 签名 + 安装到 /Applications
bash Scripts/make_dmg.sh         # 上一步 + 生成并校验 build/Muyan-0.35.1-arm64.dmg
bash Scripts/regression.sh       # 一键回归：22 项单测 + 10 个核心 GUI 探针 + 实时手机遥控检查（13 项）
```

- `Scripts/build_app.sh` 生成 `build/Muyan.app` 并复制到 `/Applications/Muyan.app`
- `Scripts/make_dmg.sh` 额外生成 UDZO 格式 DMG（内含 `Muyan.app` 与 `Applications` 链接）并执行 `hdiutil verify`

## 快捷键

| 键 | 作用 |
|---|---|
| ⌘N / ⌘O / ⌘S | 新建 / 打开 / 保存 |
| ⌘, | 设置 |
| ⌘⏎ | 开始 / 结束演讲（演讲界面集成在编辑器窗口内） |
| Esc | 结束演讲；本机全屏观众窗时先退出全屏 |
| ⌘0 | 显示编辑器窗口 |
| ⌘\\ | 切换分栏 |
| ⌘. | 焦点到预览 |
| ⌘⇧F | 演示库搜索 |
| ⌃⇧F | 在幻灯片中搜索（Reveal Search；PDF 用显示菜单的 PDF 全文搜索） |
| O | 总览模式 |
| B | 观众窗黑屏 / 恢复（黑屏时锁定导航） |
| W | 观众窗白屏 / 恢复（白屏时锁定导航） |
| L | 激光笔（演讲中） |
| F | 冻结 / 解除冻结观众画面（演讲中） |
| ⇧→ / ⇧← | PDF 下一帧 / 上一帧（演讲中，跳过构建步骤） |
| P | 画笔批注（演讲中） |
| ☕ | HUD「休息 Break」按钮选择分钟数，再点结束休息（或 Esc/Space/Return） |
| Z | 撤销上一笔批注（演讲中） |
| ⇧Z | 重做上一笔批注（演讲中） |
| ⌃⇧K | 白画布 / 回到当前页（每页独立笔迹层） |
| ⌃G | 返回上一页（当前页与上一访问页切换） |
| ← → ↑ ↓ / Space / PageUp / PageDown | 翻页（演讲中） |
| 观众窗内：左键 / 右键 | 下一页 / 上一页 |

## 项目结构

```
Sources/
├── FSEventsShim/            FSEvents C 封装（SDK 27 回调签名）
└── Muyan/
    ├── main.swift / AppDelegate.swift       入口 + 菜单
    ├── AppModel.swift                       Document + 演示状态 + 多窗协调 + 手机遥控状态
    ├── MarkdownPipeline.swift               YAML/frontmatter、--- 与 -- 分页、cmark-gfm→HTML
    ├── RevealJSBridge.swift                 Reveal 模板 + JS 桥（导航/片段/批注/激光/白板/黑屏/白屏/搜索）
    ├── PreviewWebView.swift                 WKWebView 封装（消息桥、远程导航、PDF scheme）
    ├── EditorWindowController.swift         分栏编辑器 + 集成演讲者界面 + PDF 侧边栏/大纲
    ├── PresentationHUD.swift                右侧 HUD（工具栏/计时/备注/下一页/页码 ▾ 菜单）
    ├── PresenterWindows.swift               观众窗（浮窗/全屏/显示器与桌面/悬停控件）
    ├── PDFDeck.swift                        PDFKit 读取、书签/搜索、备注、按需缩略图
    ├── PDFSchemeHandler.swift               muyan-pdf:// 按需渲染 + NSCache
    ├── PDFInkExporter.swift                 导出带批注 PDF（保留矢量 + 叠加笔迹）
    ├── PDFNavigatorController.swift         PDF 悬浮缩略图面板 + 全文搜索
    ├── RemoteControlServer.swift            局域网 HTTP/SSE 手机遥控服务（配对/设备 token）
  ├── RemotePairingStore.swift             已配对遥控设备 token 持久化
    ├── PointerSettingsWindowController.swift 自定义激光/指针外观编辑器
    ├── RevealCatalog.swift                  速查表目录（fragment/背景/Auto-Animate/代码行等）
    ├── RevealHelpWindow.swift               速查表窗口（⌘/）
    ├── MarkdownTextView.swift / MarkdownEditing.swift / MarkdownHighlighter.swift
    ├── DeckTemplates.swift / NewDeckSheet.swift / ThemeSheet.swift
    ├── DesktopSpaces.swift                  桌面枚举与移动（SkyLight）
    ├── LibrarySearchWindow.swift            全库搜索窗口
    ├── SettingsWindow.swift / SettingsStore.swift
    ├── WelcomeWindow.swift / EditorToolbar.swift / EditorStyle.swift
    ├── FileWatcher.swift / DeckHistory.swift / L10n.swift / DebugProbes.swift
Assets/SlideView/            Reveal.js 4.3.1 + 主题 + 插件 + KaTeX + Mermaid（内嵌离线）
Scripts/build_app.sh         release 构建 + .app 打包 + 签名 + 安装
Scripts/make_dmg.sh          DMG 打包 + 校验
Tests/                       MarkdownPipeline / 编辑 / 桥接单元测试
docs/                        ARCHITECTURE / CHANGELOG / PROGRESS / ROADMAP / PDF 系列文档等
```

## 文档

- 架构与数据流：[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md)
- 进度仪表盘：[docs/PROGRESS.md](docs/PROGRESS.md)
- 更新日志：[docs/CHANGELOG.md](docs/CHANGELOG.md)
- 路线图：[docs/ROADMAP.md](docs/ROADMAP.md)
- PDF 演示方案与架构：[docs/PDF_PRESENTATION_PLAN.md](docs/PDF_PRESENTATION_PLAN.md)、[docs/PDF_ARCHITECTURE.md](docs/PDF_ARCHITECTURE.md)
- PDF P1/P2/P3 进度：[PDF_P1_PLAN.md](docs/PDF_P1_PLAN.md)、[PDF_P2_PLAN.md](docs/PDF_P2_PLAN.md)、[PDF_P3_PLAN.md](docs/PDF_P3_PLAN.md)
- PDF 后续增强方案（P4–P7）：[docs/PDF_ENHANCEMENT_PLAN.md](docs/PDF_ENHANCEMENT_PLAN.md)
- 第三方组件声明：[THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 参与贡献

欢迎感兴趣的朋友一起来增加新功能、完善程序！无论是功能建议、Bug 反馈、文档改进、UI 打磨、测试还是 Pull Request 都非常欢迎。

1. Fork 本仓库并创建功能分支
2. 提交 PR 前先跑 `swift test`
3. 较大的改动建议先开 Issue 讨论
4. 提交即表示你的贡献以本项目的 MIT License 授权

## License

- 项目代码采用 **MIT License**，见 [LICENSE](LICENSE)（Copyright © 2026 zlizpro）
- 内嵌第三方组件遵循各自许可证：Reveal.js / KaTeX / Mermaid（MIT）、highlight.js（BSD-3-Clause）、cmark-gfm（BSD-2-Clause）、Yams（MIT）等，详见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)

## 已知限制

- 仅支持 macOS 14+、Apple Silicon（arm64）
- ad-hoc 签名，未做 Apple 开发者公证（首次启动需右键打开）
- PDF 演示当前不支持：表单/内嵌视频/JS 动作（后续可选增强）
- PDF 仅支持无密码可打开的文档；加密/损坏 PDF 会提示无法打开
- 手机遥控为局域网 HTTP（无 TLS），依靠 6 位配对码换设备 token（存 UserDefaults），仅用于可信局域网；移除设备即时失效
- 不实现多设备 Multiplex；背景 iframe 需要联网
