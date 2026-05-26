# XiYuan Mailbox V3.5.2 "Pearl" — 当前状态与后续规划

## 当前状态

| 层 | 完成度 | 说明 |
|----|--------|------|
| Rust 宿主 | ~90% | 14 个已迁移模块, ext.bindings.config/ext.bindings.log/ext.bindings.mbox 等通过 require() 加载 |
| Lua 逻辑 | ~95% | 17 个子模块, 核心模块已转为薄封装 |
| Flutter UI | ~70% | i18n/插件商店/模板引擎已迁移, 邮件核心流程可用 |
| 设计系统 |  完成 | 三层令牌架构 + 组件规格文档 |

## 已完成 (V3.5.2)

- [x] Phase 1: 9 个 Lua 模块转为 Rust 薄封装，消除 ~4,700 行
- [x] Phase 2: Rust 新建 config/log/cryptoutils 模块
- [x] Phase 3: 4 个 UI 模块迁移到 Flutter
- [x] Phase 4: 删除 XiYuanGC + protocol/index.lua stub
- [x] 设计系统: 三层令牌 + ComponentTokens + COMPONENT_SPECS.md
- [x] 基准测试: config/log/template/crypto 四组

## 待完成

### P0 — 打通 Flutter ↔ Rust 链路
- [ ] 执行 `flutter_rust_bridge_codegen generate`
- [ ] Flutter `MailService` 连接 Rust 真实数据
- [ ] 验证收件箱 → 邮件详情 → 写邮件完整流程

### P1 — 剩余 Lua 模块迁移
| 模块 | 行数 | 目标 | 原因 |
|------|------|------|------|
| XiYuanConnectionPool | 555 | `rust/src/pool/` | tokio 异步连接池 |
| XiYuanEMLParser | 710 | `rust/src/mime/` 扩展 | mail-parser crate |
| XiYuanImporter | ~400 | `rust/src/import/` | CSV/VCF/ICS 解析 |

### P2 — Flutter UI 功能补全
- [ ] 邮件详情页完整实现 (附件/标签/星标)
- [ ] PixelCanvas 对接 Rust TextureRegistry
- [ ] TemplateEditorWidget 集成到设置页
- [ ] PluginStoreService stub 方法实现 (togglePlugin/uninstallPlugin)

### P3 — 跨平台验证
- [ ] Android APK 构建验证
- [ ] Linux ARM64 交叉编译验证
- [ ] macOS 构建验证

## 架构原则（不可妥协）

1. **Flutter 永远不直连 Lua** — 必经 Rust 和 flutter_rust_bridge
2. **Lua VM 不跨线程共享** — 通过 VmPool 管理
3. **入口是 Rust main.rs** — 不是 Lua，不是 Flutter
4. **Rust 工具链 1.95** — 锁定在 `rust/rust-toolchain.toml`

## 依赖版本

```toml
mlua = { version = "0.11.6", features = ["lua55", "send"] }
rusqlite = { version = "0.31", features = ["bundled"] }
toml = "0.8"
sha2 = "0.11"
hmac = "0.13"
pbkdf2 = "0.13"
base64 = "0.22"
hex = "0.4"
flutter_rust_bridge = { version = "2", optional = true }
```

Rust 工具链：`1.95`（`rust-toolchain.toml`）
