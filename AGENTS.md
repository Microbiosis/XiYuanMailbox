# AGENTS.md — XiYuan Mailbox V3.5.2 "Pearl"

> AI 代理与开发者快速参考。

**领域术语表**: [CONTEXT.md](./CONTEXT.md) | **架构详解**: [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | **API 参考**: [docs/API.md](./docs/API.md) | **ADR**: [docs/adr/](./docs/adr/)

---

## 第一章：项目概述

### 1.1 项目信息

| 属性 | 值 |
|------|-----|
| 项目名称 | XiYuan Mailbox (汐源邮箱) |
| 版本 | V3.5.2 "Pearl" |
| 架构 | Rust 宿主 → Lua 5.5 逻辑层 → Flutter UI |
| Rust 源文件 | 94 |
| Lua 源文件 | 6（薄垫片） |
| Flutter 源文件 | 29 |
| Rust 测试 | 291 (285 lib + 6 integration) |
| 工具链 | Rust 1.95 (rust-toolchain.toml 锁定) |
| TLS 后端 | rustls + RustCrypto (纯 Rust，无 native-tls) |

### 1.2 目录结构

```
XiYuanMailbox/
├── rust/              # Rust 宿主 (94 .rs 文件)
│   ├── Cargo.toml     # xiyuan-core 3.5.2
│   └── src/
│       ├── main.rs    # 二进制入口
│       ├── lib.rs     # 库入口 (VM 池 + 模块注册)
│       ├── protocol/  # IMAP/SMTP/POP3
│       ├── mime/      # MIME 编解码
│       ├── crypto/    # E2EE 密钥
│       ├── e2ee/      # E2EE 协议
│       ├── spell/     # 拼写检查
│       ├── rule/      # 规则引擎
│       ├── config/    # 配置管理
│       ├── log/       # 日志系统
│       ├── platform/  # 跨平台抽象
│       ├── storage/   # redb + tantivy
│       ├── webdav/    # WebDAV 同步
│       └── ...        # 共 22 个子模块
├── src/xiyan/         # Lua 垫片层 (6 .lua 文件, 238 行)
│   ├── init.lua       # 入口垫片
│   ├── core/          # 核心聚合 (1)
│   ├── crypto/        # 加密聚合 (1)
│   ├── service/       # 服务聚合 (1)
│   ├── storage/       # 存储聚合 (1)
│   ├── test/          # 测试框架 (1)
│   ├── service/       # 服务模块 (7)
│   ├── storage/       # 存储模块 (2)
│   ├── template/      # 模板模块 (2)
│   └── test/          # 测试框架 (1)
├── flutter/           # Flutter UI (Dart)
├── tests/             # Lua 测试 (20 文件)
├── themes/            # 主题 (7 套)
├── config/            # 运行时配置
├── docs/              # 文档
├── scripts/           # 开发脚本
├── locale/            # 语言文件
└── assets/            # 资源目录
```

### 1.3 三层架构

```
Flutter UI  ──flutter_rust_bridge──►  Rust 宿主  ──mlua──►  Lua 5.5 逻辑层
```

- **Flutter 永远不直连 Lua** — 必经 Rust
- **Lua VM 不跨线程共享** — 通过 VmPool 管理
- **入口是 Rust main.rs** — 不是 Lua，不是 Flutter

---

## 第二章：硬约束

### 2.1 架构约束

| 约束 | 说明 |
|------|------|
| Flutter → Rust → Lua | Flutter 永远不直连 Lua，必经 flutter_rust_bridge |
| VM 不跨线程 | Lua VM 通过 VmPool 管理，不跨线程共享 |
| 入口是 Rust | main.rs 是唯一入口，不是 Lua 也不是 Flutter |
| Rust 1.95 | 工具链锁定在 rust-toolchain.toml |
| 纯 Rust TLS | 使用 rustls + RustCrypto，禁止 native-tls/ring |

### 2.2 跨平台约束

| 约束 | 说明 |
|------|------|
| 禁止裸 os.execute | 文件系统操作必须通过 XiYuanPaths 或 Rust platform/ |
| 禁止裸 io.popen("uname") | OS 检测必须委托 XiYuanPlatform |
| 禁止硬编码平台路径 | 系统路径必须通过 XiYuanPaths 或 Rust platform/ 获取 |

### 2.3 模块约束

| 约束 | 说明 |
|------|------|
| 模块名唯一 | Lua basename 不能重复，Rust 模块同理 |
| 禁止空占位 | 不能存在空模块或 10 行以内的简化版 |
| 禁止编译产物 | *.luac, *.out 等不得提交 |

---

## 第三章：已迁移至 Rust 的模块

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
| 邮件协议 | `rust/src/protocol/` | IMAP/SMTP/POP3 |
| 平台抽象 | `rust/src/platform/` | FS/路径/桌面/环境 |
| 配置管理 | `rust/src/config/` | TOML 配置 |
| 日志系统 | `rust/src/log/` | tracing + 文件轮转 |
| MBOX 解析 | `rust/src/mbox/` | Unix MBOX 格式 |
| Maildir 存储 | `rust/src/maildir/` | Maildir 格式 |
| 搜索引擎 | `rust/src/storage/` | tantivy FTS |

Lua 侧通过 `require("ext.bindings.*")` 访问 Rust 原生功能。

---

## 第四章：已迁移至 Flutter 的模块

| 模块 | Flutter 位置 | 说明 |
|------|-------------|------|
| 国际化 | `flutter/lib/i18n/` | AppLocalizations + 11 ARB 文件 |
| 插件商店 | `flutter/lib/services/plugin_store_service.dart` | 插件商店状态管理 |
| 模板引擎 | `flutter/lib/template/` | TemplateEngine + Widget |

---

## 第五章：开发规范

### 5.1 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀, PascalCase | `XiYuanConfig.lua` |
| Lua 变量 | snake_case | `local mail_count = 0` |
| Rust 模块 | snake_case | `lua_host.rs` |
| Rust 函数 | snake_case | `pub fn load_config()` |
| 测试文件 | test_ 前缀 | `test_config.lua` |

### 5.2 代码注释规范

> 详见 [docs/CODE_COMMENT_SPEC.md](./docs/CODE_COMMENT_SPEC.md)

| 位置 | 语言要求 | 格式 |
|------|----------|------|
| 模块头部 | 中英双语 | `--[[ 模块描述 @en description ]]` |
| 函数声明 | 中英双语 | `--- 描述 @en description` |
| 函数参数 | 中英双语 | `@param name type 描述 @en description` |
| 复杂逻辑 | 中文优先 | `-- 业务逻辑说明` |
| TODO/FIX | 中英双语 | `-- TODO: 描述 @en description` |

注释覆盖率目标: 100%（当前已达成）。

### 5.3 提交信息格式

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
cargo test           # Rust 测试 (291)
cargo clippy         # Lint
cargo fmt --check    # 格式检查

make test            # Lua 测试
make benchmark       # 性能基准测试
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
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 (81 个术语) |
| [MIGRATION_PLAN.md](./MIGRATION_PLAN.md) | V3.5.2 Lua→Rust/Flutter 迁移计划 |
| [CHANGELOG.md](./CHANGELOG.md) | 完整版本变更历史 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 架构详解 |
| [docs/API.md](./docs/API.md) | Lua + Rust API 参考 |
| [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md) | 组件规格 |
| [docs/CODE_COMMENT_SPEC.md](./docs/CODE_COMMENT_SPEC.md) | 代码注释规范 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |

---

## Agent Skills

### Issue tracker

议题和 PRD 通过 GitHub Issues 管理，使用 `gh` CLI 操作。详见 `docs/agents/issue-tracker.md`。

### Triage labels

使用自定义标签映射：`needs-triage` / `needs-info` / `ready-for-XiYuan` / `ready-for-mingwei` / `wontfix`。详见 `docs/agents/triage-labels.md`。

### Domain docs

单一上下文布局 — `CONTEXT.md` + `docs/adr/` 位于仓库根目录。详见 `docs/agents/domain.md`。

---

**最后更新**: 2026-05-26 CST
