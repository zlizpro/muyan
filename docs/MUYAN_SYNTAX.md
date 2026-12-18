# 幕演原生指令语法规范（Muyan Syntax v1）

> 状态：方案定稿（2026-12-17，v0.34.3 之后）
> 适用范围：幕演 Markdown 文档（`.md`）的文档级与页面级指令。
> 目标：**Reveal 是后端执行引擎，幕演是前端语言；用户只学一套简洁语义指令，旧 Reveal / Marp / Slidev 写法作为兼容输入保留。**

## 1. 设计原则

1. **Markdown 优先，边写边演示**
   - Markdown 正文始终是普通 Markdown；指令只是文档头/页头的轻量 YAML。
   - 指令块可省略；不写指令的页面行为不变。
   - 指令块在送入 cmark 前整块置空行，保持编辑器行号、`data-sourcepos` 与滚动同步稳定。
   - 写一半的 `muyan` 块（YAML 暂不合法）只产生诊断并沿用上一份有效指令，不清空预览、不打断输入/IME、不抢焦点。
2. **只保留两个书写位置**
   - 文档级：文档开头 frontmatter 中的 `muyan:` 映射。
   - 页面级：每个 slide 最前面的 ` ```muyan ` 块。
   - 不再提供第三种 canonical 写法；旧三方言仅作为兼容输入。
3. **语义化命名**
   - 不暴露 Reveal 的 `data-*`、Marp 的下划线、Slidev 的槽位差异。
   - 同一语义在文档级和页面级尽量同名同值（如 `transition`、`background`、`visibility`）。
4. **严格原生、宽松兼容**
   - `muyan` 原生块：未知 key / 非法枚举 / 错误类型 = error。
   - 旧 Reveal / Marp / Slidev 写法：继续解析，问题降级为 warning。
5. **输出统一**
   - `muyan` → 统一模型 `DeckDirectives` / `SlideDirectives` → Reveal 配置/属性 + 幕演扩展层。
   - Reveal 4.3.1 不支持的由幕演扩展层实现（渐变、分屏背景、布局、代码 tabs、图标、全局层、autoScaling 等）。

## 2. 文档级语法

```yaml
---
muyan:
  version: 1
  theme: league
  size: "16:9"              # "16:9" / "4:3" / "9:16" / "1280x720" / { width, height }
  transition: slide         # none / fade / slide / zoom / convex / concave
  transitionSpeed: default
  backgroundTransition: none
  slideNumber: c/t          # true / false / c/t / c / t
  showSlideNumber: all
  autoSlide: 0
  loop: false
  rtl: false
  shuffle: false
  progress: true
  center: true
  navigationMode: default   # default / linear
  arrowMode: standard       # standard / split
  mouseWheel: false
  autoScaling: false
  codeTheme: monokai        # monokai / zenburn
  marpListFragments: auto   # auto（旧稿兼容）/ always / off
  globalLayers:
    top: "**ACME** · 内部资料"
    bottom: "{{page}} / {{total}}"
  defaults:
    transition: fade
  advanced: {}              # 原始 Reveal 配置透传（见 §5）
