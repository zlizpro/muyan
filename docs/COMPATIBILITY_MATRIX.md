# 指令兼容矩阵（Reveal / Marp / Slidev / Muyan）

> 状态：v0.34.3 之后未发布阶段实测基线（2026-12-17）
> 图例：✅ 完整支持 · 🟡 兼容子集/有已知限制 · ❌ 不承诺 / 用户决定不做

## 1. Deck 级

| 能力 | Reveal 兼容 | Marp 兼容 | Slidev 兼容 | Muyan 原生 |
|---|---|---|---|---|
| 主题 theme | ✅ | 🟡 内置映射 | 🟡 | ✅ `muyan.theme` |
| 画幅 width/height/size | ✅ | 🟡 | 🟡 | ✅ `muyan.size`（16:9/4:3/9:16/WxH） |
| 全局换页 transition | ✅ | ✅ | ✅ | ✅ `muyan.transition` |
| transitionSpeed | ✅ | 🟡 | 🟡 | ✅ |
| 全局背景切换 backgroundTransition | ✅ | 🟡 | 🟡 | ✅ |
| 页码 slideNumber | ✅ |🟡 `paginate` 映射 | — | ✅ `muyan.slideNumber` |
| showSlideNumber | ✅ | — | — | ✅ |
| autoSlide / loop / rtl / shuffle / progress / center | ✅ | — | 🟡 | ✅ |
| navigationMode / arrowMode / mouseWheel | ✅ | — | — | ✅（`arrowMode` 为幕演扩展） |
| autoScaling | 🟡 幕演扩展 | ✅ | ✅ | ✅ |
| codeTheme | 🟡 幕演扩展 | — | ✅（局部） | ✅ |
| marpListFragments | — | — | — | ✅ `auto/always/off` |
| globalLayers | 🟡 幕演扩展 | ✅ header/footer | ✅ slideTop/Bottom | ✅ `muyan.globalLayers` |
| defaults | — | — | — | ✅ `muyan.defaults` |
| advanced 透传 | ✅ Reveal config | 🟡 | 🟡 | ✅ `muyan.advanced` |

## 2. 页面级

| 能力 | Reveal `.slide` | Marp 指令 | Slidev 块 yaml | Muyan 块 |
|---|---|---|---|---|
| 布局 layout | ✅ | ✅ | ✅ 17 种 | ✅（严格校验） |
| 类名 class | ✅ | ✅ | ✅ | ✅（追加合并） |
| 文字颜色 color | ✅ 幕演扩展 | ✅ | ✅ | ✅ |
| 背景色/图/渐变/视频/iframe | ✅ | ✅/🟡 | ✅ | ✅ 嵌套 `background` |
| 背景 size/position/repeat/opacity | ✅ | 🟡 | 🟡 | ✅ |
| transition | ✅ | ✅ | ✅ | ✅（6 值校验） |
| visibility | ✅ 幕演扩展 | — | ✅ `hide: true` → hidden | ✅ normal/hidden/uncounted |
| paginate true/false/skip | ✅ | ✅ `_paginate` | — | ✅（local true 自动启用页号层） |
| autoScaling | ✅ | ✅ | ✅ | ✅ |
| autoAnimate + duration/easing/unmatched/id/restart | ✅ | — | ✅ | ✅ 布尔或嵌套对象 |
| layers top/bottom | 🟡 幕演扩展 | header/footer | slideTop/Bottom | ✅ |
| notes | ✅ HTML 注释 | ✅ | ✅ | ✅ `notes:`（与注释合并） |
| list normal/steps | 🟡 | ✅ `*`/`1)` | — | ✅（muyan 页面默认 normal） |

## 3. 内容级 / 元素级

| 能力 | 状态 | 说明 |
|---|---|---|
| Fragment 19 种效果 | ✅ | `class="fragment fade-up"` 等；编辑器右键/斜杠可插入 |
| 同步 fragment index | ✅ | `data-fragment-index` |
| Auto-Animate 元素 | ✅ | `data-id`；运行时探针验证真实 morph |
| 代码 fence 属性 | ✅ | `lineNumbers` / `maxHeight` / `src` / `group` / `title`（maxHeight 仅 px） |
| 魔法行高亮 | ✅ | `{1-2|3}` |
| 离线图标 23 个 | ✅ | `:check:` / `:rocket:` 等 |
| 公式 | ✅ | KaTeX；`math: mathjax` 忽略 |
| Mermaid | ✅ | 本地库 |
| 媒体 video/audio/iframe | ✅ | 原生 HTML；交互式背景 iframe ❌ |
| scoped CSS | ✅/🟡 | 支持 `@media/@supports/@keyframes` 递归作用域；复杂 selector 仍为子集 |
| 备注顺序 | ✅ | 页首注释 → muyan notes → 行内注释 |
| Slidev layouts 17 种 | 🟡 | CSS 近似，无 Vue 槽位/MDC |
| Slidev `[click]` 备注步骤 | ✅ | HUD/手机同步 |
| Slidev MDC / Vue 插槽 / twoslash | ❌ | 正式不承诺 |
| Slidev dragPos 拖拽编辑 | ❌ | 用户决定不做 |
| 录制 + 摄像头小窗 | ❌ | 用户决定不做 |

