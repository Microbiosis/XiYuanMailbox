# 汐源邮箱 (XiYuan Mailbox) 更新日志

> **已归档**（2026-12-12）：记录 Lua 时代的模块更新日志，已被根目录 CHANGELOG.md 取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[CHANGELOG.md](../../CHANGELOG.md)

## [Unreleased]

### 新增
- XiYuanMboxParser.lua - MBOX 邮箱格式解析器 (io/)
- XiYuanEMLParser.lua - EML 单邮件格式解析器 (io/)

### 重构
- XiYuanGUI.lua 拆分为 5 个子模块 (ui/gui/)
  - XiYuanGUI.lua (主入口)
  - XiYuanEvent.lua (事件系统)
  - XiYuanWidget.lua (Widget 组件)
  - XiYuanDialog.lua (对话框)
  - XiYuanLayout.lua (布局管理)
- XiYuanTemplateEngine.lua 拆分为 4 个子模块 (template/)
  - XiYuanTemplateEngine.lua (主入口)
  - XiYuanTemplateHelpers.lua (助手函数)
  - XiYuanTemplateRenderer.lua (渲染器)
  - XiYuanTemplateUtils.lua (工具函数)
- XiYuanIMAP.lua 拆分为 4 个子模块 (protocol/)
  - XiYuanIMAP.lua (主入口)
  - XiYuanIMAPCommand.lua (命令构建)
  - XiYuanIMAPResponse.lua (响应解析)
  - XiYuanIMAPUtils.lua (工具函数)
- XiYuanCLI.lua 拆分为 3 个子模块 (ui/cli/)
  - XiYuanCLI.lua (主入口)
  - XiYuanCLICommands.lua (命令管理)
  - XiYuanCLIOutput.lua (输出格式化)

### 修复
- 测试全部通过 (1469/1469)

---

## [3.3.0] - 2026-05-02

### 主题
**个人开发者优化 - 模块拆分与重构**

### 新增
- 超大模块拆分 (P0 任务)
  - 所有子模块 < 1000 行
- 缺失模块实现 (P1 任务)
  - XiYuanMboxParser.lua
  - XiYuanEMLParser.lua

### 变更
- AGENTS.md 更新 P0-P2 任务状态
- PROJECT_PROGRESS.md 更新模块状态，实现率 100%
- V3.3.0_PLAN.md 补充 P1-P5 详细内容

### 移除
- 重复模块清理
  - XiYuanCLI.lua (ui/ -> ui/cli/)
  - XiYuanCache.lua (storage/ -> cache/)
  - XiYuanGUI.lua (ui/ -> ui/gui/)
  - XiYuanTUI.lua (ui/tui/ -> ui/)
  - XiYuanTheme.lua (theme/ -> ui/)

---

## [3.2.0] - 2026-04-30

### 主题
**核心模块完善**

### 新增
- XiYuanAccount.lua - 账户管理 (service/)
- XiYuanTUI.lua - 终端用户界面 (ui/)
- XiYuanMIME.lua - MIME 编解码 (protocol/)
- XiYuanI18n.lua - 国际化支持 (i18n/)
- XiYuanCache.lua - 缓存管理 (cache/)

### 变更
- 项目结构重组
- AGENTS.md 规范化
- 测试覆盖率提升

---

## [3.1.0] - 2026-04-29

### 新增
- XiYuanTheme.lua - 主题系统
- XiYuanNotifyCore.lua - 通知核心
- XiYuanKey.lua - 密钥管理

---

## [3.0.0] - 2026-04-28

### 主题
**架构重构 - V3 版本**

### 新增
- XiYuanGUI.lua - GUI 界面
- XiYuanTemplateEngine.lua - 模板引擎
- XiYuanIMAP.lua - IMAP 协议
- XiYuanSMTP.lua - SMTP 协议
- XiYuanStrings.lua - 字符串工具
- XiYuanPaths.lua - 路径工具

---

## [2.0.0] - 2026-04-27

### 主题
**V2 版本 - 功能完善**

### 变更
- 基础模块完善
- 测试框架搭建

---

## [1.0.0] - 2026-04-26

### 初始版本

### 新增
- XiYuanMailbox - 项目初始化
- 基础模块架构
