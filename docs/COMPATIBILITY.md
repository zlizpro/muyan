# 幕演兼容层说明（Reveal / Marp / Slidev）

> 状态：只读兼容层。默认 UI（斜杠、普通补全、速查插入）只推荐 `muyan` 原生语法；旧写法能继续解析和渲染，但不再提供插入入口。

## 兼容输入（保留解析）

- Reveal：`.slide: data-*` 注释、顶层 frontmatter Reveal config、`advanced` 原始配置透传
- Marp：`marp: true`、`headingDivider`、`<!-- _key: value -->` / `<!-- key: value -->`、`![bg]` / 左右分屏 / 多图背景、`<!-- fit -->`、scoped style、`*` / `1)` 分步列表
- Slidev：页面顶部 ```yaml 块 frontmatter、`hide: true`、代码 fence 属性（`maxHeight` / `lineNumbers` / `src` / `group` / `title`）、魔法行高亮 `{1-2|3}`、备注 `[click]` / `[click:n]`

## 默认隐藏 / 不再插入

- frontmatter 补全不再出现 `marp:` / `header:` / `footer:` / `headingDivider:` / `math:` / `style:`
- 斜杠菜单不再出现「兼容语法（旧写法）」子菜单
- 速查表「兼容语法（Marp）」仅只读参考，插入按钮禁用；已删除冗余的手写 flex 分栏和 raw `<pre><code data-line-numbers>` 示例（改用 `:::` 分栏和代码 fence `lineNumbers`）
- 旧写法遇到未知 key 只给 warning，不阻断渲染；`muyan` 原生块仍然严格 error

## 优先级

`muyan` 块 > Slidev ```yaml 块 > `<!-- .slide: ... -->` > Marp 单页/延续指令 > 文档 frontmatter `muyan:` > `muyan.defaults` > 顶层 Reveal/Marp/Slidev 配置 > 内置默认。

## 代码位置

兼容解析层已与主流程隔离到 `Sources/Muyan/Compat/`：

- `MarpCompat.swift`：Marp 指令注释/延续、headingDivider、主题/过渡常量、fit 标题、分步列表、`![bg]` 背景解析与渲染
- `SlidevCompat.swift`：Slidev 块级 frontmatter 提取
- `RevealLegacyCompat.swift`：`<!-- .slide: ... -->` 属性解析

这三层只读、冻结：新功能只进 `muyan` 原生模型；普通补全/斜杠不再插入旧写法，速查兼容分类只读。

## 明确不承诺

- Slidev 完整 MDC / Vue 组件 / 插槽 / `dragPos`
- Marp 完整引擎、主题和插件生态
