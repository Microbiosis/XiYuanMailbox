# Lua 绑定模型

> Rust 模块如何暴露给 Lua VM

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

lib.rs 同时注册 `ext.*` 直接访问和 `require("ext.bindings.*")` 两种方式：

```lua
-- 两套命名空间，同一底层模块
ext.json                     -- 直接访问
require("ext.bindings.json") -- require 方式

-- xiyan.* 别名（package.preloaded 透传）
require("xiyan.core")        -- → ext.bindings.{platform,string,config,log,json,encoding,hash}
require("xiyan.protocol")    -- → ext.bindings.mail
require("xiyan.storage")     -- → ext.bindings.{maildir,db}
require("xiyan.crypto")      -- → ext.bindings.{encoding,hash,mail,tls}
```

## 关联

- [[lib.rs]] — register_modules 入口
- [[三层架构]] — 层间通信
- [[I/O 隔离策略]] — async 回调桥接
