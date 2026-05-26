# XiYuan Mailbox V3.5.2 "Pearl"

> 汐源邮箱 — 跨平台原生桌面邮件客户端
> **架构**: Rust 宿主 → Lua 5.5 逻辑层 → Flutter UI

## 项目状态

| 指标 | 值 |
|------|-----|
| Rust 源文件 | 89 |
| Lua 源文件 | 32 |
| Rust 测试 | 291 通过（285 lib + 6 integration） |
| 工具链 | Rust 1.95 (rust-toolchain.toml 锁定) |

## 架构

三层架构，严格单向依赖：

```
Flutter UI  ──flutter_rust_bridge──►  Rust 宿主  ──mlua──►  Lua 5.5 逻辑层
```

- **Flutter 永远不直连 Lua** — 必经 Rust
- **Lua VM 不跨线程共享** — 通过 VmPool 管理
- **入口是 Rust main.rs** — 不是 Lua，不是 Flutter

## 技术栈

| 层 | 技术 |
|----|------|
| 宿主 | Rust 1.95, Tokio, mlua 0.11 |
| 逻辑 | Lua 5.5 (内嵌, 32 个模块) |
| UI | Flutter (flutter_rust_bridge 2.12) |
| 数据库 | redb (KV) + tantivy (全文检索) |
| TLS | rustls 0.23 + RustCrypto (纯 Rust, 无 native-tls/ring) |
| 邮件协议 | IMAP/SMTP/POP3 (Rust), WebDAV (Rust) |
| 加密 | AES-256-GCM, SHA2, HMAC, OpenPGP, E2EE |

## 已迁移至 Rust 的模块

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

## Lua 模块 (32 个)

| 目录 | 模块数 | 职责 |
|------|--------|------|
| `core/` | 7 | Config, Log, JSON, Paths, Strings, Utils |
| `crypto/` | 5 | Base64, CryptoUtils, TLS, OAuth |
| `io/` | 4 | EML/Mbox 解析, 导入导出 |
| `search/` | 3 | 搜索引擎 (委托 ext.bindings.db) |
| `service/` | 7 | Account, Filter, Sync, Queue, BatchOp, Scheduler |
| `storage/` | 2 | Maildir 存储 |
| `template/` | 2 | 模板引擎 |
| `test/` | 1 | 测试框架 |

所有 Lua 模块通过 `require("ext.bindings.*")` 访问 Rust 原生功能，`package.preloaded` 注册消除文件系统依赖。

## 构建

```bash
# 构建
cd rust && cargo build --release

# 测试
cargo test           # Rust 测试 (291)
make test            # Lua 测试

# 代码检查
cargo clippy
cargo fmt --check
```

## 目录结构

```
XiYuanMailbox/
├── rust/              # Rust 宿主 (89 .rs 文件)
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
│       └── ...        # 14 个子模块
├── src/xiyan/         # Lua 逻辑层 (32 .lua 文件)
├── flutter/           # Flutter UI (Dart)
├── tests/             # 测试
├── themes/            # 主题 (7 套)
├── config/            # 运行时配置
├── docs/              # 文档
└── scripts/           # 开发脚本
```

## 核心特性

- **端到端加密** — OpenPGP + E2EE
- **多端同步** — WebDAV 配置同步
- **跨平台** — Linux / macOS / Windows / Android
- **离线支持** — 操作暂存 + 自动重试
- **导入导出** — CSV/VCF/ICS/EML/Mbox
- **全文搜索** — tantivy FTS 引擎
- **插件系统** — Lua 沙箱 + manifest 权限控制
- **AI 集成** — Ollama / OpenAI 兼容 API

## 相关文档

| 文档 | 说明 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 |
| [AGENTS.md](./AGENTS.md) | 开发规范 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 架构详解 |
| [docs/API.md](./docs/API.md) | API 参考 |
| [CHANGELOG.md](./CHANGELOG.md) | 版本变更 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |

## 许可证

AGPLv3
