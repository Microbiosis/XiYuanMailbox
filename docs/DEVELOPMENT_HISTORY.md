# XiYuan Mailbox 开发历史

> **历史记录**（核对 2026-12-12）：本文档按版本记录当时的发展历程，各版本的文件数、测试数与结构为当时状态，不代表现状。
> **现状入口**：[README.md](../README.md)、[CHANGELOG.md](../CHANGELOG.md)、[DOC_INVENTORY.md](./DOC_INVENTORY.md)

> 汐源邮箱 - 潮汐之源，连接无限

本文档记录 XiYuan Mailbox 从 v1.0 到 V3.5.3 的完整发展历程。

---

## 版本时间线

```
v1.0 ──► v2.0 ──► v3.0 ──► v3.1 ──► v3.2 ──► v3.3 ──► v3.4 ──► v3.5
 │        │       │       │       │       │       │       │
 └─ 初期   └─ 发展  └─ 基础  └─ 完善  └─ 优化  └─ 重构  └─ 宿主  └─ 归流
```

---

## 版本代号说明

XiYuan Mailbox 采用天象命名约定，每个版本代号代表不同的开发主题：

| 代号 | 含义 | 主题 | 版本 |
|------|------|------|------|
| Ocean | 海洋 | 基础奠定 | v3.0 |
| Moonlight | 月光 | 功能完善 | v3.1 |
| Stellar | 星辰 | 全面优化 | v3.2 |
| Tide | 潮汐 | 重构优化 | v3.3 |
| Coral | 珊瑚 | Rust 宿主 | v3.4 |
| Pearl | 珍珠 | 归流统一 | v3.5 |

---

## 完整版本记录

### V3.5.2 "Pearl" 珍珠 (2026-05-23)

**主题**: 归流统一 — Lua 完全移除 + WASM 插件体系 + 三层设计令牌

**核心变更**:
- Lua 逻辑层完全移除（~60,000 行 Lua 代码），切换为纯 Rust 双层架构
- WASM 插件运行时实现（wasmtime + 沙箱 + 10 个宿主函数）
- 所有模块注释、文档全面更新，去除 Lua 引用
- 三层设计令牌架构: AppColors → SemanticTokens → ComponentTokens
- 新增 docs/COMPONENT_SPECS.md（15 组件 + 4 状态模式）
- 存储引擎: redb KV + Tantivy 全文搜索（替代 SQLite）

**项目指标**:
- Rust 侧: 94 个 .rs 模块 (~18,800 行)
- Flutter 侧: 29 个 .dart 文件 (~7,950 行)
- Rust 测试: 180 个 (174 lib + 6 integration)

详见: [CHANGELOG.md](../CHANGELOG.md)

---

### V3.5.1 "Obsidian" 黑曜石 (2026-05-20)

**主题**: 协议迁移 — IMAP/SMTP/POP3 完整 Rust 实现

**核心变更**:
- IMAP/SMTP/POP3 协议模块完整迁移至 Rust protocol/
- POP3 流管理重写，提升稳定性
- Rust 宿主模块组织优化

---

### V3.5.0 "Pearl" 珍珠 (2026-05-17)

**主题**: 批量迁移 — MIME/E2EE/规则引擎/离线队列全线 Rust 化

**核心变更**:
- MIME 编解码迁移至 rust/src/mime/（Base64/QP/Parse/Build）
- 拼写检查迁移至 rust/src/spell/（字典/纠错/建议）
- E2EE 密钥管理 + 协议迁移至 rust/src/crypto/ + e2ee/
- 规则引擎迁移至 rust/src/rule/
- 离线队列迁移至 rust/src/offline/
- 清理向导迁移至 rust/src/cleanup/
- WebDAV 迁移至 rust/src/webdav/
- 平台抽象迁移至 rust/src/platform/
- 搜索引擎迁移至 tantivy (rust/src/storage/)

详见: [CHANGELOG.md](../CHANGELOG.md)

---

### V3.4.0 "Coral" 珊瑚 (2026-05-07)

**主题**: Rust 宿主 - Rust 替代 C 扩展 + Flutter 桥接

**核心变更**:
- Rust 宿主机取代 C/C++ 扩展层
- flutter_rust_bridge V2 类型安全桥接
- EventBus 双向事件系统（Rust ↔ Flutter）
- 插件安全沙箱（WASM 沙箱 + 权限校验）
- 跨架构编译扩展至 7 目标（含 RISC-V、ARM64）
- Android 移动端适配
- Watchdog 健康监控 + Tokio Timeout 超时控制
- 零拷贝像素渲染 (PixelCanvas ↔ TextureRegistry)
- 数据库写入 Actor（消除 WAL 写锁冲突）

**架构影响**: 入口从 Lua 改为 Rust main.rs，后续 V3.5.x 完成 Lua 全量移除

详见: [PLAN.md](../PLAN.md), [CHANGELOG.md](../CHANGELOG.md)

---

### V3.3.0 "Tide" 潮汐 (2026-05-02)

**主题**: 重构优化 - 模块拆分与个人开发者优化

