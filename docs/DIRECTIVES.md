# 幕演指令兼容参考（Legacy Compatibility）

> 状态：旧方言兼容写法参考，**不再作为推荐语法**。新 canonical 语法见 `docs/MUYAN_SYNTAX.md`，兼容边界见 `docs/COMPATIBILITY_MATRIX.md`。
> 原则：以 Reveal 为唯一底层模型；下方旧 Reveal / Marp / Slidev 写法只读兼容，菜单/补全/速查默认只生成 `muyan` 原生写法。
> 统一改造路线与技术要求见 `docs/DIRECTIVES_UNIFICATION_PLAN.md`。

## 1. 文档 frontmatter（全局）
```yaml
---
theme: default
width: 1280
height: 720
transition: fade            # none/fade/slide/zoom/convex/concave
backgroundTransition: zoom  # none/fade/slide/zoom/convex/concave
slideNumber: c/t
globalTop: "**公司名** · 内部资料"
globalBottom: "{{page}} / {{total}}"
# globalLayers: { top: "...", bottom: "..." } 也可
---
```

## 2. 幻灯片级（旧 YAML 块兼容示例；新稿请用 muyan 块）
```markdown
```yaml
layout: two-cols
class: lead
background: "#111827"       # 或 backgroundColor
backgroundImage: ./bg.png
backgroundSize: cover
backgroundPosition: center
backgroundRepeat: no-repeat
backgroundTransition: zoom
transition: slide
visibility: uncounted       # hidden / uncounted
autoScaling: true
autoAnimate: true
autoAnimateDuration: 0.8
autoAnimateEasing: "cubic-bezier(0.2,0.8,0.2,1)"
autoAnimateUnmatched: "false"
autoAnimateId: group-a
autoAnimateRestart: true
slideTop: "本页顶部"
slideBottom: "本页底部"
```
```

## 3. 元素级（Reveal 原生）
```html
<span class="fragment fade-up" data-fragment-index="1">同一步出现</span>
<span class="fragment zoom-in">放大进入</span>
<div data-id="box">Auto-Animate 元素</div>
```
- 19 种 fragment 效果：fade-up/down/right/left、zoom-in、grow、shrink、strike、highlight-red/blue/green、highlight-current-*、fade-out、semi-fade-out、fade-in-then-out、fade-in-then-semi-out、current-visible
- 备注步骤标记：`[click]` / `[click:n]`

## 4. 代码块与行内
````markdown
```ts maxHeight=320 lineNumbers src=./demo.ts#L10-L20 group=api title=main.ts
```
````
- `maxHeight=` 限制高度滚动
- `lineNumbers` / `lineNumbers=1-2|3`
- `src=` 仅限文档目录内相对路径
- `group=` + `title=` 合并为标签页
- 行内图标：`:check:` / `:rocket:`（23 个离线图标）

## 5. 布局
`layout:` 值：cover / center / two-cols / image-right / image-left / quote / section / fact / statement / full / intro / end / big-points / two-cols-header / iframe / iframe-left / iframe-right

## 6. 兼容写法（保留，不主推）
| 能力 | 推荐 | 兼容 |
|---|---|---|
| 页面属性 | 块级 YAML | `<!-- .slide: data-* -->` |
| 布局/类 | `layout:` | `<!-- _class: lead -->`、`columns`、`img-side` |
| 背景 | `background` / `backgroundImage` | `<!-- _backgroundColor -->`、`![bg]()` |
| 换页 | `transition` | `<!-- _transition -->`、`data-transition` |
| 层 | `globalTop/globalBottom` | Marp `header:/footer:` |
| 代码行号 | fence `lineNumbers` | raw `<pre><code data-line-numbers>` |
| 分步列表 | Reveal fragment | Marp `*` / `1)` fragment list |
| 兼容分组 | — | 速查表「兼容语法（只读）」分类；`legacy: true` |

## 7. 命名规范
- 文档/幻灯片 YAML：camelCase 语义键
- 元素 HTML：Reveal 原生 `data-*`
- 代码 fence 属性：camelCase 短键
- 行内短写：`:icon-name:`
- transition/backgroundTransition 只允许 6 值：none/fade/slide/zoom/convex/concave（非法值忽略）
