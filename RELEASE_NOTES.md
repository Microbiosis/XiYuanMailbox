# XiYuan Mailbox V3.5.3 "Pearl" 发布说明

> **历史记录**（核对 2026-12-12）：本文档是 V3.5.3 / V3.5.2 发布时的说明，测试数等数字为当时状态，不代表现状；未发布改动见 [CHANGELOG.md](./CHANGELOG.md)。
> **现状入口**：[README.md](./README.md)、[docs/DOC_INVENTORY.md](./docs/DOC_INVENTORY.md)

**发布日期**: 2026-06-01
**代号**: Pearl (珍珠)
**版本**: 3.5.3

---

## 重要更新

### IMAP IDLE 推送
- `protocol/imap/idle.rs`，后台独立线程长连接，RFC 2177 合规（29 分钟超时）
- 新邮件通过 EventBus 广播 `MailReceived` 事件

### 插件功能键
- `manifest.rs` 新增 `ActionDecl`（`[[actions]]` 声明），插件可在邮件详情页/撰写页/工具栏注册自定义按钮
- 插件生命周期 API：`api_plugin_list`/`api_plugin_uninstall`/`api_plugin_enable`/`api_plugin_disable`

### 插件仓库管理
- `plugin_registry.rs`，GitHub Release 资产直下（非 ZIP 全量下载），版本 tag 比对更新检测

### 模板引擎
- `rust/src/template/mod.rs` 完整 Mustache-like 引擎
- 支持 `{{var}}`/`{{{raw}}}`/`{{#if}}`/`{{#each}}`/`{{else}}`/`{{>partial}}`/`{{!-- comment --}}`

### WASM 安全加固
- 写缓冲区溢出修复、Fuel 盲区修复、主机函数权限校验、内部键过滤
- `api_plugin_call_action` 五层安全链

---

## 升级指南

### 从 V3.5.2 升级

- **安装方式**：`cd rust && cargo build --release`
- **测试**：`cargo test`（214 个 Rust 测试）
- **配置兼容**：`XiYuan.toml` 格式不变

---

---

# XiYuan Mailbox V3.5.2 "Pearl" 发布说明

**发布日期**: 2026-05-23
**代号**: Pearl (珍珠)
**版本**: 3.5.2

---

## 重要更新

### 双层架构

Rust 宿主 → Flutter UI 双层架构全面稳定：

- **Rust 宿主** 接管全部核心模块：MIME、拼写检查、E2EE 密钥/协议、规则引擎、离线队列、清理向导、WebDAV、平台抽象、配置管理、日志、MBOX 解析、Maildir 存储、搜索引擎、WASM 插件运行时
- **Flutter UI** 接管国际化、插件商店、模板引擎
- **Lua 逻辑层** 已完全移除，架构从三层简化为双层

### WASM 插件系统

- wasmtime 运行时 + 线性内存沙箱
- 10 个宿主函数（日志/配置/事件/邮件/工具）
- 权限白名单 + 风险评估

### Rust 工具链锁定

- 锁定 Rust 1.100.1 (`rust/rust-toolchain.toml`)
- `cargo build --release` 一键构建

### 设计系统

三层令牌架构：`AppColors`（原始）→ `SemanticTokens`（语义）→ `ComponentTokens`（组件）

---

## 升级指南

### 从 v3.4.0 升级

- **安装方式**：`cd rust && cargo build --release`
- **入口**：`cargo run` 或 Flutter 启动
- **测试**：`cargo test`（214 个测试）
- **配置兼容**：`XiYuan.toml` 格式不变

---

*XiYuan Mailbox Team*
*2026年6月*
