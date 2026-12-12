# XiYuan Mailbox V3.5.3 "Pearl" — 当前状态与后续规划

> 最后核对：2026-12-12（依据：`rust/Cargo.toml`、`flutter/pubspec.yaml`、`git ls-files`；文档状态见 [docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md)）

## 当前状态

| 层 | 完成度 | 说明 |
|----|--------|------|
| Rust 宿主 | ~95% | 107 个 .rs 文件, 核心功能完整 |
| Flutter UI | ~70% | 邮件核心流程可用, 更多页面待完善 |
| 设计系统 | 完成 | 三层令牌架构 + 组件规格文档 |

## 已完成 (V3.5.3)

- [x] IMAP IDLE 推送（RFC 2177）
- [x] HTML 邮件渲染（`body_html`/`body_text` 双字段）
- [x] 模板引擎（Mustache-like，16 个测试）
- [x] 插件功能键 + 生命周期 API
- [x] 插件仓库管理（GitHub Release 发现/更新）
- [x] WASM 安全加固（五层安全链）
- [x] MoonBit WASM 插件 SDK

## 已完成 (V3.5.2)

- [x] Lua 逻辑层完全移除（~60,000 行），切换为纯 Rust 双层架构
- [x] WASM 插件运行时实现（wasmtime + 沙箱 + 10 个宿主函数）
- [x] 存储引擎: redb KV + Tantivy 全文搜索（替代 SQLite）
- [x] 所有模块注释、文档全面更新，去除 Lua 引用
- [x] 设计系统: 三层令牌 + ComponentTokens + COMPONENT_SPECS.md

## 待完成

### P0 — 打通 Flutter ↔ Rust 链路
- [x] 执行 `flutter_rust_bridge_codegen generate`（2026-12-12 核对：生成代码已入库，见 `flutter/lib/bridge/frb_generated.dart` 与 `flutter/lib/bridge/api/`）
- [ ] Flutter `MailService` 连接 Rust 真实数据（需按实际运行验证）
- [ ] 验证收件箱 → 邮件详情 → 写邮件完整流程（需按实际运行验证）

### P1 — Flutter UI 功能补全
- [ ] 邮件详情页完整实现 (附件/标签/星标)
- [ ] PixelCanvas 对接 Rust TextureRegistry
- [ ] TemplateEditorWidget 集成到设置页
- [ ] PluginStoreService stub 方法实现 (togglePlugin/uninstallPlugin)

### P2 — 跨平台验证
- [ ] Android APK 构建验证
- [ ] Linux ARM64 交叉编译验证
- [ ] macOS 构建验证

## 依赖升级计划

### 已完成

- [x] 安全补丁：rustls-native-certs 0.8.4、uuid 1.23.2
- [x] rand 统一：移除 `rand08` 别名，统一为 `rand = "0.8"`
- [x] Rust 全量 patch 更新（29 个依赖）
- [x] Flutter：flutter_widget_from_html_core 0.15.2 → 0.17.2
- [x] flutter_rust_bridge：曾放宽为 `2.12`，2026-12-12 核对已回到 `=2.12.0` 精确锁定
- [x] 工具链：Rust 1.95.0 → **1.100.1**（`rust/rust-toolchain.toml` + CI `RUST_VERSION`），并修复 1.100.1 新增 Clippy lint 3 处
- [x] 依赖大版本：wasmtime 45 → 48、zip 2 → 3、mail-parser 0.9 → 0.11、pgp 0.19 → 0.22、aes-gcm 0.10 → 0.11

### 部分完成 — RustCrypto 生态整体升级

2026-12-12 核对：`aes-gcm` 已升到 0.11.0（`rust/Cargo.toml`），但 `rand` 仍停留在 0.8（`rand_core` 多版本共存），统一 rand 版本仍待上游稳定。

| Crate | 当前 | 目标 | 状态 |
|-------|------|------|------|
| `aes-gcm` | 0.11.0 | 0.11.0 | ✅ 已完成 |
| `aead` | 随 aes-gcm 0.11 | 0.6 | ✅ 已完成 |
| `cipher` | 随 aes-gcm 0.11 | 0.5 | ✅ 已完成 |
| `rand` | 0.8 | 0.10 | 待 RustCrypto 稳定后统一 |
| `rand_core` | 多版本共存 | 0.10 | 待 RustCrypto 稳定后统一 |

**触发条件**：`rand` 新生态稳定且可与现有依赖共存
**改动范围**：`vault.rs`、`crypto/keystore.rs`、`lib.rs`、`offline/queue.rs`、`pgp.rs`
**工作量**：1-2 天

### 待执行 — 高风险升级

| 依赖 | 当前 | 目标 | 改动范围 | 工作量 |
|------|------|------|----------|--------|
| `imap` | 3.0.0-alpha.15 | 3.0.0 稳定版 | `protocol/imap/` | 3-5 天 |
| `mail-parser` | 0.11 | — | `mime/eml.rs`、`mail/` | ✅ 已完成 |
| `wasmtime` | 48 | — | `wasm/` 全部模块 | ✅ 已完成 |
| `zip` | 3 | — | `plugin_loader.rs` | ✅ 已完成 |
| `pgp` | 0.22 | — | `pgp.rs`、`e2ee/` | ✅ 已完成 |

### TLS 后端决策

`rustls-rustcrypto 0.0.2-alpha` 是项目 TLS 根基。选项：

| 方案 | 说明 | 工作量 | 风险 |
|------|------|--------|------|
| A. 继续 alpha | 等上游稳定 | 0 | 低 |
| B. 换 `ring` 后端 | 最成熟，违反纯 Rust 原则 | 1 天 | 低 |
| C. 换 `aws-lc-rs` | AWS 维护，引入 C 依赖 | 2 天 | 中 |

**建议**：暂选 A，等上游稳定再决策。

## 架构原则（不可妥协）

1. **Flutter 永远不直连外部** — 必经 Rust 和 flutter_rust_bridge
2. **入口是 Rust main.rs** — 不是 Flutter
3. **Rust 工具链 1.100.1** — 锁定在 `rust/rust-toolchain.toml`
4. **纯 Rust TLS** — 使用 rustls + RustCrypto，禁止 native-tls/ring
