# XiYuanMailbox 项目环境记录

**文件创建时间**: 2026-05-02 01:47:17 CST
**最后更新**: 2026-05-02 01:47:17 CST

---

## 项目基本信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox |
| 版本 | v3.2.0 "Stellar" |
| 项目路径 | /workspace/projects/XiYuanMailbox |
| 最新提交 | 4edbf79a34b56df8b60f862711a847e5e0ae6aac |
| 提交时间 | 2026-05-02 01:47:04 +0800 |
| 提交信息 | docs: 添加 XiYuanNotify 模块拆分对比记录 |

---

## 运行环境

| 属性 | 值 |
|------|-----|
| 操作系统 | Linux |
| Lua 版本 | Lua 5.5.0 |
| Lua 版权 | Copyright (C) 1994-2025 Lua.org, PUC-Rio |
| 用户目录 | /root |
| 工作空间 | /workspace/projects/XiYuanMailbox |

---

## 项目统计

| 指标 | 数量 |
|------|------|
| Lua 源码文件 | 119 |
| 测试文件 | 28 |
| 文档目录 | docs/ |
| 主题目录 | themes/ |
| 插件目录 | plugins/ |

---

## src/xiyan 目录结构

```
src/xiyan/
├── cache/        - 缓存管理
├── core/         - 核心模块
├── crypto/       - 加密模块
├── i18n/         - 国际化
├── io/           - 输入输出
├── market/       - 市场模块
├── offline/      - 离线模块
├── optimize/     - 优化模块
├── org/          - 组织模块
├── platform/     - 平台模块
├── plugin/       - 插件系统
├── protocol/     - 协议模块
├── qa/           - 质量保证
├── search/       - 搜索模块
├── service/      - 服务模块
├── spell/        - 拼写检查
├── storage/      - 存储模块
├── sync/         - 同步模块
├── template/     - 模板模块
├── test/         - 测试框架
├── theme/        - 主题模块
├── tools/        - 工具模块
├── ui/           - 用户界面模块
└── version.lua   - 版本信息
```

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

## 测试文件列表

### 核心测试
- tests/unit/core/test_config.lua
- tests/unit/core/test_paths.lua
- tests/unit/core/test_strings.lua
- tests/unit/core/test_utils.lua

### 模块测试
- tests/unit/cache/test_offline.lua
- tests/unit/crypto/test_base64.lua
- tests/unit/i18n/test_i18n.lua
- tests/unit/io/test_io.lua
- tests/unit/market/test_market.lua
- tests/unit/optimize/test_optimize.lua
- tests/unit/org/test_rule.lua
- tests/unit/org/test_smartfolder.lua
- tests/unit/org/test_tag.lua
- tests/unit/platform/test_platform.lua
- tests/unit/plugin/test_plugin.lua
- tests/unit/protocol/test_protocol.lua
- tests/unit/qa/test_qa.lua
- tests/unit/search/test_search.lua
- tests/unit/security/test_security.lua
- tests/unit/service/test_batch.lua
- tests/unit/spell/test_spell.lua
- tests/unit/template/test_template.lua
- tests/unit/theme/test_theme.lua
- tests/unit/tools/test_cleanup.lua
- tests/unit/ui/test_ui.lua
- tests/unit/ui/test_xiyuan_notify.lua

### 辅助文件
- tests/compat.lua - 兼容性测试
- tests/run.lua - 测试运行器

**测试统计**: 28 个测试文件

---

## 文档目录

```
docs/
├── API.md                        - API 文档
├── DEVELOPMENT_HISTORY.md       - 开发历史
├── PROTOCOL_DESIGN.md           - 协议设计
├── README.md                     - 文档索引
├── V1_V2_DETAILED_ANALYSIS.md   - V1/V2 详细分析
├── V1_V2_PROBLEM_ANALYSIS.md    - V1/V2 问题分析
├── V2_V3_FEATURE_COMPARISON.md  - V2/V3 功能对比
├── V3.2.0_PLAN.md              - v3.2.0 规划
├── XiYuanNotify_REFACTORING.md  - 通知系统重构记录
├── XiYuanPlan_v3.0.md          - v3.0 规划
├── XiYuanPlan_v3.1.md          - v3.1 规划
├── XiYuanProgress_v3.0.md      - v3.0 进度
├── api/                        - API 子文档
├── guides/                     - 指南文档
└── protocol/                   - 协议文档
```

---

## 版本信息

- **当前版本**: v3.2.0 "Stellar"
- **Lua 版本要求**: >= 5.4, < 5.6
- **构建系统**: Make
- **打包格式**: LuaRocks (.rockspec)

---

## 最近更新记录

| 时间 | 内容 |
|------|------|
| 2026-05-02 01:47 | XiYuanNotify 模块拆分完成 |
| 2026-05-02 01:45 | 添加模块拆分对比记录 |
| 2026-05-02 01:43 | 通知系统核心管理器重构 |
| 2026-05-02 01:37 | 桌面通知后端实现 |
| 2026-05-02 01:36 | 通知类型定义模块 |

---

## 环境快照

```
项目根目录: /workspace/projects/XiYuanMailbox
源码目录: src/
测试目录: tests/
文档目录: docs/
配置目录: config/
主题目录: themes/
插件目录: plugins/
数据目录: data/
资源目录: assets/
```

---

*此文件由系统自动生成，记录项目环境快照*
