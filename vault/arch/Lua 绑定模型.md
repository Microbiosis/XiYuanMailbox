# Lua 绑定模型

> Rust 模块如何暴露给 Lua VM

**状态**: 已废弃 (V3.5.2)。Lua 绑定已完全移除，本文档保留作为历史参考。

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
返回 Lua Table，由 [[lib.rs]] 统一挂载到 `ext.*`。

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

## 关联

- [[lib.rs]] — register_modules 入口
- [[三层架构]] — 层间通信
- [[I/O 隔离策略]] — async 回调桥接