## 4. 优先级（已实现）

```text
页面 ```muyan 块
> 页面 ```yaml 块（Slidev 兼容）
> <!-- .slide: ... -->（Reveal 兼容）
> Marp 单页指令 <!-- _key: ... -->
> Marp 延续指令 <!-- key: ... -->
> 文档 frontmatter `muyan:` 显式字段
> 文档 `muyan.defaults`
> 顶层 Reveal config / Marp 全局 / Slidev headmatter
> 幕演默认配置
```

## 5. 诊断与失败语义

- `muyan` 原生：未知 key / 非法枚举 / 错误类型 → **error**
- 旧方言：未知 key → **warning**，保持兼容
- 背景同时写 color/image/gradient → **warning**，生效顺序 `gradient > image > color`
- 半成品 `muyan` 块 YAML 解析失败 → 沿用上一次有效指令 + error/info 诊断，不清空预览
- 所有诊断进入 `MarkdownDeck.diagnostics`，Preflight 显示（含 slide 序号）

## 6. 已验证的运行时探针

| 探针 | 覆盖 | 结果 |
|---|---|---|
| `SD_SMOKE_RDFIX` | Reveal 默认 1280×720、渐变、代码属性对齐、Marp color/paginate | RDFIX_OK: true |
| `SD_SMOKE_MUYANSYNTAX` | Muyan deck/slide 解析、4:3、布局、渐变、uncounted、list | MUYANSYNTAX_OK: true |
| `SD_SMOKE_MUYANINSERT` | 斜杠/菜单插入最小 muyan 块 | MUYANINSERT_OK: true |
| `SD_SMOKE_MUYANUPDATE` | 更新/替换 muyan 字段不重复 | MUYANUPDATE_OK: true |
| `SD_SMOKE_MUYANBG` | 渐变 → 纯色背景替换无重复 | MUYANBG_OK: true |
| `SD_SMOKE_MUYANDECK` | 文档级 muyan 配置写入/更新 | MUYANDECK_OK: true |
| `SD_SMOKE_GRADLAYER` | 渐变页全局层保持 absolute | GRADLAYER_OK: true |
| `SD_SMOKE_PAGINATELOCAL` | 局部 paginate:true 仅该页显示 | PAGINATELOCAL_OK: true |
| `SD_SMOKE_CONTEXTMUYAN` | 右键菜单指令/背景写入 | CONTEXTMUYAN_OK: true |
| `SD_SMOKE_AUTOANIMATE` | 真实补间（0.8s / 非单位 matrix） | AUTOANIMATE_OK: true |
| `SD_SMOKE_BGVIDEO` | background.video 创建 video/source、左右双 pane 背景、iframe 属性 | BGVIDEO_OK: true |
| 单测 | `MuyanTests` / `MuyanCoreTests` | 60/60 + 4/4 |

## 7. 待补缺口

- `style scoped` 复杂 CSS（grid/伪元素/嵌套函数）仍为子集
- 背景视频/分屏背景探针已补（BGVIDEO_OK: true）
- Slidev 部分高级块字段（`hideInToc`、`routeAlias` 等）未实现
- 设置中心尚未逐项展示 Muyan 注册表说明
- 旧稿一键迁移工具（当前为迁移指南手动对照）

## UI 策略与代码位置（兼容层只读）

> 默认 UI（斜杠、普通补全、速查插入）只推荐 `muyan` 原生语法；旧写法能继续解析和渲染，但不再提供插入入口。
> frontmatter 补全不再出现 `marp:` / `header:` / `footer:` / `headingDivider:` / `math:` / `style:`；斜杠菜单不再出现「兼容语法（旧写法）」；速查表「兼容语法（只读）」仅参考、插入按钮禁用；已删除冗余手写 flex 分栏和 raw `<pre><code data-line-numbers>` 示例。

兼容解析层已与主流程隔离到 `Sources/Muyan/Compat/`：

- `MarpCompat.swift`：Marp 指令注释/延续、headingDivider、主题/过渡常量、fit 标题、分步列表、`![bg]` 背景解析与渲染、scoped style 作用域 CSS
- `SlidevCompat.swift`：Slidev 块级 frontmatter 提取
- `RevealLegacyCompat.swift`：`<!-- .slide: ... -->` 属性解析与 updateSlideMeta 合并
- 这三层只读、冻结：新功能只进 `muyan` 原生模型。

默认隐藏 / 不再插入：

- frontmatter 补全不再出现 `marp:` / `header:` / `footer:` / `headingDivider:` / `math:` / `style:`
- 斜杠菜单不再出现「兼容语法（旧写法）」子菜单
- 速查表「兼容语法（只读）」仅只读参考，插入按钮禁用
- 旧写法遇到未知 key 只给 warning，不阻断渲染；`muyan` 原生块仍然严格 error

明确不承诺：

- Slidev 完整 MDC / Vue 组件 / 插槽 / `dragPos`
- Marp 完整引擎、主题和插件生态
