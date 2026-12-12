# V3.5.2 迁移计划 — 已完成

> **已归档**（2026-12-12）：V3.5.2 迁移计划已全部完成，计划内容与结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[ARCHITECTURE.md](../ARCHITECTURE.md)、[DOC_INVENTORY.md](../DOC_INVENTORY.md)

> 最后更新: 2026-05-29

## 迁移状态: 全部完成

Lua → Rust / Flutter 迁移已全部完成。Lua 逻辑层已完全移除，架构从三层简化为双层。

## 最终代码量

| 层 | 文件数 | 行数 | 说明 |
|----|--------|------|------|
| Rust (rust/src/) | 94 | ~18,800 | 核心实现层 |
| Flutter (flutter/lib/) | 29 | ~7,950 | UI 层 |
| Flutter Bridge (flutter/rust/src/) | 3 | ~972 | frb 桥接层 |

## Rust 模块（94 文件，~18,800 行）

| 模块 | 目录 | 主要文件 | 行数 |
|------|------|----------|------|
| 协议层 | protocol/ | pool.rs, imap/, smtp/, pop3/, auth.rs | ~1,162 |
| MIME 解析 | mime/ | parse.rs, build.rs, eml.rs, encode.rs | ~1,702 |
| 加密 | crypto/ | cryptoutils.rs, keystore.rs, keygen.rs | ~1,136 |
| 拼写检查 | spell/ | dict.rs, check.rs, suggest.rs | ~822 |
| 规则引擎 | rule/ | engine.rs, matcher.rs | ~688 |
| 存储/搜索 | storage/ | search.rs, store.rs, types.rs, schema.rs | ~1,572 |
| 配置 | config/ | mod.rs | 513 |
| 日志 | log/ | mod.rs | 455 |
| 导入 | import/ | mod.rs (CSV/VCF/ICS) | 562 |
| 导出 | export/ | mod.rs | 421 |
| 平台抽象 | platform/ | system.rs, path.rs, dirs.rs, fs.rs 等 7 文件 | ~604 |
| WebDAV | webdav/ | client.rs, http.rs, propfind.rs | ~593 |
| 插件系统 | wasm/ | manifest.rs, runtime.rs, imports.rs | ~661 |
| 事件总线 | event_bus.rs | — | ~535 |
| 看门狗 | watchdog.rs | — | 189 |
| PGP | pgp.rs | — | 219 |
| E2EE | e2ee/ | protocol.rs | ~174 |
| 离线队列 | offline/ | queue.rs | ~151 |
| 清理向导 | cleanup/ | mod.rs | 108 |
| 模板引擎 | template/ | mod.rs | 241 |
| 贝叶斯 | bayes.rs | — | 440 |
| Feed/RSS | feed.rs | — | 481 |
| AI | ai.rs | — | 355 |
| 邮件解析 | mail/ | helpers.rs, parse.rs, types.rs | ~794 |
| Mbox | mbox/ | mod.rs | 259 |
| Maildir | maildir/ | mod.rs | 331 |
| 编码 | encoding/ | mod.rs | 249 |
| JSON | json.rs | — | 111 |
| 哈希 | hash.rs | — | 181 |
| 字符串 | string.rs | — | 341 |
| 缓存 | lru_cache.rs | — | 209 |
| Canvas | canvas.rs | — | ~477 |
| TLS | tls.rs | — | 139 |
| Socket | socket.rs | — | 197 |
| Buffer | buffer.rs | — | 88 |
| API 桥接 | api/ | mod.rs, storage.rs, canvas.rs | ~759 |
| frb 生成 | frb_generated.rs | — | 2,368 |
| 入口 | main.rs, lib.rs | — | ~1,283 |

## 已完成的迁移历史

| 阶段 | 内容 | 状态 |
|------|------|------|
| Phase A | Lua 核心模块 → Rust 薄封装 (config, paths, strings, event_bus) | ✅ |
| Phase B | Lua I/O 模块 → Rust (mbox, maildir, export, base64) | ✅ |
| Phase C | Lua 搜索引擎 → Rust/tantivy | ✅ |
| Phase D | Lua 深层模块 → Rust (mime, crypto, spell, rule) | ✅ |
| Phase E | Lua 导入/导出 → Rust (CSV/VCF/ICS) | ✅ |
| Phase F | Lua UI 模块 → Flutter (i18n, locale, plugin_store, template) | ✅ |
| Phase G | 清理废弃 stub/polyfill + Lua 全量移除 | ✅ |
| TLS 栈 | native-tls → rustls (纯 Rust) | ✅ |
| Crypto 后端 | ring → RustCrypto | ✅ |
| 插件系统 | Lua 沙箱 → WASM (wasmtime) | ✅ |

## 下一步方向

迁移已完成，后续工作聚焦于：

1. **测试覆盖** — 提升 Rust 模块测试覆盖率
2. **Flutter UI 完善** — 更多页面和交互
3. **性能优化** — 基准测试与瓶颈排查
4. **跨平台验证** — Windows/Linux/macOS/Android 一致性测试
