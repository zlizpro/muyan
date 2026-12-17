# 幕演 Muyan — AI 写作指南（AGENTS.md）

本文件供 AI 助手 / 自动化工具生成或修改幕演 Markdown 时使用。目标：**Markdown 一遍写一遍演示**，用户只写普通 Markdown + 一个轻量的 ` ```muyan ` 页首块；不要生成复杂配置、画布 JSON 或外部依赖。

## 1. 写作原则

1. 文档正文始终是普通 Markdown；`muyan` 块可省略。
2. 每个 slide 的 ` ```muyan ` 块必须是该页**第一个内容块**（前面只允许空行和 HTML 注释）。
3. 文档级配置放在文档开头 `---` frontmatter 的 `muyan:` 下，`version: 1`。
4. 只使用下方列出的 canonical key；不要发明 key。
5. 需要动画 / 布局 / 背景 / 备注时优先用 `muyan` 块；元素级能力（fragment、代码 fence 属性、图标、Mermaid、公式）保持 Markdown/HTML 原生写法。
6. 不写没必要的配置：普通页不写 `muyan` 块；默认值不要重复写。

## 2. 文档级模板

```yaml
---
muyan:
  version: 1
  theme: league
  size: "16:9"
  transition: slide
  slideNumber: c/t
  globalLayers:
    top: "**标题**"
    bottom: "{{page}} / {{total}}"
  defaults:
    transition: fade
---
```

允许的 deck key：

- `version` (必须 1)
- `theme`
- `size`：`"16:9"` / `"4:3"` / `"9:16"` / `"1280x720"` / `[w,h]` / `{width,height}`（**务必加引号**）
- `transition` / `transitionSpeed` / `backgroundTransition`
- `slideNumber`：`true` / `false` / `c` / `c/t` / `t` / `h/v` / `h/v c/t`
- `showSlideNumber`：`all` / `speaker` / `print`
- `autoSlide`（毫秒数字）
- `loop` / `rtl` / `shuffle` / `progress` / `center` / `mouseWheel`（布尔）
- `navigationMode`：`default` / `linear` / `grid`
- `arrowMode`：`standard` / `split`
- `autoScaling`（布尔）
- `codeTheme`：`monokai` / `zenburn`
- `marpListFragments`：`auto` / `always` / `off`（旧稿列表兼容策略）
- `globalLayers.top` / `globalLayers.bottom`
- `defaults`（页面默认字段）
- `advanced`（原始 Reveal 配置透传，尽量避免）

## 3. 页面级模板

````markdown
```muyan
layout: two-cols
class: lead
background:
  gradient: "linear-gradient(135deg, #0f172a, #1e3a8a)"
transition: zoom
visibility: uncounted
paginate: skip
list: steps
autoAnimate:
  enabled: true
  duration: 0.8
  easing: linear
layers:
  top: "本页顶部"
notes: |
  演讲者备注
```

# 标题

正文……
````

允许的 slide key：

| key | 值 |
|---|---|
| `layout` | `default` `cover` `center` `two-cols` `two-cols-header` `image-right` `image-left` `quote` `section` `fact` `statement` `full` `intro` `end` `big-points` `iframe` `iframe-left` `iframe-right` |
| `class` | 字符串或字符串数组（追加） |
| `background` | 颜色/图片简写，或嵌套对象（下表） |
| `color` | CSS 颜色 |
| `transition` | `none` `fade` `slide` `zoom` `convex` `concave` |
| `visibility` | `normal` `hidden` `uncounted` |
| `paginate` | `true` `false` `skip` |
| `autoScaling` | `true` / `false` |
| `list` | `normal`（默认）/ `steps` |
| `autoAnimate` | 布尔或嵌套对象 |
| `layers.top` / `layers.bottom` | Markdown 字符串 |
| `notes` | 字符串 |

`background` 对象字段：`color` `image` `gradient` `size` `position` `repeat` `opacity` `video` `iframe` `transition`

`autoAnimate` 对象字段：`enabled` `duration` `easing` `unmatched` `id` `restart`

## 4. 常见映射

- 渐变背景 → `background.gradient: "linear-gradient(...)"`
- 背景图 → `background.image: ./assets/x.jpg` + `background.size: cover`
- 隐藏页 → `visibility: hidden`
- 不计入总页数 → `visibility: uncounted`
- 本页不显示页码 → `paginate: skip`
- 列表逐条出现 → 该页 `list: steps`（用 `*` 或 `1)` 列表）
- 左右两栏 → `layout: two-cols`
- 自动补间元素 → 相邻两页都写 `autoAnimate: true`，元素加 `data-id="xxx"`
- 备注 → `notes: "..."` 或 `<!-- 备注 -->`
- 全局顶/底文字 → `globalLayers.top` / `globalLayers.bottom`

## 5. 禁止 / 避免

- 不要生成 Slidev MDC/Vue 组件、`dragPos`、twoslash、录制/摄像头。
- 不要用 CDN 资源；图片/视频用文档相对路径（`./assets/...`）。
- 不要写 `size: 4:3` 不加引号（YAML 会变成 60 进制数字 243；虽然后端会容错并 warning，但请写 `"4:3"`）。
- 不要在同一背景里同时写 `color` + `image` + `gradient`（会 warning；优先级 `gradient > image > color`）。
- 不要在 `muyan` 块内写未列出的 key（会 error）。
- 不要用多行块把正文包起来；`muyan` 块必须短，正文留在块外。

## 6. 自检清单

- [ ] `muyan:` 在文档最顶部 frontmatter，且有 `version: 1`
- [ ] 每个 `muyan` 块在页首、闭合完整、YAML 合法
- [ ] `size` 等带冒号的值加引号
- [ ] 所有 key/枚举合法
- [ ] `*` / `1)` 列表要分步的页写了 `list: steps`
- [ ] 没有 `.slide`/Marp/Slidev 旧写法与 `muyan` 混出意外优先级（需要旧写法时保持原样即可）
- [ ] 预览/导出无 Preflight error

## 7. 参考

- `docs/MUYAN_SYNTAX.md` — 完整语法规范
- `docs/DIRECTIVES.md` — 旧写法兼容总表
- `docs/COMPATIBILITY_MATRIX.md` — 兼容边界
- `docs/MIGRATION_TO_MUYAN.md` — 旧稿迁移