---
```

### 文档级字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `version` | Number | 语法版本，当前 `1`；未知版本给 error，省略按 `1` 处理 |
| `theme` | String | 主题（Reveal 内置主题或已注册主题 ID） |
| `size` | String / Object | 画幅；字符串 `16:9` 等由编译器换算为 Reveal `width/height`（建议加引号，如 `"4:3"`；未加引号的常见预设会尝试容错并给 warning） |
| `transition` | enum | 全局换页动画，仅 6 值：none/fade/slide/zoom/convex/concave |
| `transitionSpeed` | String | `default` / `fast` / `slow` |
| `backgroundTransition` | enum 6 值 | 全局背景切换 |
| `slideNumber` | Bool / String | 页码：`true` / `false` / `c/t` / `c` / `t` |
| `showSlideNumber` | String | Reveal 页码显示位置 |
| `autoSlide` / `loop` / `rtl` / `shuffle` / `progress` / `center` | Mixed | Reveal 演示行为 |
| `navigationMode` / `mouseWheel` | Mixed | Reveal 导航 |
| `arrowMode` | `standard` / `split` | 幕演扩展：方向键模式 |
| `autoScaling` | Bool | 幕演扩展：内容自动缩放 |
| `codeTheme` | `monokai` / `zenburn` | 幕演扩展：代码高亮主题 |
| `autoAnimate` | Bool | Reveal：全局自动动画开关 |
| `autoAnimateEasing` / `autoAnimateDuration` | String / Number | Reveal：全局自动动画缓动/时长（秒） |
| `autoAnimateUnmatched` | Bool | Reveal：未匹配元素是否淡入淡出 |
| `autoAnimateStyles` | List | Reveal：参与自动动画补间的 CSS 属性列表 |
| `margin` / `minScale` / `maxScale` | Number | Reveal：画布留白与缩放范围 |
| `width` / `height` | Int | Reveal：逻辑画布宽高（也可用 `size: "16:9"` 等预设） |
| `autoPlayMedia` / `preloadIframes` | Bool | Reveal：媒体自动播放与 iframe 预加载 |
| `parallaxBackground*` | String / Number | Reveal：视差背景整组配置 |
| `pdfMaxPagesPerSlide` / `pdfSeparateFragments` / `pdfPageHeightOffset` | Int / Bool / Int | Reveal：PDF 导出相关 |
| `marpListFragments` | `auto` / `always` / `off` | 控制旧式 `*` / `1)` 列表自动转 fragment 的兼容策略 |
| `globalLayers.top` / `bottom` | Markdown String | 全局顶部/底部层，支持 `{{page}}` / `{{total}}` |
| `defaults` | Object | 页面默认指令（见 §3 字段），优先级低于 Deck 显式字段、高于应用默认值 |
| `advanced` | Object | 原始 Reveal 配置透传区，见 §5 |

## 3. 页面级语法

页面开头使用 ` ```muyan ` 块（必须在标题/正文之前；前面可以有 HTML 备注注释）：

````markdown
```muyan
layout: two-cols
class:
  - lead
background:
  color: "#111827"
  image: ./assets/bg.jpg
  size: cover
  position: center
  repeat: no-repeat
  opacity: 0.85
  transition: zoom
color: "#f8fafc"
transition: zoom
visibility: uncounted
paginate: skip
autoScaling: true
list: normal
autoAnimate:
  enabled: true
  duration: 0.8
  easing: cubic-bezier(0.2, 0.8, 0.2, 1)
  unmatched: false
  id: group-a
  restart: false
layers:
  top: "本页顶部提示"
  bottom: "{{page}} / {{total}}"
notes: |
  本页演讲者备注。
```

# 这是普通 Markdown 正文
````

### 页面级字段

| 字段 | 类型 | 说明 |
|---|---|---|
| `layout` | String | 布局名，见 §4 |
| `class` | String / String[] | 样式类，追加合并（不覆盖兼容方言的 class） |
| `background` | String / Object | 简写可为颜色/图片路径；对象见 §3.1 |
| `color` | CSS color | 本页 section 文字颜色 |
| `transition` | enum 6 值 | 本页换页动画 |
| `visibility` | `normal` / `hidden` / `uncounted` | 可见性与页码计数 |
| `paginate` | `true` / `false` / `skip` | 本页是否显示 Reveal 页码；`skip` 仅本页隐藏 |
| `autoScaling` | Bool | 本页内容自动缩放 |
| `list` | `normal` / `steps` | 带 `muyan` 块的页面默认 `normal`；写 `steps` 才把本页 `*` / `1)` 列表转为 fragment |
| `autoAnimate` | Bool / Object | `true` 或对象：`enabled / duration / easing / unmatched / id / restart` |
| `layers.top` / `bottom` | Markdown String | 本页顶部/底部层，覆盖全局层 |
| `notes` | String | 原生演讲者备注；与 `<!-- 备注 -->` 合并，顺序：页首注释 → `muyan` notes → 正文注释 |

