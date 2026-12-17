# 迁移指南：旧写法 → 幕演原生 `muyan` 语法

> 旧 Reveal / Marp / Slidev 写法继续兼容，不强制迁移。本文用于想把旧稿整理成 canonical `muyan` 写法的场景；逐项对照即可，语义不变。
> 完整语法见 `docs/MUYAN_SYNTAX.md`，兼容边界见 `docs/COMPATIBILITY_MATRIX.md`。

## 1. 文档级配置

### 旧 Reveal frontmatter
```yaml
---
theme: gaia
width: 1024
height: 768
transition: zoom
slideNumber: c/t
---
```

### 新 `muyan:` frontmatter
```yaml
---
muyan:
  version: 1
  theme: gaia
  size: "4:3"        # 或 { width: 1024, height: 768 }
  transition: zoom
  slideNumber: c/t
---
```

说明：
- `width/height` 在 Muyan 里可换成 `size: "4:3"` 预设
- 顶层旧 frontmatter 仍可保留（兼容），`muyan` 显式字段优先
- 原 `paginate: true` 在顶层时等价于 `slideNumber: c/t`（Marp 兼容）

## 2. 页面级属性

### Reveal `.slide`
```markdown
<!-- .slide: data-transition="zoom", class="lead", data-background="#111827" -->
# 标题
```

### Marp 指令
```markdown
<!-- _layout: two-cols -->
<!-- _transition: zoom -->
<!-- _backgroundColor: #111827 -->
<!-- _paginate: false -->
# 标题
```

### Slidev 块 yaml
```markdown
```yaml
layout: two-cols
transition: zoom
background: "#111827"
```
# 标题
```

### Muyan 块（推荐）
```markdown
```muyan
layout: two-cols
transition: zoom
background: "#111827"
paginate: skip
```
# 标题
```

对应关系：
| 语义 | 旧写法 | Muyan |
|---|---|---|
| 布局 | `data-layout` / `_layout` / block `layout` | `layout` |
| 切页效果 | `data-transition` / `_transition` | `transition` |
| 背景色 | `data-background` / `_backgroundColor` | `background: "#..."` |
| 背景图 | `data-background-image` / `![bg]` | `background.image` |
| 渐变 | `data-background-gradient` / `backgroundGradient` | `background.gradient` |
| 隐藏页 | `data-visibility="hidden"` / `hide: true` | `visibility: hidden` |
| 不计页码 | `data-visibility="uncounted"` | `visibility: uncounted` |
| 隐藏本页页码 | `data-paginate="false"` / `_paginate: false` | `paginate: skip` |
| 自动缩放 | `data-auto-scaling` | `autoScaling` |
| 演讲备注 | `<!-- 备注 -->` | `notes: "..."` 或保留注释 |

## 3. 嵌套背景示例

```markdown
```muyan
layout: image-right
background:
  image: ./assets/bg.jpg
  size: cover
  position: center
  opacity: 0.85
  transition: zoom
```
```

注意：
- 背景同时写 `color` + `image` + `gradient` 会给 warning，生效顺序固定为 `gradient > image > color`；建议只留需要的
- `background.iframe` 仅展示不交互

## 4. Auto-Animate

### 旧写法
```markdown
<!-- .slide: data-auto-animate -->
<!-- .slide: data-auto-animate-duration="0.8" -->
```

### Muyan
```muyan
autoAnimate:
  enabled: true
  duration: 0.8
  easing: "cubic-bezier(0.2, 0.8, 0.2, 1)"
  unmatched: false
  id: group-a
  restart: false
```

元素层仍用 Reveal 原生：
```html
<div data-id="box">...</div>
```

## 5. 列表分步

### 旧 Marp 写法
```markdown
* 第一条
* 第二条
```
（没有 `muyan` 块时保持旧行为，自动变成分步 fragment）

### Muyan 页面
```markdown
```muyan
list: steps
```

* 第一条
* 第二条
```
- 含 `muyan` 块的页面默认 `list: normal`，不会偷偷把 `*` 列表变成逐条出现
- 要分步就显式写 `list: steps`

## 6. 全局层

### 旧写法
```yaml
---
globalTop: "**ACME**"
globalBottom: "{{page}} / {{total}}"
---
```

### Muyan
```yaml
---
muyan:
  version: 1
  globalLayers:
    top: "**ACME**"
    bottom: "{{page}} / {{total}}"
---
```
页面级覆盖：
```markdown
```muyan
layers:
  top: "本页顶部"
```
```

## 7. 代码 / 元素级不用改

以下能力不属于 `muyan` 指令块，继续使用原有写法：
- fragment：`<span class="fragment fade-up">…</span>`
- Auto-Animate 元素：`data-id="box"`
- 代码块属性：```` ```ts lineNumbers maxHeight=320 src=./a.ts group=api title=main.ts ````
- 魔法行高亮：```` ```ts {1-2|3} ````
- 图标：`:check:`
- 公式 / Mermaid / HTML 媒体

## 8. 迁移自检清单

1. `muyan` 块是否是每个 slide 的第一个内容块（前面只允许空行/HTML 注释）？
2. 顶层 frontmatter 是否只有一份 `muyan:`，且 `version: 1`？
3. 枚举值是否合法（`transition` 6 值、`visibility` 3 值、`paginate` true/false/skip）？
4. `background` 是否误同时写 `color/image/gradient`？
5. 原自动分步的 `*` 列表：是否补了 `list: steps`？
6. 跑一次 Preflight，确认没有 `[muyan]` error。

## 9. 当前不迁移 / 不承诺

- Slidev MDC、Vue 插槽、twoslash：保留原稿不受影响，但幕演不完整执行
- Slidev `dragPos`、录制 + 摄像头：不做
- Marp 自定义主题 CSS、复杂 scoped CSS：仍为兼容子集
- `math: mathjax`：统一走 KaTeX，不执行 MathJax
