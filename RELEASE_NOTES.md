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

- 锁定 Rust 1.95 (`rust/rust-toolchain.toml`)
- `cargo build --release` 一键构建

### 设计系统

三层令牌架构：`AppColors`（原始）→ `SemanticTokens`（语义）→ `ComponentTokens`（组件）

---

## 升级指南

### 从 v3.4.0 升级

- **安装方式**：`cd rust && cargo build --release`
- **入口**：`cargo run` 或 Flutter 启动
- **测试**：`cargo test`（Rust 180 个测试）
- **配置兼容**：`XiYuan.toml` 格式不变

---

## 已迁移模块

| 模块 | 目标 | 状态 |
|------|------|------|
| MIME 编解码 | Rust | ✅ |
| 拼写检查 | Rust | ✅ |
| E2EE 密钥/协议 | Rust | ✅ |
| 规则引擎 | Rust | ✅ |
| 离线队列 | Rust | ✅ |
| 清理向导 | Rust | ✅ |
| WebDAV | Rust | ✅ |
| 平台抽象 | Rust | ✅ |
| 配置管理 | Rust | ✅ |
| 日志系统 | Rust | ✅ |
| MBOX 解析 | Rust | ✅ |
| Maildir 存储 | Rust | ✅ |
| 搜索引擎 | Rust (tantivy) | ✅ |
| WASM 插件 | Rust (wasmtime) | ✅ |
| 国际化 | Flutter | ✅ |
| 插件商店 | Flutter | ✅ |
| 模板引擎 | Flutter | ✅ |

---

*XiYuan Mailbox Team*
*2026年5月*