### 3.1 `background` 对象

```yaml
background:
  color: "#111827"
  image: ./assets/bg.jpg
  gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
  size: cover              # cover / contain / auto / 100% …
  position: center
  repeat: no-repeat
  transition: zoom
  opacity: 0.85
  video: ./assets/bg.mp4
  iframe: https://example.com
```

- 简写：
  - `background: "#111827"` → 颜色
  - `background: ./bg.jpg` / 图片 URL → 图片
- 冲突规则：
  - 同时写 `gradient` / `image` / `color` 时产生 **warning**
  - 确定性优先级：**gradient > image > color**
- `iframe` 背景仅展示，不承诺交互（Reveal 4.3.1 无交互背景 iframe 能力）。
- 视频支持本地相对路径或 URL；多个来源可在实现层扩展，v1 语法先保持单路径。

### 3.2 `autoAnimate` 对象

```yaml
autoAnimate:
  enabled: true
  duration: 0.8
  easing: "cubic-bezier(0.2, 0.8, 0.2, 1)"
  unmatched: false
  id: group-a
  restart: false
```

等价简写：`autoAnimate: true`。

## 4. 布局（`layout`）

当前支持的布局名：

```text
cover
center
two-cols
two-cols-header
image-right
image-left
quote
section
fact
statement
full
intro
end
big-points
iframe
iframe-left
iframe-right
```

- `layout: default` 等价于不设置布局（普通页面）。
- 未知 layout：`muyan` 块给 error，旧方言给 warning；渲染时作为普通页处理并保留 class 记录以便排查。
- `two-cols` / `two-cols-header` 只负责页面布局类；**显式分栏内容**用 `::: col` 块写，每一栏一个块，相邻的栏自动组成网格（2 栏、3 栏或更多均可）：

````markdown
## 双栏对比

::: col
**左栏**

- 要点一
- 要点二
:::

::: col
**右栏**

- 要点一
- 要点二
:::
````

- 每个 `::: col` ... `:::` 是一栏；第一行是 `::: col`，结束单独一行 `:::`
- 栏内可以直接写普通 Markdown（标题、列表、加粗、图片、代码块等）
- 两个相邻的 `::: col` 块生成两栏；三个生成三栏，自动等宽
- 通常搭配 `layout: two-cols` 或 `layout: two-cols-header`；不写 `layout` 时 `::: col` 也会形成网格
- 解析时会自动生成 `<div class="muyan-cols"><div class="muyan-col">…</div></div>` 结构并套用 CSS 网格
- 旧式 Slidev Vue 插槽（`#left` / `#right`）和 MDC 组件语法仍不在 v1 支持范围

## 5. 高级透传 `advanced`

不常用的 Reveal 原始配置（例如 `autoAnimateMatcher`、`autoAnimateStyles`、插件参数等）放在 `advanced`，避免污染主指令表：

```yaml
muyan:
  version: 1
  advanced:
    width: 1440
    height: 900
    autoAnimateDuration: 0.6
    autoAnimateEasing: ease-out
```

规则：
- 先合并 `muyan` 一等字段 → 再合并 `advanced` → 最后传给 Reveal。
- `advanced` 中未知/非法 Reveal key 给 warning（不阻断渲染）。
- 底层属性白名单外的 key 不做特殊保证，仍可能被 Reveal 忽略。

## 6. 内容级语法（保持现有标准写法）

以下不进入 `muyan` 指令块，继续使用 Markdown/HTML/Reveal 原生方式：

