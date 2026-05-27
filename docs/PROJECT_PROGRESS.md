# XiYuan Mailbox V3.5.2 "Pearl" — 项目进度报告

**检测时间**: 2026-05-26 CST
**版本**: V3.5.2 "Pearl"

---

## 代码规模

| 指标 | 数值 |
|------|------|
| Rust 源文件 | 94 |
| Rust 代码行数 | ~18,800 |
| Lua 垫片文件 | 6 |
| Lua 代码行数 | 238 |
| Flutter 源文件 | 29 |
| Flutter 代码行数 | ~7,950 |
| Rust 测试 | 291 (285 lib + 6 integration) |

---

## 三层架构

```
Flutter UI (29 .dart)  ──flutter_rust_bridge──►  Rust 宿主 (94 .rs)  ──mlua──►  Lua 5.5 垫片 (6 .lua)
```

---

## Rust 模块清单 (94 文件)

| 模块 | 路径 | 说明 |
|------|------|------|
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
| 搜索引擎 | `rust/src/storage/` | tantivy FTS + redb KV |
| PGP | `rust/src/pgp.rs` | OpenPGP 加解密 (pgp 0.19) |
| 贝叶斯过滤 | `rust/src/bayes.rs` | 垃圾邮件分类 |
| 加密保险库 | `rust/src/vault.rs` | BYOK 密钥派生 |
| AI/LLM | `rust/src/ai.rs` | Ollama/OpenAI 客户端 |
| Canvas | `rust/src/canvas.rs` | 双缓冲像素画布 |
| 事件总线 | `rust/src/event_bus.rs` | 10 种事件类型 |
| Watchdog | `rust/src/watchdog.rs` | Lua VM 心跳监控 |
| VM 池 | `rust/src/vm_pool.rs` | 预热 VM 管理 |

---

## Lua 垫片层 (6 文件, 238 行)

| 文件 | 行数 | 职责 |
|------|------|------|
| `init.lua` | 15 | 入口垫片 |
| `core/init.lua` | 89 | 核心聚合 → ext.bindings.* |
| `crypto/init.lua` | 24 | 加密聚合 |
| `service/init.lua` | 12 | 服务聚合 |
| `storage/init.lua` | 6 | 存储聚合 |
| `test/XiYuanTest.lua` | 92 | 纯 Lua 测试框架 |

---

## Flutter UI (29 文件)

| 模块 | 说明 |
|------|------|
| `main.dart` | 应用入口 |
| `app.dart` | 路由根组件 |
| `bridge/` | FRB 生成代码 |
| `models/` | 数据模型 |
| `pages/` | 页面 (收件箱/写邮件/详情/设置/插件) |
| `services/` | 状态管理 (MailService, ThemeNotifier) |
| `widgets/` | 组件 (邮件列表/像素画布) |
| `i18n/` | 国际化 (11 ARB 文件) |
| `template/` | 模板引擎 |

---

## 测试覆盖

| 指标 | 数值 |
|------|------|
| Rust 测试 | 291 通过 |
| 测试通过率 | 100% |

---

## 迁移完成状态

| 模块 | 迁移目标 | 状态 |
|------|----------|------|
| MIME 编解码 | Rust | ✅ 完成 |
| 拼写检查 | Rust | ✅ 完成 |
| E2EE 密钥管理 | Rust | ✅ 完成 |
| E2EE 协议 | Rust | ✅ 完成 |
| 规则引擎 | Rust | ✅ 完成 |
| 离线队列 | Rust | ✅ 完成 |
| 清理向导 | Rust | ✅ 完成 |
| WebDAV | Rust | ✅ 完成 |
| 邮件协议 | Rust | ✅ 完成 |
| 平台抽象 | Rust | ✅ 完成 |
| 配置管理 | Rust | ✅ 完成 |
| 日志系统 | Rust | ✅ 完成 |
| MBOX 解析 | Rust | ✅ 完成 |
| Maildir 存储 | Rust | ✅ 完成 |
| 搜索引擎 | Rust | ✅ 完成 |
| 国际化 | Flutter | ✅ 完成 |
| 插件商店 | Flutter | ✅ 完成 |
| 模板引擎 | Flutter | ✅ 完成 |

---

**检测时间**: 2026-05-26
