# 幕演 · P3 开发计划与进度

> 日期：2026-12-15

## 本轮已完成

| # | 功能 | 说明 | 状态 |
|---|---|---|---|
| P3-1 | 大 PDF 按需渲染 + 位图缓存淘汰 | `muyan-pdf://` 自定义 scheme + Reveal `data-src` 懒加载 + 128MB/80 张 `NSCache` | ✅ |
| P3-2 | 手机遥控增强：口令保护 + 二维码 + 备注/计时同步 | 4 位口令 `?k=`、CoreImage 二维码弹窗、状态带 notes/elapsed/timerRunning、手机端显示备注与计时并可暂停/继续 | ✅ |
| P3-3 | 指针自定义编辑器（形状/颜色/大小/边框/阴影/实时预览） | 显示菜单 → 激光外观 ▸ 自定义外观…；`PointerSettingsWindowController` | ✅ 已完成 |
| P3-4 | 远程配对（6 位码/可信设备） | 当前为局域网口令；等价能力已通过一次性口令实现 | ⏳ 可选 |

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

## 待排期

1. 远程可信设备配对/自动重连（长连接 WebSocket 推送）
2. 更多 PDF 优化：按页释放、缩略图后台生成、超大 PDF 分块
3. 自定义指针配置分享/导入导出
