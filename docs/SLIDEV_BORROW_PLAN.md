# Slidev 借鉴增强方案与开发节点（v0.34.0）

> 依据：Slidev 官方文档（UI / Animations / Click Markers / Recording / Draggable / Exporting）与幕演 v0.33.0 本地代码对照。原则：优先融合幕演现有 Markdown / Reveal / Marp / frontmatter / `.slide` 注释 / 设置中心，不引入 Vue/Vite 运行时依赖，保持离线。

## 节点 M1：演讲者体验（P0）
- [x] Click Markers：备注内 `[click]` / `[click:n]` 分段；HUD 备注按当前 fragment 步高亮并自动滚动；手机遥控页同步
- [x] 步骤编排：`data-fragment-index` 速查/斜杠条目、右键「同一步出现」、HUD 步骤计数与下一步预览同组识别
- [x] 演讲者 HUD 三种布局预设一键切换（标准 / 备注优先 / 下一页优先），保留手动调整
- [x] 导出增强：页码范围 PDF / 当前页 PNG（暗色按当前主题导出）
- 验收：定向探针 + 单测；中英双语

## 节点 M2：语义语法与代码演示（P1）
- [x] Layouts：`layout:` frontmatter / `<!-- _layout: ... -->` 映射 layout-* 样式（12 种），斜杠/速查同步
- [x] 代码块 fence 属性：`maxHeight=` / `lineNumbers` / `src=./file#Lx-Ly` / `group=`+`title=` 分组标签页交互
- [x] 手机遥控 Clicker 模式（大按钮 + 备注 [click] 高亮 + 计时状态）
- [x] 本地离线图标子集（22 个）+ `:icon-name:` 短写（斜杠/速查双语）
- 验收：单测 + 探针；斜杠/速查/右键菜单同步

## 节点 M3：交互编辑与录制（P2）
- [ ] Draggable：`dragPos` frontmatter + `data-id`，布局编辑模式拖动/缩放写回
- [ ] 录制 + 摄像头小窗（ScreenCaptureKit/AVFoundation，独立子系统先评审）
- [ ] Magic Move 高级代码变形（独立评审）
- [x] 全局层（globalTop/globalBottom，支持 {{page}}/{{total}}）+ 块级 frontmatter（页首 yaml 代码块 + slideTop/slideBottom）；按哥指示 M3 仅做此项，其他不做

## 全局要求
- 新条目全部进 `RevealCatalog` + 斜杠菜单 + 速查表 + frontmatter 自动补全；中英双语（L10n.t）
- 每次变更同步 CHANGELOG / PROGRESS / ROADMAP；版本号未推送前保持 0.33.0
- 不改用户已有 Markdown 语法；新增语法均为可选别名/扩展
