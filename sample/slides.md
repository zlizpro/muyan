---
theme: black
transition: zoom
slideNumber: c/t
---

# SlideDeck

纯 Swift + Reveal.js，边写边播。

<!-- 备注：开场别念字，直接放下一页 -->

---

## 热更新

左边改 md，右边 300ms 后自动刷新。

- FSEvents 目录监听
- cmark-gfm 原生转 HTML
- `Reveal.slide(h, v)` 同步双窗

<!-- 备注：这页现场演示——在左边把 300ms 改成 500ms -->

---

## 代码高亮

```swift
print("hello SlideDeck")
```

```python
def f(x): return x * 2
```

---

## 公式

$$ E = mc^2 $$

$$ \int_0^\infty e^{-x^2} dx = \frac{\sqrt{\pi}}{2} $$

---

## 表格与删除线

| 里程碑 | 内容 | 工作量 |
|---|---|---|
| M1 | 分栏编辑 + 预览 | 5 天 |
| M2 | 双窗演示 | 3 天 |

~~旧方案~~ 新方案

---

## 演讲者模式

菜单「显示 → 演讲者窗」打开：当前页 + 备注 + 下一页 + 计时器。

<!-- 备注：按 O 看总览，按 F 全屏 -->
x
