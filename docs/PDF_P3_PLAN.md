# 幕演 · P3 开发计划与进度

> 日期：2026-12-15

## 本轮已完成

| # | 功能 | 说明 | 状态 |
|---|---|---|---|
| P3-1 | 大 PDF 按需渲染 + 位图缓存淘汰 | `muyan-pdf://` 自定义 scheme + Reveal `data-src` 懒加载 + 128MB/80 张 `NSCache` | ✅ |
| P3-2 | 手机遥控增强：口令保护 + 二维码 + 备注/计时同步 | 4 位口令 `?k=`、CoreImage 二维码弹窗、状态带 notes/elapsed/timerRunning、手机端显示备注与计时并可暂停/继续 | ✅ |
| P3-3 | 指针自定义编辑器（形状/颜色/大小/边框/阴影/实时预览） | 显示菜单 → 激光外观 ▸ 自定义外观…；`PointerSettingsWindowController` | ✅ 已完成 |
| P3-4 | 远程配对（6 位码/可信设备） | 当前为局域网 4 位口令；可选设备配对仍待做 | ⏳ 可选 |
| P3-5 | 远程实时推送（SSE）+ 指针配置导入导出 + PDF 缩略图/文本懒加载 | `/api/events` SSE、外观 JSON 导入导出、按需缩略图 | ✅ 已完成 |

## P3-1 大 PDF 按需渲染
- 新增 `Sources/Muyan/PDFSchemeHandler.swift`：注册 `muyan-pdf` 自定义 URL scheme
  - URL 形式：`muyan-pdf://page/<index>?file=<path>&w=<maxDim>`
  - 按请求渲染 `PDFPage.thumbnail`（长边由 `w` 指定，≤60 页 1600px / 61–150 页 1200px / >150 页 1000px）→ PNG
  - 全局 `NSCache` 上限 128MB / 80 张，超出自动淘汰旧页
- `PDFDeck` 不再把每页 PNG base64 内联进 deck HTML（payload 大幅减小），改为 `<img data-src="muyan-pdf://..." >`，由 Reveal 懒加载 + 缩略图仍保留 360px 本地图
- 所有 `PreviewWebView`（主预览/观众窗/下一页缩略图）初始化时注册该 scheme handler
- 验证：SD_SMOKE_PDFVIEW 3 页测试 PDF 正常显示：`imgs naturalWidth=1600 complete=true`、section/img 高度 645/613；非 PDF 无回归

## P3-2 手机遥控增强（口令 + 二维码 + 备注/计时）
- 口令：`startRemoteControl` 生成 4 位数字口令（或调用方传入），弹窗显示完整 URL `http://<LAN-IP>:8765/?k=<code>`；服务端校验 `?k=`，无/错口令返回 403（API JSON / HTML 页面）
- 二维码：CoreImage `CIQRCodeGenerator` 生成二维码作为 NSAlert accessoryView，手机扫码直达带口令的链接
- 状态同步：`/api/state` 增加 `notes`、`elapsed`、`timerRunning`
  - 手机页面显示当前页备注与计时（▶/⏸ mm:ss）
  - 新增 `/api/timer`（暂停/继续计时）与手机按钮「⏯ 计时」
- 验证（curl，口令 2468）：
  - 无口令 `/api/state`、`/` → 403
  - `?k=2468` state → `slide=1 total=3 notes="备注：手机同步测试" elapsed=1 timerRunning=true`
  - next → slide=2；timer → timerRunning=false；`/` 页面包含 `const K='2468'`

## P3-3 指针自定义编辑器
- 新增 `PointerSettingsWindowController.swift` + `PointerPreviewView`：
  - 形状：圆点 / 圆环 / 靶心 / 方形
  - 颜色、大小 8–80px、边框粗细 0–12px、边框颜色、阴影开关
  - 实时预览 + 所有改动即时应用到预览与观众窗（保存于 `muyan.pointerCustom` / `muyan.laserStyle=custom`）
  - 「恢复默认」恢复红色圆环 30px/4px；「完成」关闭面板
- 模板 JS `Muyan.setLaserStyle(style, custom)` 支持自定义形状内联样式（圆形/圆环/靶心/方形、边框、阴影）
- 入口：显示菜单 → 激光外观 ▸ 自定义外观…
- 验证（SD_SMOKE_POINTER）：自定义绿色 40px 方形 6px 白边阴影 → preview/audience 均 `40px×40px rgb(0,255,0) border 6px white radius 3px`；面板 `visible=true`

## P3-5 收尾优化
### 远程实时推送（SSE）
- `RemoteControlServer` 新增 `/api/events?k=`（text/event-stream），每 ~350ms 推送一次状态 JSON；手机页面用 `EventSource` 实时刷新（保留初始 poll 兜底）；无/错口令仍 403
- 验证：无口令 `/api/events` → 403；`/api/events?k=2468` 持续输出 `data: {...}` 状态行（notes/timer/slide 同步）

### 指针外观配置导入/导出
- 显示菜单 → 激光外观 ▸ 导出外观配置… / 导入外观配置…（JSON）
- 导入校验 shape/color/size/borderWidth/borderColor，自动 clamp 并设为 custom；若自定义面板打开则同步刷新
- 验证（SD_SMOKE_POINTERIO）：target/52px/7px 白边/阴影 → export=true → 切回 laser → import=true → style=custom 且字段一致

### PDF 懒加载优化
- `PDFDeck` 文本提取改为首次搜索时按需执行；导航缩略图改为 `pageImage(at:)` 按需渲染并缓存，不再在打开时遍历所有页面生成缩略图
- 大页位图继续由 `PDFSchemeHandler`（128MB/80 张 NSCache）按需提供

## 待选排期

1. 远程可信设备配对/自动重连（6 位码 + 持久信任）
2. 超大 PDF 缩略图后台生成、按页释放与分块
3. 远程遥控 UI 进一步适配手机横屏与多文档切换
