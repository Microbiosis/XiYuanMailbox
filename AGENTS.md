# AGENTS.md — XiYuan Mailbox V3.5.3 "Pearl"

> AI 代理与开发者快速参考。
> 最后核对：2026-12-12（依据：`git ls-files`、仓库源码、Rust 1.100.1 下 fmt/clippy/test 实跑）
> 文档状态与正本对照见 [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md)

**领域术语表**: [CONTEXT.md](./CONTEXT.md) | **架构详解**: [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | **API 参考**: [docs/API.md](./docs/API.md) | **ADR**: [docs/adr/](./docs/adr/)

---

## 第一章：项目概述

### 1.1 项目信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox (汐源邮箱) |
| 版本 | V3.5.3 "Pearl" |
| 架构 | Rust 宿主 → Flutter UI |
| Rust 源文件 | 107（`rust/src/`，含 `frb_generated.rs`） |
| Flutter 源文件 | 76（`flutter/lib/`，含 `frb_generated*.dart`） |
| Rust 测试 | 243（235 单元 + 8 集成） |
| 工具链 | Rust 1.100.1 (rust-toolchain.toml 锁定) |
| TLS 后端 | rustls + RustCrypto (纯 Rust，无 native-tls) |

### 1.2 目录结构

```
XiYuanMailbox/
├── rust/              # Rust 宿主 (107 .rs 文件)
│   ├── Cargo.toml     # xiyuan-core 3.5.3
│   └── src/
│       ├── main.rs    # 二进制入口
│       ├── lib.rs     # 库入口
│       ├── protocol/  # IMAP/SMTP/POP3
│       ├── mime/      # MIME 编解码
│       ├── crypto/    # E2EE 密钥
│       ├── e2ee/      # E2EE 协议
│       ├── spell/     # 拼写检查
│       ├── rule/      # 规则引擎
│       ├── config/    # 配置管理
│       ├── log/       # 日志系统
│       ├── platform/  # 跨平台抽象
│       ├── api/       # Flutter 桥接 API（20 文件）
│       ├── net/       # 统一 HTTP 封装
│       ├── sentinel.rs# 安全哨兵
│       ├── storage/   # redb + tantivy
│       ├── webdav/    # WebDAV 同步
│       ├── wasm/      # WASM 插件运行时
│       └── ...        # 共 23 个子模块目录
├── flutter/           # Flutter UI (Dart)
├── themes/            # 主题 (6 套；config/themes 另有 9 套)
├── config/            # 运行时配置
├── docs/              # 文档
├── scripts/           # 开发脚本
├── locale/            # 语言文件
└── assets/            # 资源目录
```

### 1.3 双层架构

```
Flutter UI  ──flutter_rust_bridge──►  Rust 宿主
```

- **Flutter 永远不直连外部** — 必经 Rust
- **入口是 Rust main.rs** — 不是 Flutter

---

## 第二章：硬约束

### 2.1 架构约束

| 约束 | 说明 |
|------|------|
| Flutter → Rust | Flutter 永远不直连外部，必经 flutter_rust_bridge |
| 入口是 Rust | main.rs 是唯一入口，不是 Flutter |
| Rust 1.100.1 | 工具链锁定在 rust-toolchain.toml |
| 纯 Rust TLS | 使用 rustls + RustCrypto，禁止 native-tls/ring |

### 2.2 跨平台约束

| 约束 | 说明 |
|------|------|
| 禁止硬编码平台路径 | 系统路径必须通过 Rust `platform/` 获取 |

### 2.3 模块约束

| 约束 | 说明 |
|------|------|
| 模块名唯一 | Rust 模块名不能重复 |
| 禁止空占位 | 不能存在空模块或 10 行以内的简化版 |

---

## 第三章：Rust 模块一览

本表只列关键模块；`rust/src/lib.rs` 声明的全部 42 个 `pub mod` 完整清单见 [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) §4（模块清单正本）。

| 模块 | Rust 路径 | 说明 |
|------|-----------|------|
| MIME 编解码 | `rust/src/mime/` | Base64/QP/解析/组装 |
| 拼写检查 | `rust/src/spell/` | 字典/纠错/建议 |
| E2EE 密钥管理 | `rust/src/crypto/` | AES-256-GCM 密钥存储 |
| E2EE 协议 | `rust/src/e2ee/` | 端到端加密会话 |
| 规则引擎 | `rust/src/rule/` | 匹配器 + 执行引擎 |
| 离线队列 | `rust/src/offline/` | 离线操作暂存 |
| 清理向导 | `rust/src/cleanup/` | 数据清理 |
| WebDAV | `rust/src/webdav/` | 多端配置同步 |
| 邮件协议 | `rust/src/protocol/` | IMAP/SMTP/POP3 + IDLE 推送 |
| 平台抽象 | `rust/src/platform/` | FS/路径/桌面/环境 |
| 配置管理 | `rust/src/config/` | TOML 配置 |
| 日志系统 | `rust/src/log/` | tracing + 文件轮转 |
| MBOX 解析 | `rust/src/mbox/` | Unix MBOX 格式 |
| Maildir 存储 | `rust/src/maildir/` | Maildir 格式 |
| 搜索引擎 | `rust/src/storage/` | redb KV + Tantivy FTS |
| WASM 插件 | `rust/src/wasm/` | wasmtime 运行时 + 权限沙箱 + 功能键 |
| 事件总线 | `rust/src/event_bus.rs` | broadcast 多消费者 |
| AI 客户端 | `rust/src/ai.rs` | Ollama/OpenAI |
| 桥接 API | `rust/src/api/` | Flutter ↔ Rust 接口，按域拆分为 20 个文件 |
| 安全哨兵 | `rust/src/sentinel.rs` | 登录失败锁定 + 发送限流（见 ADR-0014） |
| HTTP 客户端 | `rust/src/net/` | 统一 HTTP 封装 |
| 插件仓库 | `rust/src/plugin_registry.rs` | GitHub Release 发现/安装/更新检测 |
| 模板引擎 | `rust/src/template/` | Mustache-like（变量/条件/迭代/局部模板） |

---

## 第四章：Flutter 模块

| 模块 | Flutter 位置 | 说明 |
|------|-------------|------|
| 国际化 | `flutter/lib/i18n/` | AppLocalizations (Dart 硬编码) |
| 插件商店 | `flutter/lib/services/plugin_store_service.dart` | 插件商店状态管理 |
| 模板引擎 | `flutter/lib/template/` | TemplateEditorWidget（实时预览） |

---

## 第五章：开发规范

### 5.1 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Rust 模块 | snake_case | `config.rs` |
| Rust 函数 | snake_case | `pub fn load_config()` |
| 测试函数 | test_ 前缀 | `test_parse_date` |

### 5.2 提交信息格式

```
<类型>(<范围>): <描述>
```

| 类型 | 用途 |
|------|------|
| feat | 新功能 |
| fix | 修复 bug |
| docs | 文档变更 |
| style | 代码格式 |
| refactor | 重构 |
| test | 测试变更 |
| chore | 构建/工具变更 |

范围: 模块名 (mime, spell, crypto, rule, e2ee, offline, cleanup, config, log, protocol, platform, storage, webdav, import, export)

---

## 第六章：测试规范

### 6.1 测试运行

```bash
cd rust
cargo test                                  # Rust 测试 (243)
cargo clippy --all-targets -- -D warnings   # Lint（CI 门禁）
cargo fmt --check                           # 格式检查
```

### 6.2 测试覆盖率要求

| 模块类型 | 最低覆盖率 |
|----------|------------|
| 核心模块 | 80% |
| 服务模块 | 70% |
| 工具模块 | 70% |

---

## 第七章：设计系统

三层令牌架构:

| 层 | 类 | 说明 |
|----|----|------|
| 原始 | `AppColors` | 原始颜色值 |
| 语义 | `SemanticTokens` | 语义化令牌 |
| 组件 | `ComponentTokens` | 组件级令牌 |

详见 [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md)

---

## 第八章：参考文档

| 文档 | 说明 |
|------|------|
| [README.md](./README.md) | 项目概览 |
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 (60 个术语) |
| [CHANGELOG.md](./CHANGELOG.md) | 完整版本变更历史 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 架构详解 |
| [docs/API.md](./docs/API.md) | Rust API 参考 |
| [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md) | 组件规格 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |
| [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md) | 文档清单与正本对照 |

---

## Agent Skills

### Issue tracker

议题和 PRD 通过 GitHub Issues 管理，使用 `gh` CLI 操作。详见 `docs/agents/issue-tracker.md`。

### Triage labels

使用自定义标签映射：`needs-triage` / `needs-info` / `ready-for-XiYuan` / `ready-for-mingwei` / `wontfix`。**需复核**（2026-12-12 实测 `gh label list`）：仓库 Issues 目前只有 9 个 GitHub 默认标签，上述 5 个里只有 `wontfix` 已存在，其余 4 个尚未创建，直接 `--add-label` 会失败，需先建标签或临时改用现有标签。详见 `docs/agents/triage-labels.md`。

### Domain docs

单一上下文布局 — `CONTEXT.md` + `docs/adr/` 位于仓库根目录。详见 `docs/agents/domain.md`。

---

**最后更新**: 2026-12-12 CST
