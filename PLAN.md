# XiYuan Mailbox V3.5.2 "Pearl" — 当前状态与后续规划

## 当前状态

| 层 | 完成度 | 说明 |
|----|--------|------|
| Rust 宿主 | ~95% | 94 个模块, 核心功能完整 |
| Flutter UI | ~70% | 邮件核心流程可用, 更多页面待完善 |
| 设计系统 | 完成 | 三层令牌架构 + 组件规格文档 |

## 已完成 (V3.5.2)

- [x] Lua 逻辑层完全移除（~60,000 行），切换为纯 Rust 双层架构
- [x] WASM 插件运行时实现（wasmtime + 沙箱 + 10 个宿主函数）
- [x] 存储引擎: redb KV + Tantivy 全文搜索（替代 SQLite）
- [x] 所有模块注释、文档全面更新，去除 Lua 引用
- [x] 设计系统: 三层令牌 + ComponentTokens + COMPONENT_SPECS.md

## 待完成

### P0 — 打通 Flutter ↔ Rust 链路
- [ ] 执行 `flutter_rust_bridge_codegen generate`
- [ ] Flutter `MailService` 连接 Rust 真实数据
- [ ] 验证收件箱 → 邮件详情 → 写邮件完整流程

### P1 — Flutter UI 功能补全
- [ ] 邮件详情页完整实现 (附件/标签/星标)
- [ ] PixelCanvas 对接 Rust TextureRegistry
- [ ] TemplateEditorWidget 集成到设置页
- [ ] PluginStoreService stub 方法实现 (togglePlugin/uninstallPlugin)

### P2 — 跨平台验证
- [ ] Android APK 构建验证
- [ ] Linux ARM64 交叉编译验证
- [ ] macOS 构建验证

## 架构原则（不可妥协）

1. **Flutter 永远不直连外部** — 必经 Rust 和 flutter_rust_bridge
2. **入口是 Rust main.rs** — 不是 Flutter
3. **Rust 工具链 1.95** — 锁定在 `rust/rust-toolchain.toml`
4. **纯 Rust TLS** — 使用 rustls + RustCrypto，禁止 native-tls/ring

## 依赖版本

```toml
wasmtime = "32"
redb = "2"
tantivy = "0.22"
toml = "0.8"
sha2 = "0.11"
hmac = "0.13"
pbkdf2 = "0.13"
base64 = "0.22"
hex = "0.4"
flutter_rust_bridge = { version = "2", optional = true }
```

Rust 工具链：`1.95`（`rust-toolchain.toml`）
