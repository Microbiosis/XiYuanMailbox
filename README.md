# XiYuan Mailbox V3.5.3 "Pearl"

> 汐源邮箱 — 跨平台原生桌面邮件客户端
> **架构**: Rust 宿主 → Flutter UI
> 最后核对：2026-12-12（依据：`git ls-files`、仓库源码、Rust 1.100.1 下 `cargo fmt --check` / `cargo clippy --all-targets -- -D warnings` / `cargo test` 实跑；文档状态见 [docs/DOC_INVENTORY.md](docs/DOC_INVENTORY.md)）

## 项目状态

| 指标 | 值 |
|------|-----|
| Rust 源文件 | 107（`rust/src/`，含 `frb_generated.rs`） |
| Flutter 源文件 | 76（`flutter/lib/`，含 `frb_generated*.dart`） |
| Rust 测试 | 243（235 单元 + 8 集成） |
| Flutter 测试文件 | 8（`flutter/test/`） |
| 工具链 | Rust 1.100.1（`rust-toolchain.toml` 锁定） |

尚未发布的优化改动记录在 [CHANGELOG.md](./CHANGELOG.md) 的「未发布」章节。

## 架构

双层架构，严格单向依赖：

```
Flutter UI  ──flutter_rust_bridge──►  Rust 宿主
```

- **Flutter 永远不直连外部** — 必经 Rust
- **入口是 Rust main.rs** — 不是 Flutter
- **插件系统** — WASM 沙箱 (wasmtime) + 权限校验

## 技术栈

| 层 | 技术 |
|----|------|
| 宿主 | Rust 1.100.1, Tokio, wasmtime 48 |
| UI | Flutter (flutter_rust_bridge 2.12) |
| 数据库 | redb 4 (KV) + tantivy 0.26 (全文检索) |
| TLS | rustls 0.23 (运行时 provider: rustls-rustcrypto；ring 作为传递依赖保留但不在代码路径上) |
| 邮件协议 | IMAP/SMTP/POP3 (Rust), WebDAV (Rust) |
| 加密 | AES-256-GCM (aes-gcm 0.11), SHA2, HMAC, OpenPGP (pgp 0.22), E2EE |

## Rust 模块

| 模块 | Rust 路径 | 说明 |
|------|-----------|------|
| 桥接 API | `rust/src/api/` | Flutter ↔ Rust 接口，按域拆分为 20 个文件 |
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
| 搜索引擎 | `rust/src/storage/` | redb KV + Tantivy FTS |
| 安全哨兵 | `rust/src/sentinel.rs` | 登录失败锁定 + 发送限流 |
| HTTP 客户端 | `rust/src/net/` | 统一 HTTP 封装 |
| WASM 插件 | `rust/src/wasm/` | wasmtime 运行时 + 权限沙箱 |
| 插件仓库 | `rust/src/plugin_registry.rs` | GitHub Release 发现/更新 |
| 事件总线 | `rust/src/event_bus.rs` | broadcast 多消费者 |
| AI 客户端 | `rust/src/ai.rs` | Ollama/OpenAI |
| 模板引擎 | `rust/src/template/` | Mustache-like 模板 |

## 构建

```bash
# 构建
cd rust && cargo build --release

# 测试
cargo test                                  # 243 个 Rust 测试

# 代码检查
cargo clippy --all-targets -- -D warnings
cargo fmt --check
```

Windows 发布构建与部署：

```powershell
.\build.bat     # 定位 ATL/MFC 后执行 flutter build windows --release
.\deploy.bat    # 构建并复制产物到 dist/release（可用 XIYUAN_DEPLOY_DIR 覆盖）
```

Makefile 目标：`make lint`（clippy + fmt + 锁 unwrap 审计）、`make flutter-windows`、`make rust-cross-all`（Linux x86_64/ARM64、RISC-V、Android ARM64）。

## 目录结构

```
XiYuanMailbox/
├── rust/              # Rust 宿主 (107 .rs 文件)
│   ├── Cargo.toml     # xiyuan-core 3.5.3
│   └── src/
│       ├── main.rs     # 二进制入口
│       ├── lib.rs      # 库入口
│       ├── api/        # Flutter 桥接 API
│       ├── protocol/   # IMAP/SMTP/POP3
│       ├── mime/       # MIME 编解码
│       ├── crypto/     # E2EE 密钥
│       ├── e2ee/       # E2EE 协议
│       ├── net/        # HTTP 封装
│       ├── sentinel.rs # 安全哨兵
│       ├── storage/    # redb + tantivy
│       ├── wasm/       # WASM 插件运行时
│       └── ...         # 共 23 个子模块目录
├── flutter/           # Flutter UI (Dart, 76 个源文件)
├── themes/            # 主题 (6 套)
├── config/            # 运行时配置（config/themes 另有 9 套）
├── docs/              # 文档
├── scripts/           # 开发脚本
├── build.bat          # Windows 发布构建
└── deploy.bat         # 构建 + 部署
```

## 核心特性

- **端到端加密** — OpenPGP + E2EE
- **多端同步** — WebDAV 配置同步
- **跨平台** — Linux / macOS / Windows / Android（各平台 × 架构的支持等级与依据见 [docs/PLATFORM_MATRIX.md](docs/PLATFORM_MATRIX.md)；CI 实际构建 Linux x86_64 / ARM64 与 Windows x86_64，macOS 与 Android 仅有配置、无 CI 覆盖）
- **离线支持** — 操作暂存 + 自动重试
- **导入导出** — CSV/VCF/ICS/EML/Mbox
- **全文搜索** — Tantivy FTS 引擎
- **插件系统** — WASM 沙箱 + 权限控制
- **AI 集成** — Ollama / OpenAI 兼容 API
- **安全哨兵** — 登录失败锁定 + 邮件发送限流

## 相关文档

| 文档 | 说明 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 |
| [AGENTS.md](./AGENTS.md) | 开发规范 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 架构详解 |
| [docs/API.md](./docs/API.md) | API 参考 |
| [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md) | 组件规格 |
| [CHANGELOG.md](./CHANGELOG.md) | 版本变更 |
| [docs/adr/](./docs/adr/) | 架构决策记录（含 [ADR-0014 安全哨兵](./docs/adr/0014-sentinel-security.md)） |
| [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md) | 文档清单与正本对照 |

## 许可证

AGPLv3
