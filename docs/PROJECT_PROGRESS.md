# XiYuan Mailbox V3.5.3 "Pearl" — 项目进度快照

> 检测时间：2026-12-12
> 依据：`git ls-files`、仓库源码、Rust 1.100.1 下 `cargo fmt --check` / `cargo clippy --all-targets -- -D warnings` / `cargo test` 实跑
> 文档状态见 [DOC_INVENTORY.md](./DOC_INVENTORY.md)；未发布改动见 [CHANGELOG.md](../CHANGELOG.md)

---

## 代码规模

| 指标 | 数值 |
|------|------|
| Rust 源文件 | 107（`rust/src/`，含 `frb_generated.rs`） |
| Rust 子模块目录 | 23 |
| 桥接 API 文件 | 20（`rust/src/api/`） |
| Flutter 源文件 | 76（`flutter/lib/`，含 `frb_generated*.dart`） |
| Flutter 测试文件 | 8（`flutter/test/`） |
| Rust 测试 | 243（235 单元 + 8 集成） |
| 工具链 | Rust 1.100.1（`rust/rust-toolchain.toml` 锁定） |

---

## 双层架构

```
Flutter UI (76 .dart)  ──flutter_rust_bridge──►  Rust 宿主 (107 .rs)
```

- **Flutter 永远不直连外部** — 必经 Rust 与 flutter_rust_bridge
- **入口是 Rust `main.rs`** — 二进制名 `xiyuan`，库名 `xiyuan_core`

---

## Rust 模块清单

| 模块 | 路径 | 说明 |
|------|------|------|
| 桥接 API | `rust/src/api/` | Flutter ↔ Rust 接口，按域拆分 20 个文件 |
| 邮件协议 | `rust/src/protocol/` | IMAP/SMTP/POP3 + IDLE 推送 |
| MIME 编解码 | `rust/src/mime/` | Base64/QP/解析/组装 |
| 邮件模型与解析 | `rust/src/mail/` | 数据模型、地址解析、回复转发 |
| 存储与检索 | `rust/src/storage/` | redb KV + Tantivy FTS |
| 安全哨兵 | `rust/src/sentinel.rs` | 登录失败锁定 + 发送限流（ADR-0014） |
| HTTP 客户端 | `rust/src/net/` | 统一 HTTP 封装 |
| E2EE 密钥管理 | `rust/src/crypto/` | AES-256-GCM 密钥存储 |
| E2EE 协议 | `rust/src/e2ee/` | 端到端加密会话 |
| OpenPGP | `rust/src/pgp.rs` | 密钥生成、加解密、签名验证 |
| 加密保险库 | `rust/src/vault.rs` | BYOK 密钥派生 |
| 规则引擎 | `rust/src/rule/` | 匹配器 + 执行引擎 |
| 拼写检查 | `rust/src/spell/` | 字典/纠错/建议 |
| 离线队列 | `rust/src/offline/` | 离线操作暂存 |
| 清理向导 | `rust/src/cleanup/` | 数据清理 |
| WebDAV | `rust/src/webdav/` | 多端配置同步 |
| WASM 插件 | `rust/src/wasm/` | wasmtime 48 运行时 + 权限沙箱 + 功能键 |
| 插件仓库 | `rust/src/plugin_registry.rs` | GitHub Release 发现/安装/更新检测 |
| 事件总线 | `rust/src/event_bus.rs` | broadcast 多消费者（17 种事件） |
| AI 客户端 | `rust/src/ai.rs` | Ollama/OpenAI |
| 模板引擎 | `rust/src/template/` | Mustache-like 模板 |
| 平台抽象 | `rust/src/platform/` | FS/路径/桌面/环境 |
| 配置管理 | `rust/src/config/` | TOML 配置 |
| 日志系统 | `rust/src/log/` | tracing + 文件轮转 |
| MBOX / Maildir | `rust/src/mbox/`、`rust/src/maildir/` | 本地邮件格式 |
| 导入 / 导出 | `rust/src/import/`、`rust/src/export/` | CSV/VCF/ICS/EML/MBOX |

---

## Flutter 结构

| 目录 | 内容 |
|------|------|
| `bridge/` | `api.dart` + `api/`（19）+ `frb_generated*.dart` + `lib.dart` |
| `pages/` | 7 个顶层页面 + `mail_detail/widgets/`（8）+ `plugins/`（12）+ `settings/`（3） |
| `services/` | 9 个状态管理服务（含 `sentinel_service.dart`） |
| `widgets/` | 5 个组件（含 `sentinel_banner.dart`） |
| `utils/` | 3 个工具（断点、格式化、HTML 净化） |
| `i18n/` | `AppLocalizations`（Dart 硬编码，仓库内无 `.arb`） |
| `tokens/`、`template/` | 设计令牌、模板编辑器 |

---

## 测试与门禁（2026-12-12 实跑）

| 检查 | 结果 |
|------|------|
| `cargo fmt --check` | 通过 |
| `cargo clippy --all-targets -- -D warnings` | 通过 |
| `cargo test` | 243 通过 / 0 失败 |
| Flutter 测试 | 未在本机执行（`flutter` 不在 PATH） |

已知告警：cargo 1.100.1 的清单 lint 提示 `include_dir` 依赖未被使用（仅注释提及），不阻断构建。

---

## 迁移完成状态

Lua 逻辑层已完全移除，当前为纯 Rust 宿主 + Flutter UI 双层架构；未发布的优化改动（API 与页面拆分、Sentinel、HTTP 统一封装、锁中毒恢复、依赖升级、工具链 1.100.1）记录在 [CHANGELOG.md](../CHANGELOG.md) 的「未发布」章节。