**约束依据**:
- AGENTS.md 3.3: 模块 > 1500 行必须拆分
- AGENTS.md 2.1.1: 禁止重复模块命名
- PROJECT_PROGRESS.md: 缺失模块需实现

**核心更新**:

#### P0: 超大模块拆分
- [x] XiYuanGUI.lua 拆分: 1834行 → 5子模块
- [x] XiYuanTemplateEngine.lua 拆分: 1394行 → 4子模块
- [x] XiYuanIMAP.lua 拆分: 1189行 → 4子模块
- [x] XiYuanCLI.lua 拆分: 1142行 → 3子模块

#### P1: 缺失模块实现
- [x] XiYuanMboxParser.lua - MBOX 邮箱格式解析器
- [x] XiYuanEMLParser.lua - EML 单邮件格式解析器

#### P2: 测试优化
- [x] 测试通过率: 100% (1469/1469)

#### P5: 重复模块清理
- [x] 5 个重复模块已清理

**项目指标**:
- 实现率: 100% (113/113 模块)
- 测试通过: 1469/1469
- 超大模块: 0 (>1500行)

详见: [V3.3.0_PLAN.md](./archive/V3.3.0_PLAN.md), [CHANGELOG.md](../CHANGELOG.md)

---

### v3.2.0 "Stellar" 星辰 (2026-05-01)

**主题**: 全面优化 - 性能与稳定性

详见: [RELEASE_NOTES.md](../RELEASE_NOTES.md), [CHANGELOG.md](../CHANGELOG.md)

**核心更新**:
- Phase 3: 批处理与调度系统
- Phase 4: 数据分析与清理
- Phase 5: 离线缓存与数据同步
- Phase 6: 通知系统
- Phase 7: 数据导入导出
- Phase 8: 性能优化

---

### v3.1.0 "Moonlight" 月光 (2026-04-01)

**主题**: 功能完善 - 丰富用户体验

详见: [XiYuanPlan_v3.1.md](./archive/XiYuanPlan_v3.1.md)

**核心更新**:
- Phase 1: 插件系统
- Phase 2: 主题编辑器
- Phase 3: 搜索增强
- Phase 4: 模板系统
- Phase 5: 拼写检查
- Phase 6: 测试框架
- Phase 7: 插件市场
- Phase 9: 跨平台支持
- Phase 10: API 接口与协议
- Phase 11: 高级安全功能

---

### v3.0.0 "Ocean" 海洋 (2026-03-01)

**主题**: 基础奠定 - 构建核心邮件功能

详见: [XiYuanPlan_v3.0.md](./archive/XiYuanPlan_v3.0.md), [XiYuanProgress_v3.0.md](./archive/XiYuanProgress_v3.0.md)

**核心更新**:
- 7 层模块化架构
- IMAP4rev1 完整实现
- SMTP/POP3 协议支持
- SQLite 数据库层
- FTS5 全文搜索
- OpenPGP 加密
- 原生 GUI + TUI + CLI

---

### v1.0 - v2.0 早期版本

详见: [V1_V2_DETAILED_ANALYSIS.md](./archive/V1_V2_DETAILED_ANALYSIS.md), [V1_V2_PROBLEM_ANALYSIS.md](./archive/V1_V2_PROBLEM_ANALYSIS.md)

**历史问题**:
- 架构混乱，模块职责不清
- 命名不规范 (xiyuan_*, XiYuan*, Xiyuan*)
- 路径冗余和文件名冗余
- 目录嵌套过深 (4-7 层)

这些问题的分析和解决详见 [V2_V3_FEATURE_COMPARISON.md](./archive/V2_V3_FEATURE_COMPARISON.md)

---

## 历史文档索引

| 文档 | 版本 | 说明 |
|------|------|------|
| [XiYuanPlan_v3.0.md](./archive/XiYuanPlan_v3.0.md) | v3.0 | v3.0 开发规划 |
| [XiYuanPlan_v3.1.md](./archive/XiYuanPlan_v3.1.md) | v3.1 | v3.1 开发规划 |
| [XiYuanProgress_v3.0.md](./archive/XiYuanProgress_v3.0.md) | v3.0 | v3.0 开发进度 |
| [V1_V2_DETAILED_ANALYSIS.md](./archive/V1_V2_DETAILED_ANALYSIS.md) | v1-v2 | v1/v2 版本详细分析 |
| [V1_V2_PROBLEM_ANALYSIS.md](./archive/V1_V2_PROBLEM_ANALYSIS.md) | v1-v2 | v1/v2 问题分析 |
| [V2_V3_FEATURE_COMPARISON.md](./archive/V2_V3_FEATURE_COMPARISON.md) | v2-v3 | v2/v3 功能对比 |

---

## 变更记录

| 日期 | 版本 | 变更说明 |
|------|------|----------|
| 2026-05-01 | v3.2.0 | 文档合并，移除重复文件，统一历史记录 |
| 2026-05-01 | v3.2.0 | Phase 6 通知系统开发完成 |
| 2026-04-01 | v3.1.0 | 插件系统、主题编辑器等功能完成 |
| 2026-03-01 | v3.0.0 | 全新技术栈，全新架构 |
