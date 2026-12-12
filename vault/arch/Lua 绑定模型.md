# Lua 绑定模型

> **历史记录**（核对 2026-12-12）：本文档记录 Lua 运行时存在时期（v3.5.2 之前）的模块注册方式，文中结构不代表现状。
> **现状入口**：[docs/ARCHITECTURE.md](../../docs/ARCHITECTURE.md)（当前架构）、[rust/src/api/](../../rust/src/api/)（当前唯一的 Flutter ↔ Rust 桥接层）

> Rust 模块如何暴露给 Lua VM

**状态**: 已废弃 (V3.5.2)。Lua 绑定已完全移除，本文档保留作为历史参考。
Lua 逻辑层在 v3.5.1–v3.5.2 的迁移期间移除（见 [CHANGELOG.md](../../CHANGELOG.md) 的 V3.5.1 / V3.5.2 条目）。

## 两种注册模式

### register 模式
模块自行注册到 `ext.*` 全局表，适用于有内部状态的模块。

```
protocol::register(lua)   → ext.mail.*
crypto::register(lua)     → ext.crypto.*
e2ee::register(lua)       → ext.e2ee.*
spell::register(lua)      → ext.spell.*
rule::register(lua)       → ext.rule.*
offline::register(lua)    → ext.offline.*
cleanup::register(lua)    → ext.cleanup.*
platform::register(lua)   → ext.platform.*
mime::register(lua)       → ext.mime.*
```

### create_module 模式
返回 Lua Table，由 `lib.rs` 统一挂载到 `ext.*`。

```
config::create_module(lua)    → ext.config
log::create_module(lua)       → ext.log
maildir::create_module(lua)   → ext.maildir
mbox::create_module(lua)      → ext.mbox
import::create_module(lua)    → ext.import
export::create_module(lua)    → ext.export
webdav::create_module(lua)    → ext.webdav
feed::create_module(lua)      → ext.feed
ai::create_module(lua)        → ext.ai
```

## require 路径

两层命名空间：`ext.*`（Rust 注册）→ `xiyan.*`（业务 API）

```lua
-- 直接访问（全局表）
ext.json

-- require 方式（package.preloaded 注册，用模块名）
require("json")      -- 等价于 ext.json
require("config")    -- 等价于 ext.config
require("mail")      -- 等价于 ext.mail

-- xiyan.* 别名（聚合器，业务层标准 API）
require("xiyan.core")        -- → {Paths, Strings, Config, Log, JSON, Utils}
require("xiyan.service")     -- → {Filter, Account, Queue, Sync, ...}
require("xiyan.storage")     -- → {Maildir, Cache}
require("xiyan.crypto")      -- → {Base64, CryptoUtils, OAuth, TLS}
```

## 现状（V3.5.2 起）

- `rust/src/api/` — Flutter ↔ Rust 的唯一桥接层（flutter_rust_bridge），按域拆分为 20 个文件
- `rust/src/protocol/` — IMAP/SMTP/POP3 会话池，原 `protocol::register` 的能力已下沉为 Rust 内部接口
- `rust/src/crypto/`、`rust/src/config/`、`rust/src/log/`、`rust/src/maildir/`、`rust/src/mbox/` — 原 `create_module` 暴露的模块，现为普通 Rust 模块，不再向脚本 VM 暴露接口
- `rust/src/wasm/` — 插件运行时（wasmtime + 权限沙箱），取代原 Lua 插件沙箱

仓库内已不存在 `lua_host.rs`、`event_lua.rs`、`vm_pool.rs`；`lib.rs` 现在只声明 Rust 模块与共享工具函数，不再有 `register_modules`。

## 关联

- `lib.rs` — 当时的 register_modules 入口
- [[三层架构]] — 层间通信
- [[I-O 隔离策略]] — async 回调桥接
