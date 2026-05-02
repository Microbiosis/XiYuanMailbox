# XiYuanMailbox 项目环境记录

**文件创建时间**: 2026-05-02 11:35:35 CST
**最后更新**: 2026-05-02 11:35:35 CST

---

## 项目基本信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox |
| 版本 | v3.2.0 "Stellar" |
| 项目路径 | /workspace/projects/XiYuanMailbox |
| 最新提交 | 03c7c27944fd88b9717a83184354f45ad49c81f8 |
| 提交时间 | 2026-05-02 01:55:11 +0800 |
| 提交信息 | docs: 创建编译环境记录文档 |

---

## 运行环境

| 属性 | 值 |
|------|-----|
| 操作系统 | Linux 5.15.120.byteatom-ck.13 |
| CPU | AMD EPYC 9Y24 96-Core @ 2596MHz |
| 内存 | 7.9 GiB (已用 500 MiB) |
| 用户目录 | /root |
| 工作空间 | /workspace/projects |

---

## 项目统计

| 指标 | 数量 |
|------|------|
| Lua 源码文件 | 119 |
| 测试文件 | 28 |
| UI 模块 | 12 |
| UI 代码总行数 | 5858 |

---

## src/xiyan/ui 模块详情

| 模块文件 | 行数 | 说明 |
|----------|------|------|
| XiYuanCLI.lua | 70 | 命令行界面 |
| XiYuanEditor.lua | 966 | 编辑器组件 |
| XiYuanGUI.lua | 776 | 图形界面 |
| XiYuanGUIApp.lua | 74 | GUI 应用入口 |
| XiYuanNotify.lua | 59 | 通知系统主入口 |
| XiYuanNotifyCore.lua | 1109 | 通知核心管理器 |
| XiYuanNotifyDesktop.lua | 541 | 桌面通知后端 |
| XiYuanNotifyTypes.lua | 278 | 通知类型定义 |
| XiYuanTUI.lua | 1046 | 终端界面 |
| XiYuanTUIApp.lua | 67 | TUI 应用入口 |
| XiYuanTheme.lua | 750 | 主题管理 |
| index.lua | 122 | 模块索引 |
| **ui 模块总计** | **5858** | |

---

## 通知系统模块 (Phase 6)

**拆分时间**: 2026-05-02

| 模块 | 行数 | 职责 |
|------|------|------|
| XiYuanNotify.lua | 59 | 主入口、工厂方法 |
| XiYuanNotifyCore.lua | 1109 | 核心业务逻辑 |
| XiYuanNotifyTypes.lua | 278 | 类型定义 |
| XiYuanNotifyDesktop.lua | 541 | 桌面通知后端 |
| **总计** | **1987** | |

**拆分对比**:
- 拆分前: 1 个文件，1714 行
- 拆分后: 4 个文件，1987 行
- 增加: +273 行（模块间解耦）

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
| 2026-05-02 11:35:35 | 复现项目环境快照 |
| 2026-05-02 11:35 | 复现项目环境快照 |

---

*此文件记录项目环境快照，由系统自动生成*
