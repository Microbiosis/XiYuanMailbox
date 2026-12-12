# CLAUDE.md — XiYuan Mailbox (汐源邮箱) V3.5.3 "Pearl"

> AI 代理快速参考。详细规范见 [AGENTS.md](./AGENTS.md)（规范正本）。
> 最后核对：2026-12-12（依据：`git ls-files`、仓库源码）　文档状态见 [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md)

## 项目本质

跨平台原生桌面邮件客户端。双层架构：**Rust 宿主 → Flutter UI**。

## 关键路径

| 层 | 位置 | 入口 |
|-----|------|------|
| Rust 宿主 | `rust/src/` (107 .rs 文件) | `main.rs` → `lib.rs` |
| Flutter UI | `flutter/lib/` (76 .dart 文件) | `main.dart` → `app.dart` |

## 硬约束（不可违反）

1. **Flutter 永远不直连底层** — 必经 Rust 和 flutter_rust_bridge
2. **入口是 Rust main.rs** — 不是 Flutter
3. **Rust 工具链 1.100.1** — 锁定在 `rust/rust-toolchain.toml`
4. **禁止硬编码平台路径** — 系统路径必须通过 `platform/` 模块
5. **模块名唯一性** — Rust 模块名不能重复

## Rust 模块一览

| 模块 | Rust 位置 | 说明 |
|------|-----------|------|
| MIME 编解码 | `rust/src/mime/` | 解析/编码/组装 |
| 拼写检查 | `rust/src/spell/` | 词典 + 建议 |
| E2EE 密钥管理 | `rust/src/crypto/` | 密钥派生/存储 |
| E2EE 协议 | `rust/src/e2ee/` | 加密/解密协议 |
| 规则引擎 | `rust/src/rule/` | 条件匹配/执行 |
| 离线队列 | `rust/src/offline/` | 离线操作缓存 |
| 清理向导 | `rust/src/cleanup/` | 存储清理 |
| WebDAV | `rust/src/webdav/` | 多端同步 |
| 平台抽象 | `rust/src/platform/` | 跨平台系统调用 |
| 配置管理 | `rust/src/config/` | TOML 配置 |
| 日志系统 | `rust/src/log/` | 日志 + 轮转 |
| MBOX 解析 | `rust/src/mbox/` | Unix MBOX 格式 |
| Maildir 存储 | `rust/src/maildir/` | Maildir++ 格式 |
| 搜索引擎 | `rust/src/storage/` | redb KV + Tantivy 全文 |
| WASM 插件 | `rust/src/wasm/` | wasmtime 运行时 + 权限沙箱 + 功能键 |
| 插件仓库 | `rust/src/plugin_registry.rs` | GitHub Release 发现/安装/更新检测 |
| 事件总线 | `rust/src/event_bus.rs` | broadcast 多消费者（17 种事件） |
| 邮件协议 | `rust/src/protocol/` | IMAP/SMTP/POP3 + IDLE 推送 |
| AI 客户端 | `rust/src/ai.rs` | Ollama/OpenAI |
| 桥接 API | `rust/src/api/` | Flutter ↔ Rust 接口，按域拆分为 20 个文件 |
| 安全哨兵 | `rust/src/sentinel.rs` | 登录失败锁定 + 发送限流（ADR-0014） |
| HTTP 客户端 | `rust/src/net/` | 统一 HTTP 封装 |
| 模板引擎 | `rust/src/template/` | Mustache-like（变量/条件/迭代/局部模板） |

## Flutter 模块

| 模块 | Flutter 位置 | 说明 |
|------|-------------|------|
| 国际化 | `flutter/lib/i18n/` | AppLocalizations (Dart 硬编码) |
| 插件商店 | `flutter/lib/services/plugin_store_service.dart` | 插件市场 |
| 模板引擎 | `flutter/lib/template/` | TemplateEditorWidget（实时预览） |

## 设计系统

三层令牌架构：`AppColors`（原始）→ `SemanticTokens`（语义）→ `ComponentTokens`（组件）
详见 [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md)

## 构建与测试

```bash
cd rust
cargo build --release          # 构建
cargo test                                  # Rust 测试 (243 个)
cargo clippy --all-targets -- -D warnings   # Lint（CI 门禁）
cargo fmt --check                           # 格式检查
```

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Rust 模块 | snake_case | `plugin_loader.rs` |
| Rust 函数 | snake_case | `pub fn load_config()` |
| 测试函数 | test_ 前缀 | `test_parse_date` |

## 提交信息格式

```
<类型>(<范围>): <描述>
```

类型: feat / fix / docs / style / refactor / test / chore
范围: 模块名 (如 mime, spell, crypto, rule, e2ee, offline, cleanup, config, log)

## 重要文档

| 文档 | 内容 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 (60 个术语) |
| [AGENTS.md](./AGENTS.md) | 完整开发规范 (8 章) |
| [CHANGELOG.md](./CHANGELOG.md) | 完整版本变更历史 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 双层架构详解 |
| [docs/API.md](./docs/API.md) | Rust API 参考 |
| [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md) | 15 组件规格 + 4 状态模式 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |
| [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md) | 文档清单与正本对照 |
