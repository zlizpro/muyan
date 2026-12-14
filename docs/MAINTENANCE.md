# 维护规则

本项目的文档是**活文档**。每完成一项功能、修复或决策变更，**在同一提交内**更新下列文件：

| 文件 | 必须更新的内容 |
|---|---|
| `docs/PROGRESS.md` | 功能矩阵对应行状态（✅/🟡/⬜）+ 指标（单测数、行数、日期） |
| `docs/CHANGELOG.md` | 顶部当日条目：做了什么 + 如何验证 |
| `docs/ROADMAP.md` | 对应条目勾选 `[x]`；新增事项补进合适梯队 |
| `docs/ARCHITECTURE.md` | 仅当模块职责/数据流/固定决策变化时更新 |
| `README.md` | 仅当用户可见能力/快捷键变化时更新 |

## 检查清单（提交前）

- [ ] `swift build -c release` 通过
- [ ] `swift test` 全绿
- [ ] 真机冒烟（SD_SMOKE / SD_SMOKE_SETTINGS 等探针 或 人工操作）
- [ ] 上述文档同步
- [ ] 若安装包有变化：`bash Scripts/build_app.sh` 并确认 `~/Applications/Muyan.app` 更新

## 提交信息约定

- `feat:` 新功能 · `fix:` 修复 · `docs:` 文档 · `chore:` 杂务 · `refactor:` 重构
- 正文写「为什么」和「如何验证」，不写心路历程

## 冒烟钩子速查

| 环境变量 | 作用 |
|---|---|
| `SD_SMOKE=1` | 加载后 2.5s 输出 SMOKE_RESULT（ready/total/cur/tr/katex/hljs/table/scripts）+ 退出 |
| `SD_SMOKE_LOOP=1` | 每 1.5s 采样一次（验证热更新/演示动画） |
| `SD_SMOKE_CURSOR=<文本>` | 把光标放到首个匹配处（验证光标跟随） |
| `SD_SMOKE_TOOLBAR=<idx>` / `SD_SMOKE_TRANSITION=<idx>` | 模拟工具栏主题/动画下拉 |
| `SD_SMOKE_THEME=<id>` | 直接对当前文档应用主题 |
| `SD_SMOKE_NEWDECK=1` / `SD_SMOKE_SETTINGS=1` | 打开面板/设置窗并输出窗口与页签信息 |
