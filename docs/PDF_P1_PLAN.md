# 幕演 PDF 演示 · P1 开发计划与进度

> 参考：SlidePilot（GPL-3.0，仅借鉴产品交互，不复制代码）  
> 日期：2026-12-15

## P1 目标（对照 SlidePilot）

| # | 功能 | SlidePilot 对应 | 状态 |
|---|---|---|---|
| P1-1 | PDF 每页备注（HUD 可编辑，旁车 `<pdf>.muyan-notes.json` 自动保存/读取；PDF 重载保留） | NOTES | ✅ 已完成 |
| P1-2 | PDF 书签大纲 + 页面跳转菜单（HUD 页码旁 ▾；书签层级 + 全部页面） | LAY-06 / LAY-12 | ✅ 已完成 |
| P1-3 | PDF 变化自动重载并保留当前页 | DOC-08 | ✅ 已完成（P0 打磨） |
| P1-4 | 页面缩略图导航侧栏（点击跳页/当前页高亮） | LAY-06 / LAY-11 | ⏳ 下一步（当前可用 Reveal 总览 O 查看页面缩略图网格） |
| P1-5 | 导出带笔迹 PDF（PDFAnnotation 叠加，保留原 PDF 矢量） | DRAW-10 | ⏳ 下一步（需先统一 PDF 页坐标映射） |
| P1-6 | PDF 全文搜索（PDFSelection） | LAY-06 | ⏳ P2 |

## 本轮已完成内容

### P1-1 PDF 备注 sidecar
- `PDFDeck` 增加 `notesByPage`，`deck` 改为按需构建（Slides 的 notes 注入备注文本，不重渲染页面位图）
- 旁车文件：`<pdf>.muyan-notes.json`（`{"1": "..."}` 形式；空则删除）
- `AppModel.applyNote` 在 PDF 模式下写入 `PDFDeck.notesByPage` + 保存旁车，不触碰 PDF
- 打开 PDF 自动读取旁车备注；PDF 自动重载时保留备注
- HUD 备注框在 PDF 模式恢复可编辑（不再禁用）

### P1-2 PDF 书签 / 页面跳转
- `PDFDeck` 递归读取 `PDFOutline` → `outlineEntries`（标题、页码、层级）
- `AppModel.pdfJumpMenuItems()`：书签条目（按层级缩进） + 分隔线 + 全部页面
- HUD 页码旁新增 `▾` 按钮：点击弹出跳转菜单，选择即跳页（PPT/演讲模式均可）；无书签的 Markdown 文档自动隐藏
- 跳转走主预览 `Reveal.slide(index)`，观众窗/HUD 自动同步

## 验证（SD_SMOKE_PDFP1）

```
P1_OPEN        : outline=2 menu=7（4 页 + 2 书签 + 分隔）
P1_HUD         : notesEditable=true pageJumpVisible=true
P1_NOTES       : fileExists=true deckNotes=["这是第二页备注"] hudNotes=[这是第二页备注]
P1_JUMP        : h=3（跳至第 4 页）
P1_REOPEN_NOTES: ["这是第二页备注"]（重新打开 PDF 备注恢复）
```

## 下一步（按优先级）

1. **P1-4 PDF 页缩略图侧栏**：编辑/演讲模式可选显示；点击跳页、当前页高亮；由 `PDFDeck` 生成低分辨率缩略图
2. **P1-5 导出带笔迹 PDF**：先统一「画笔坐标 → PDF 页面坐标」映射（考虑页面在 16:9 舞台中的 letterbox 区域），用 `PDFAnnotation` 写入副本，保留原 PDF 矢量
3. **P2**：PDF 全文搜索（PDFSelection）、白屏 W、redo、独立白画布、跨页淡入
