# CLAUDE.md — XiYuan Mailbox (汐源邮箱) V3.5.2 "Pearl"

> AI 代理快速参考。详细规范见 [AGENTS.md](./AGENTS.md)。

## 项目本质

跨平台原生桌面邮件客户端。三层架构：**Rust 宿主 → Lua 5.5 逻辑层 → Flutter UI**。

## 关键路径

| 层 | 位置 | 入口 |
|-----|------|------|
| Rust 宿主 | `rust/src/` (94 .rs 文件) | `main.rs` → `lib.rs` → `lua_host.rs` |
| Lua 垫片 | `src/xiyan/` (6 .lua 文件, 238 行) | `init.lua` → 5 个聚合垫片 |
| Flutter UI | `flutter/lib/` (29 .dart 文件) | `main.dart` → `app.dart` |

## 硬约束（不可违反）

1. **Flutter 永远不直连 Lua** — 必经 Rust 和 flutter_rust_bridge
2. **Lua VM 不跨线程共享** — 通过 VmPool 管理
3. **入口是 Rust main.rs** — 不是 Lua，不是 Flutter
4. **Rust 工具链 1.95** — 锁定在 `rust/rust-toolchain.toml`
5. **禁止裸 os.execute / io.popen("uname")** — 平台检测必须通过 `XiYuanPlatform`
6. **禁止硬编码平台路径** — 系统路径必须通过 `XiYuanPaths` 或 Rust `platform/`
7. **模块名唯一性** — Lua basename 不能重复，Rust 模块同理

## 已迁移至 Rust 的模块（Lua 侧仅保留桥接）

| 模块 | Rust 位置 | 状态 |
|------|-----------|------|
| MIME 编解码 | `rust/src/mime/` | ✅ 完成 |
| 拼写检查 | `rust/src/spell/` | ✅ 完成 |
| E2EE 密钥管理 | `rust/src/crypto/` | ✅ 完成 |
| E2EE 协议 | `rust/src/e2ee/` | ✅ 完成 |
| 规则引擎 | `rust/src/rule/` | ✅ 完成 |
| 离线队列 | `rust/src/offline/` | ✅ 完成 |
| 清理向导 | `rust/src/cleanup/` | ✅ 完成 |
| WebDAV | `rust/src/webdav/` | ✅ 完成 |
| 平台抽象 | `rust/src/platform/` | ✅ 完成 |
| 配置管理 | `rust/src/config/` | ✅ 完成 |
| 日志系统 | `rust/src/log/` | ✅ 完成 |
| MBOX 解析 | `rust/src/mbox/` | ✅ 完成 |
| Maildir 存储 | `rust/src/maildir/` | ✅ 完成 |
| 搜索引擎 | `rust/src/storage/` (tantivy) | ✅ 完成 |

## 已迁移至 Flutter 的模块

| 模块 | Flutter 位置 | 状态 |
|------|-------------|------|
| 国际化 | `flutter/lib/i18n/` (AppLocalizations + 11 ARB) | ✅ 完成 |
| 插件商店 | `flutter/lib/services/plugin_store_service.dart` | ✅ 完成 |
| 模板引擎 | `flutter/lib/template/` | ✅ 完成 |

## 设计系统

三层令牌架构：`AppColors`（原始）→ `SemanticTokens`（语义）→ `ComponentTokens`（组件）
详见 [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md)

## 构建与测试

```bash
cd rust
cargo build --release          # 构建
cargo test                     # Rust 测试
cargo clippy                   # Lint
cargo fmt --check              # 格式检查
```

```bash
make test                      # Lua 侧测试
make benchmark                 # 性能基准测试
```

## 命名规范

| 类型 | 规范 | 示例 |
|------|------|------|
| Lua 模块 | XiYuan 前缀, PascalCase | `XiYuanConfig.lua` |
| Lua 变量 | snake_case | `local mail_count = 0` |
| Rust 模块 | snake_case | `lua_host.rs` |
| Rust 函数 | snake_case | `pub fn load_config()` |
| 测试文件 | test_ 前缀 | `test_config.lua` |

## 提交信息格式

```
<类型>(<范围>): <描述>
```

类型: feat / fix / docs / style / refactor / test / chore
范围: 模块名 (如 mime, spell, crypto, rule, e2ee, offline, cleanup, config, log)

## 重要文档

| 文档 | 内容 |
|------|------|
| [CONTEXT.md](./CONTEXT.md) | 领域术语表 (81 个术语) |
| [AGENTS.md](./AGENTS.md) | 完整开发规范 (10 章) |
| [MIGRATION_PLAN.md](./MIGRATION_PLAN.md) | V3.5.2 Lua→Rust/Flutter 迁移计划 |
| [CHANGELOG.md](./CHANGELOG.md) | 完整版本变更历史 |
| [docs/ARCHITECTURE.md](./docs/ARCHITECTURE.md) | 7 层架构详解 |
| [docs/API.md](./docs/API.md) | Lua + Rust API 参考 |
| [docs/COMPONENT_SPECS.md](./docs/COMPONENT_SPECS.md) | 15 组件规格 + 4 状态模式 |
| [docs/adr/](./docs/adr/) | 架构决策记录 |
