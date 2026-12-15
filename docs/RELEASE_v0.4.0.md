# 幕演 Muyan v0.4.0

**纯 Swift 的 macOS 本地优先 Markdown 演示 App** —— 内置编辑器、Reveal.js 实时预览、集成演讲者界面与可交互观众窗；零 Node、零浏览器、资源内嵌、完全离线可用。

**下载**：`Muyan-0.4.0-arm64.dmg`（4.1 MB · macOS 14+ · Apple Silicon arm64）

---

## 这一版有什么

### 写作与实时预览
- 内置 Markdown 编辑器：行号 + 语法高亮 + 光标跟随预览 + 自动保存 + 外部修改冲突提示
- 大纲侧栏、演示库搜索（⌘⇧F）、新建面板模板/主题/动画实时预览
- 斜杠命令 `/`、表格 Tab 导航与格式化、代码围栏自动收尾、打字机模式
- 右键选中文字 → 设为逐条出现（10 种 fragment 效果）

### Reveal.js 4.3.1 演示能力（全部本地内嵌）
- 11 套主题、6 种换页动画，支持导入自定义 CSS 主题
- Fragment 逐条出现 + 9 种动效（淡入上移/下移、左右滑入、放大进入、放大强调、删除线、红色高亮、先显后隐）
- **Auto-Animate** 跨页元素平滑变形（`data-auto-animate`，支持无值布尔属性）
- **垂直子页** `--` 二维导航，与 HUD/大纲/观众窗/导出扁平页序同步
- 代码逐行高亮 `data-line-numbers="1-2|3|4"`
- KaTeX 公式、Mermaid 流程图、highlight.js 代码高亮
- 单页样式：过渡、背景色/图/视频/iframe、背景切换动画、自动翻页 `data-autoslide`
- 整份自动轮播 `autoSlide`
- Reveal Search 搜索插件（⌃⇧F）
- 总览模式（O）、Zoom 插件（Alt+点击）
- PNG 逐页图片导出、PDF 整份导出（含垂直子页）

### 集成演讲者界面（唯一演讲界面）
- 编辑器窗口内完成演讲控制：左提纲 + Markdown、中预览、右 HUD
- HUD 工具栏四等分大按钮：**总览 / 画笔 / 激光 / 黑屏**（图标+文字+开启态高亮）
- 页码、计时（暂停/重置/目标时长超时变红）、可编辑备注、下一页缩略图、上一页/下一页/结束演讲
- **观众窗黑屏（B）**：仅观众窗变黑；本机预览/HUD 保持可见；黑屏期间锁定翻页、键盘、画笔、激光，恢复后回到原页
- **激光笔（L）**：渐隐拖尾，同步观众窗
- **画笔批注（P）**：7 色 × 3 档粗细、按笔画记忆、Z 撤销、清除；观众窗实时镜像
- 演讲中点击预览画面推进片段/翻页

### 观众窗
- 单屏：右上角 16:9 浮窗；多屏：外接屏无边框全屏，支持显示器热插拔与按桌面/显示器移动
- **可直接操作**：左键/触屏点按下一页、右键上一页、键盘方向键/空格/PageUp/PageDown/Home/End；操作回传主演讲界面，所有窗口同步
- 支持独立桌面归属、全屏/窗口切换、悬停退出控件

### 其他
- 简体中文 / English 双语界面（跟随系统，可覆盖）
- 浅色/深色外观、编辑器字号/行高设置
- FSEvents 目录监听、自动保存、冲突提示横幅

---

## 技术栈

- **语言与构建**：Swift 6 / SwiftPM，macOS 14+，Apple Silicon arm64
- **界面**：AppKit（NSWindow / NSTextView / NSToolbar）+ WKWebView
- **幻灯片运行时**：Reveal.js 4.3.1（vendored 内嵌；highlight / math / notes / zoom / search 插件）
- **Markdown**：cmark-gfm（swift-cmark-gfm）+ Yams YAML frontmatter
- **公式/图表**：KaTeX 0.16.11、Mermaid 10.9.1、highlight.js
- **系统集成**：FSEvents C shim；SkyLight 私有 API（桌面/显示器移动，dlsym 降级）
- **分发**：SwiftPM release 二进制 + 手工 .app bundle + ad-hoc codesign + DMG（hdiutil UDZO）
- **测试**：18 项单元测试 + 内置探针回归（片段同步、垂直页、黑屏逻辑、批注、观众窗双向控制、导出等）

## 安装方法

1. 下载本页附件 `Muyan-0.4.0-arm64.dmg`
2. 双击打开 DMG，把 **Muyan.app** 拖入 **Applications**
3. 首次启动若被 Gatekeeper 拦截：在「应用程序」中右键 **Muyan.app → 打开**；或执行：

```bash
xattr -dr com.apple.quarantine /Applications/Muyan.app
```

> 本版本为 ad-hoc 签名、未做 Apple 公证，需首次手动确认打开。

## 从源码打包

```bash
swift test                      # 单元测试
bash Scripts/build_app.sh       # release 编译 + .app + ad-hoc 签名 + 安装到 /Applications
bash Scripts/make_dmg.sh        # 生成并校验 build/Muyan-0.4.0-arm64.dmg
```

## 校验和

```
SHA-256  beff642da321f8fc4a727e1ec59238a86c22f97aab5b5c23174a87d2b7ca0947  Muyan-0.4.0-arm64.dmg
```

## License

- 项目代码采用 **MIT License**（Copyright © 2026 zlizpro），见仓库 `LICENSE`
- 内嵌第三方组件遵循各自许可证（Reveal.js / KaTeX / Mermaid MIT、highlight.js BSD-3-Clause、cmark-gfm BSD-2-Clause、Yams MIT），见 `THIRD_PARTY_NOTICES.md`

## 已知限制

- 仅支持 macOS 14+ / Apple Silicon（arm64）
- 不做多设备遥控（Multiplex）；背景 iframe 需自行联网