| 能力 | 写法 |
|---|---|
| Fragment | `<span class="fragment fade-up">文字</span>` |
| 同一步出现 | `data-fragment-index="1"` |
| Auto-Animate 元素 | `data-id="box"` |
| 代码块属性 | ` ```ts lineNumbers maxHeight=320 src=./a.ts group=api title=main.ts ` |
| 魔法行高亮 | ` ```ts {1-2|3}` |
| 行内图标 | `:check:` / `:rocket:` |
| 公式 | `$...$` / `$$...$$` |
| Mermaid | ` ```mermaid ` |
| 媒体 | `<video>/<audio>/<iframe>` |
| 备注 | `<!-- 备注 -->` 或 `muyan` 块 `notes:` |

## 7. 优先级

高 → 低：

```text
1. 页面 ```muyan 块
2. 页面 ```yaml 块（Slidev 兼容）
3. <!-- .slide: ... -->（Reveal 兼容）
4. Marp 单页指令 <!-- _key: ... -->
5. Marp 延续指令 <!-- key: ... -->
6. 文档 frontmatter `muyan:` 显式字段
7. 文档 `muyan.defaults`
8. 顶层 Reveal config / Marp 全局 directives / Slidev headmatter
9. 幕演内置默认配置 defaultConfigJSON
```

合并规则：
- `class`：去重追加
- 背景子字段：逐字段覆盖
- `background` 的 color/image/gradient 冲突：warning + `gradient > image > color`
- 布尔值：空值/`true`/`1`/`yes`/`on` → true；`false`/`0`/`no`/`off` → false；其他非法 → diagnostic
- 枚举非法值：丢弃并 warning/error（按方言严格度）

## 8. 兼容映射表

| 幕演 canonical | Reveal 兼容 | Marp 兼容 | Slidev 兼容 |
|---|---|---|---|
| `layout:` | `.slide layout=` | `_layout` | block `layout` |
| `class:` | `.slide class=` | `_class` | block `class` |
| `background: "#..."` | `data-background-color` | `_backgroundColor` | `background: #...` |
| `background.image` | `data-background-image` | `![bg]()` | `background: /img` |
| `background.gradient` | `data-background-gradient`（幕演扩展） | `backgroundGradient` | `backgroundGradient` |
| `color` | `data-color`（幕演扩展） | `_color` | block `color` |
| `transition` | `data-transition` | `_transition` | block `transition` |
| `visibility` | `data-visibility` | — | `hide: true` |
| `paginate` | `data-paginate` | `_paginate` | — |
| `autoScaling` | `data-auto-scaling` | `autoScaling` | block `autoScaling` |
| `autoAnimate` | `data-auto-animate*` | — | block `autoAnimate*` |
| `layers` | `globalTop/globalBottom`（幕演） | `header/footer` | `slideTop/slideBottom` |

旧写法继续读取，但 UI 默认只插入 canonical `muyan` 写法。

## 9. 诊断与失败语义

- `DirectiveDiagnostic(severity, source, key, slideIndex, line, message, suggestion)`
- `muyan` 原生块：
  - 未知 key → error
  - 非法枚举 / 类型错误 → error
  - 背景冲突 → warning
- 旧方言：未知 key → warning，保留兼容行为
- 正在编辑的 `muyan` 块解析失败时：**不应用半成品指令**，沿用上次成功编译结果，仅更新诊断标记；预览保持稳定。

## 10. 明确不做 / 不承诺

- Slidev 完整 MDC 语法、Vue 插槽运行时
- Slidev `dragPos` 拖拽编辑（已确认不做）
- 录制 + 摄像头小窗（已确认不做）
- 交互式背景 iframe（Reveal 4.3.1 不支持）
- 依赖网络的 CDN 资源 / 在线字体

## 11. 完整示例

````markdown
---
muyan:
  version: 1
  theme: league
  size: "16:9"
  transition: concave
  slideNumber: c/t
  arrowMode: standard
  globalLayers:
    top: "**幕演 Muyan** · 内部演示"
    bottom: "{{page}} / {{total}}"
  defaults:
    transition: fade
---

```muyan
layout: cover
background:
  gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
autoAnimate: false
notes: |
  开场白：先说结论，再展开。
```

# 幕演 Muyan

纯 Swift + Reveal.js，Markdown 边写边演示。

---

```muyan
layout: image-right
background:
  image: ./assets/screenshot.png
  size: cover
transition: zoom
visibility: uncounted
list: steps
```

## 核心能力

- 左边 Markdown 编辑，右边实时预览
- 一键进入演讲者模式
- 自动生成 HUD / 观众窗 / 手机遥控
````
