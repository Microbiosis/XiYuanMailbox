# XiYuanMailbox 项目环境记录

> **已归档**（2026-12-12）：记录 2026-05-02 的项目环境快照，规模数字与工具链均已过期。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[DOC_INVENTORY.md](../DOC_INVENTORY.md)

**文件创建时间**: 2026-05-02 11:35:35 CST
**最后更新**: 2026-05-03

---

## 项目基本信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox |
| 版本 | V3.3.0 "Tide" |
| 项目路径 | /workspace/projects/XiYuanMailbox |
| 最新提交 | 最新代码 |
| 提交时间 | 2026-05-03 |
| 代码行数 | 69,292 |

---

## 运行环境

| 属性 | 值 |
|------|-----|
| 操作系统 | Linux |
| Lua 版本 | 5.5 |
| 源码文件 | 127 |
| 测试文件 | 30 |

---

## 项目统计

| 指标 | 数量 |
|------|------|
| Lua 源码文件 | 127 |
| 测试文件 | 30 |
| UI 模块 | 22 |
| UI 代码总行数 | 127,000+ |

---

## src/xiyan/ui 模块详情

| 模块文件 | 行数 | 说明 |
|----------|------|------|
| XiYuanEditor.lua | 26,436 | 编辑器组件 |
| XiYuanTUI.lua | 27,695 | 终端界面 |
| XiYuanTheme.lua | 25,273 | 主题管理 |
| XiYuanThemeEditor.lua | 18,833 | 主题编辑器 |
| XiYuanNotifyCore.lua | 30,144 | 通知核心管理器 |
| XiYuanNotifyDesktop.lua | 16,895 | 桌面通知后端 |
| XiYuanGUIApp.lua | 2,091 | GUI 应用入口 |
| XiYuanTUIApp.lua | 1,852 | TUI 应用入口 |
| XiYuanNotify.lua | 2,033 | 通知系统主入口 |
| XiYuanNotifyTypes.lua | 7,945 | 通知类型定义 |
| XiYuanNotifyTemplates.lua | 4,635 | 通知模板 |
| cli/XiYuanCLI.lua | 14,927 | 命令行界面 |
| cli/XiYuanCLICommands.lua | 15,252 | CLI 命令 |
| cli/XiYuanCLIOutput.lua | 6,660 | CLI 输出 |
| gui/XiYuanGUI.lua | 585 | GUI 主入口 |
| gui/XiYuanWidget.lua | 717 | Widget 组件 |
| gui/XiYuanEvent.lua | 442 | 事件系统 |
| gui/XiYuanDialog.lua | 423 | 对话框 |
| gui/XiYuanLayout.lua | 398 | 布局管理 |
| **ui 模块总计** | **202,756** | |

---

## 通知系统模块 (Phase 6)

**更新时间**: 2026-05-02

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanNotify.lua | 2,033 | 主入口、工厂方法 |
| XiYuanNotifyCore.lua | 30,144 | 核心业务逻辑 |
| XiYuanNotifyTypes.lua | 7,945 | 类型定义 |
| XiYuanNotifyDesktop.lua | 16,895 | 桌面通知后端 |
| XiYuanNotifyTemplates.lua | 4,635 | 通知模板 |
| **总计** | **61,652** | |

**模块拆分状态**: ✅ 已完成

---

## 文档目录

| 文档 | 说明 |
|------|------|
| API.md | API 文档 |
| DEVELOPMENT_HISTORY.md | 开发历史 |
| ENVIRONMENT_SNAPSHOT.md | 项目环境快照 |
| BUILD_ENVIRONMENT.md | 编译环境记录 |
| XiYuanNotify_REFACTORING.md | 通知系统重构记录 |
| CHANGELOG.md | 变更日志 |
| RELEASE_NOTES.md | 发布说明 |

---

## 最近更新记录

| 时间 | 内容 |
|------|------|
| 2026-05-02 18:30 | 更新文档准确性检测报告 |
| 2026-05-02 | 更新代码注释覆盖率至 100% |

---

*此文件记录项目环境快照，由系统自动生成*
