---
theme: white
transition: slide
---

# Mermaid 图表

本地渲染，无网络。
——-
## 流程图

```mermaid
graph TD
  A[Markdown] --> B{cmark-gfm}
  B --> C[HTML]
  C --> D[Reveal]
  D --> E[WKWebView]
```

## 时序图

```mermaid
sequenceDiagram
  Editor->>Preview: 300ms debounce
  Preview->>Editor: slidechanged
```
