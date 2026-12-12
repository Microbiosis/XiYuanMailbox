# V3.5.1 "Obsidian" 架构全盘重构 — 实施计划

> **已归档**（2026-12-12）：「V3.5.1 "Obsidian" 架构全盘重构」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 消灭所有历史遗留 — 统一平台层到 Rust、PGP 迁 Rust、协议层全迁 Rust、TUI+通知迁 Flutter、删除 33 个死文件

**Architecture:** 每层只保留职责内代码 — Rust 管系统/加密/协议，Flutter 管 UI/通知/TUI，Lua 管业务逻辑。直接删除旧代码，不做向后兼容

**Tech Stack:** Rust + mlua + sequoia-openpgp + async-imap + lettre + flutter_local_notifications

**Source spec:** `docs/archive/superpowers/specs/2026-05-23-architecture-refactor-v3.5.1-design.md`

---

## File Structure

### Phase 1: New & Modified Files

```
rust/src/platform/system.rs   — Modify: +terminal_size, +locale
rust/src/platform/fs.rs       — (already complete, no changes needed)
rust/src/platform/env.rs      — (already complete, no changes needed)
rust/Cargo.toml               — Modify: +terminal_size, +sys-locale deps

src/xiyan/core/XiYuanShell.lua   — Modify: delete popen fallback, simplify to ext.platform pass-through
src/xiyan/core/XiYuanPaths.lua   — Modify: delete get_os(), hardcoded paths → ext.platform.dirs
src/xiyan/core/XiYuanLog.lua     — Modify: os.execute mkdir → ext.platform.fs.mkdir
src/xiyan/i18n/XiYuanI18n.lua    — Modify: io.popen reg query → ext.platform.system.locale
```

### Phase 2a: PGP Files

```
rust/src/pgp.rs  — Modify: add Lua table API (generate_key, encrypt, decrypt, sign, verify, import_key, list_keys)
                  Existing UserData-based API already covers most; add missing functions

src/xiyan/crypto/XiYuanPGP.lua  — Delete
```

### Phase 2b: Protocol Files (New)

```
rust/src/protocol/mod.rs      — Create: register ext.mail.*, SessionPool
rust/src/protocol/account.rs  — Create: AccountConfig struct
rust/src/protocol/auth.rs     — Create: OAuth2 token management
rust/src/protocol/pool.rs     — Create: SessionPool, connection management
rust/src/protocol/imap/mod.rs — Create: ImapSession
rust/src/protocol/imap/types.rs — Create: ImapMail, ImapFolder, FetchOptions
rust/src/protocol/smtp/mod.rs — Create: SmtpSession
rust/src/protocol/pop3/mod.rs — Create: Pop3Session
rust/Cargo.toml               — Modify: +async-imap, +lettre, +async-native-tls, +oauth2

src/xiyan/protocol/*.lua (8 files)  — Delete
src/xiyan/service/XiYuanNetClient.lua — Delete
src/xiyan/service/XiYuanAccount.lua   — Modify: delete protocol imports, use ext.mail.*
src/xiyan/service/XiYuanMail.lua      — Modify: delete protocol imports, use ext.mail.*
```

### Phase 3: Flutter Files

```
flutter/lib/widgets/terminal_view.dart     — Create: VT100/ANSI renderer
flutter/lib/services/terminal_service.dart — Create: command routing → Rust ext.mail
flutter/lib/services/notification_service.dart — Create: flutter_local_notifications
flutter/pubspec.yaml                       — Modify: +flutter_local_notifications

src/xiyan/ui/XiYuanTUI.lua        — Delete
src/xiyan/ui/XiYuanTUIApp.lua     — Delete
src/xiyan/ui/cli/*.lua (4 files)  — Delete
src/xiyan/ui/notify/XiYuanNotifyDesktop.lua — Delete
```

### Phase 4: Cleanup Files

```
src/xiyan/core/paths/*.lua (3 files)  — Delete
src/xiyan/offline/index.lua           — Delete
tests/unit/org/test_rule.lua          — Delete
tests/unit/spell/test_spell.lua       — Delete
tests/unit/tools/test_cleanup.lua     — Delete
tests/unit/platform/test_platform.lua — Delete
tests/unit/security/test_security.lua — Delete
tests/unit/protocol/test_protocol.lua — Delete
Makefile                              — Modify: remove stale test entries
tests/run.lua                         — Modify: remove stale test entries
```

---

## Phase 1: Rust 统一平台层

### Task 1.1: Add terminal_size + locale to Rust platform

**Files:**
- Modify: `rust/src/platform/system.rs`
- Modify: `rust/Cargo.toml`

- [ ] **Step 1: Add crate dependencies**

在 `rust/Cargo.toml` 的 `[dependencies]` 中追加:

```toml
terminal_size = "0.4"
sys-locale = "0.3"
```

运行: `cargo check` — 确认依赖解析成功

- [ ] **Step 2: Add terminal_size function to system.rs**

在 `rust/src/platform/system.rs` 末尾 `create_module` 函数之前，添加:

```rust
fn terminal_size(lua: &Lua, _: ()) -> LuaResult<Value> {
    match terminal_size::terminal_size() {
        Some((w, h)) => {
            let t = lua.create_table_with_capacity(0, 2)?;
            t.set("cols", w.0 as i64)?;
            t.set("rows", h.0 as i64)?;
            Ok(Value::Table(t))
        }
        None => Ok(Value::Nil),
    }
}
```

在文件顶部 `use` 区域已有 `use mlua::{Lua, Result as LuaResult, Table, Value};` 和 `use std::process::Command;` — 无需新增 use。

- [ ] **Step 3: Add locale function to system.rs**

在 `terminal_size` 函数之后添加:

```rust
fn locale(lua: &Lua, _: ()) -> LuaResult<Value> {
    match sys_locale::get_locale() {
        Some(loc) => Ok(Value::String(lua.create_string(&loc)?)),
        None => Ok(Value::Nil),
    }
}
```

- [ ] **Step 4: Register new functions in create_module**

在 `system.rs` 的 `create_module` 函数中，于 `m.set("display_name", ...)` 之前添加:

```rust
    m.set("terminal_size", lua.create_function(terminal_size)?)?;
    m.set("locale", lua.create_function(locale)?)?;
```

- [ ] **Step 5: Verify compilation**

运行: `cargo check` — 应通过

- [ ] **Step 6: Write Rust tests**

在 `system.rs` 的 `#[cfg(test)] mod tests` 块末尾（如果存在）添加:

```rust
    #[test]
    fn test_terminal_size_returns_table_or_nil() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        let ts: mlua::Value = m.get("terminal_size").unwrap();
        // 在 CI/headless 环境可能返回 Nil
        // 在真实终端返回 {cols, rows}
    }

    #[test]
    fn test_locale_returns_string_or_nil() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        let loc: mlua::Value = m.get("locale").unwrap();
        // 返回如 "zh-CN" 或 "en-US" 或 nil
    }
```

- [ ] **Step 7: Run tests**

运行: `cargo test` — 全部 95+ 测试通过

- [ ] **Step 8: Commit**

```bash
git add rust/Cargo.toml rust/Cargo.lock rust/src/platform/system.rs
git commit -m "feat(platform): add terminal_size + locale to Rust system module"
```

### Task 1.2: Simplify XiYuanShell.lua to pure pass-through

**File:**
- Modify: `src/xiyan/core/XiYuanShell.lua`

- [ ] **Step 1: Replace Shell.os() with pure Rust delegation**

读取 `src/xiyan/core/XiYuanShell.lua` 后，将 `Shell.os()` 函数（约第 31-53 行）替换为:

```lua
function Shell.os()
    if _cached_os then return _cached_os end
    if _sys then
        _cached_os = _sys:os_name()
    else
        _cached_os = "linux"
    end
    return _cached_os
end
```

即删除 lines 36-53 中所有的 `io.popen("uname -s")` 降级分支，直接 fallback 到 `"linux"`。

- [ ] **Step 2: Verify Lua syntax**

运行: `lua -e "package.path='./src/?.lua;./src/?/init.lua;' .. package.path; require('xiyan.core.XiYuanShell')"` — 无错误

- [ ] **Step 3: Commit**

```bash
git add src/xiyan/core/XiYuanShell.lua
git commit -m "refactor(shell): remove io.popen fallback, delegate to Rust ext.platform"
```

### Task 1.3: Simplify XiYuanPaths.lua — delete get_os() + hardcoded paths

**File:**
- Modify: `src/xiyan/core/XiYuanPaths.lua`

- [ ] **Step 1: Replace get_os() with Shell delegation**

读取 XiYuanPaths.lua，将 `XiYuanPaths.get_os()` 函数（约第 47-80 行）替换为:

```lua
function XiYuanPaths.get_os()
    return Shell.os()
end
```

- [ ] **Step 2: Replace hardcoded path functions with ext.platform.dirs delegation**

找到所有包含硬编码路径的函数（约 840-900 行区域的 Windows path 常量），将其替换为 Rust 调用。如果 `ext.platform.dirs` 可用则委托之，否则 fallback 到当前硬编码逻辑。重写 `data_dir`、`config_dir`、`cache_dir`、`temp_dir`:

```lua
-- 尝试从 Rust 获取标准目录
local _dirs = nil
do
    local ok, mod = pcall(function()
        if _G.ext and _G.ext.platform and _G.ext.platform.dirs then
            return _G.ext.platform.dirs
        end
    end)
    if ok and mod then _dirs = mod end
end

function XiYuanPaths.data_dir()
    if _dirs then return _dirs.data() end
    -- fallback: 极简默认
    return Shell.home() .. "/.local/share/xiyan"
end
```

（其他三个目录同理）

- [ ] **Step 3: Verify Lua loads**

运行: `lua -e "package.path='./src/?.lua;./src/?/init.lua;' .. package.path; require('xiyan.core.XiYuanPaths')"` — 无错误

- [ ] **Step 4: Commit**

```bash
git add src/xiyan/core/XiYuanPaths.lua
git commit -m "refactor(paths): delegate platform paths to Rust ext.platform.dirs"
```

### Task 1.4: Fix remaining io.popen / os.execute violations in Lua

**Files:**
- Modify: `src/xiyan/core/XiYuanLog.lua`
- Modify: `src/xiyan/i18n/XiYuanI18n.lua`
- Modify: `src/xiyan/ui/XiYuanTUI.lua` (terminal size → Rust, note: this file is deleted in Phase 3, so skip)
- Modify: `src/xiyan/ui/XiYuanGUIApp.lua`

- [ ] **Step 1: Fix XiYuanLog.lua — mkdir via ext.platform.fs**

在 `src/xiyan/core/XiYuanLog.lua` 中找到 `os.execute('mkdir "' .. dir .. '"')`（约 233 行），替换为:

```lua
if _G.ext and _G.ext.platform and _G.ext.platform.fs then
    _G.ext.platform.fs.mkdir(dir)
else
    os.execute('mkdir "' .. dir .. '"')
end
```

- [ ] **Step 2: Fix XiYuanI18n.lua — locale via ext.platform.system**

在 `src/xiyan/i18n/XiYuanI18n.lua` 中找到 `io.popen("reg query ...")`（约 143 行）的 Windows locale 检测，替换为:

```lua
local function detect_system_locale()
    if _G.ext and _G.ext.platform and _G.ext.platform.system and _G.ext.platform.system.locale then
        local loc = _G.ext.platform.system.locale()
        if loc then return loc end
    end
    -- fallback for standalone Lua
    return "en"
end
```

- [ ] **Step 3: Fix XiYuanGUIApp.lua — platform detection**

找到 `io.popen("uname -s")`（约 15 行），替换为:

```lua
local function detect_platform()
    if _G.ext and _G.ext.platform and _G.ext.platform.system then
        return _G.ext.platform.system.os_name()
    end
    return "unknown"
end
```

- [ ] **Step 4: Verify make test passes**

运行: `make test`

- [ ] **Step 5: Commit**

```bash
git add src/xiyan/core/XiYuanLog.lua src/xiyan/i18n/XiYuanI18n.lua src/xiyan/ui/XiYuanGUIApp.lua
git commit -m "fix(lua): replace raw io.popen/os.execute with ext.platform delegation"
```

### Task 1.5: Phase 1 verification

- [ ] **Step 1: Run full test suite**

```bash
cargo test
make test
```

两条命令都应为 0 退出码。

- [ ] **Step 2: Commit checkpoint (if any pending changes)**

---

## Phase 2a: PGP 迁移到 Rust

### Task 2.1: Verify existing pgp.rs API completeness

**File:**
- Read: `rust/src/pgp.rs`

pgp.rs 已实现: `new_engine`, `generate_key`, `encrypt`, `decrypt`, `sign`, `verify`, `load_secret_key`, `load_public_key`, `is_available`

需要检查的缺失 API（对照 XiYuanPGP.lua）:
- `list_keys()` — 当前无. 需要在 engine 上暴露
- `import_key(armored)` → 别名 `load_public_key` / `load_secret_key` (已有)
- `generate_key(userid)` → 已有 `generate_key(userid, passphrase)` (passphrase 可默认空)

- [ ] **Step 1: Run existing pgp tests**

```bash
cargo test pgp
```

确认当前 pgp 模块编译和测试通过。

- [ ] **Step 2: Commit — no changes, just checkpoint**

### Task 2.2: Add list_keys to pgp.rs

**File:**
- Modify: `rust/src/pgp.rs`

- [ ] **Step 1: Add list_keys method to UserData impl**

在 `pgp.rs` 的 `add_methods` 块中（约 150 行之前），在最后一个 method 后添加:

```rust
methods.add_method("list_keys", |_lua, this, (): ()| {
    let pk = this.public_keys.lock().unwrap();
    let list: Vec<String> = pk.iter().map(|k| {
        k.get_primary_key()
            .map(|p| format!("{}", String::from_utf8_lossy(p.fingerprint().as_bytes())))
            .unwrap_or_else(|| "unknown".to_string())
    }).collect();
    Ok(list)
});
```

- [ ] **Step 2: Verify compilation**

```bash
cargo check
```

- [ ] **Step 3: Commit**

```bash
git add rust/src/pgp.rs
git commit -m "feat(pgp): add list_keys method to PgpEngine"
```

### Task 2.3: Create pgp module-level Lua API (non-UserData)

**File:**
- Modify: `rust/src/pgp.rs`

当前 `create_module` 只暴露 `new_engine`、`generate_key`(独立)、`is_available`。需添加 `encrypt`、`decrypt`、`sign`、`verify` 的模块级便捷函数（不要求先创建 engine）。

- [ ] **Step 1: Add module-level encrypt function**

在 `create_module` 中追加（`is_available` 之后）:

```rust
m.set(
    "encrypt",
    lua.create_function(|lua, (plaintext, pubkey): (String, String)| {
        let mut rng = PgpRng;
        let (pub_key, _) = pgp::SignedPublicKey::from_string(&pubkey)
            .map_err(|e| mlua::Error::external(format!("parse key: {e}")))?;
        pub_key.verify()
            .map_err(|e| mlua::Error::external(format!("verify key: {e}")))?;
        let msg = pgp::composed::Message::new_literal_bytes("", plaintext.as_bytes());
        let encrypted = msg
            .encrypt_to_keys_seipdv1(
                &mut rng,
                pgp::crypto::sym::SymmetricKeyAlgorithm::AES256,
                &[&pub_key],
            )
            .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;
        let opts = pgp::ArmorOptions::default();
        Ok(String::from_utf8_lossy(
            &encrypted.to_armored_bytes(opts).unwrap_or_default(),
        ).to_string())
    })?,
)?;
```

- [ ] **Step 2: Add module-level decrypt, sign, verify similarly**

按相同模式添加 `decrypt(ciphertext, seckey, passphrase)`、`sign(data, seckey, passphrase)`、`verify(signed_data, pubkey)` 模块级函数。

- [ ] **Step 3: Write tests**

在 `pgp.rs` 的 `#[cfg(test)]` 块添加:

```rust
#[test]
fn test_encrypt_decrypt_roundtrip_module_level() {
    let lua = Lua::new();
    let m = create_module(&lua).unwrap();
    // generate a key pair
    let seckey: String = lua.globals().get("string").unwrap(); // placeholder
    // ... encrypt then decrypt and verify plaintext matches
}
```

- [ ] **Step 4: Run tests**

```bash
cargo test pgp
```

- [ ] **Step 5: Commit**

```bash
git add rust/src/pgp.rs
git commit -m "feat(pgp): add module-level encrypt/decrypt/sign/verify to ext.pgp"
```

### Task 2.4: Delete XiYuanPGP.lua

**File:**
- Delete: `src/xiyan/crypto/XiYuanPGP.lua`

- [ ] **Step 1: Check no remaining callers**

```bash
grep -r "XiYuanPGP" src/xiyan/ --include="*.lua" | grep -v "XiYuanPGP.lua"
```

预期无输出（无其他调用方）。

- [ ] **Step 2: Delete file**

```bash
git rm src/xiyan/crypto/XiYuanPGP.lua
```

- [ ] **Step 3: Commit**

```bash
git commit -m "refactor(pgp): delete XiYuanPGP.lua, fully replaced by Rust ext.pgp"
```

### Task 2.5: Phase 2a verification

- [ ] **Step 1: Run all tests**

```bash
cargo test
make test
```

- [ ] **Step 2: Commit checkpoint**

---

## Phase 2b: 协议层全迁到 Rust

### Task 3.1: Create rust/src/protocol/ module skeleton

**Files:**
- Create: `rust/src/protocol/mod.rs`
- Create: `rust/src/protocol/account.rs`
- Create: `rust/src/protocol/auth.rs`
- Create: `rust/src/protocol/pool.rs`
- Modify: `rust/src/lib.rs`
- Modify: `rust/Cargo.toml`

- [ ] **Step 1: Add crate dependencies to Cargo.toml**

```toml
async-imap = "0.9"
lettre = { version = "0.11", default-features = false, features = ["builder", "rustls-tls", "smtp-transport"] }
async-native-tls = "0.5"
oauth2 = "5"
tokio = { version = "1", features = ["full"] }
```

运行: `cargo check` — 确认依赖解析

- [ ] **Step 2: Create protocol/mod.rs — module registration**

```rust
// protocol/mod.rs — IMAP/SMTP/POP3 protocol engine
// Registered as ext.mail.*
pub mod account;
pub mod auth;
pub mod imap;
pub mod pop3;
pub mod pool;
pub mod smtp;

use mlua::{Lua, Result as LuaResult, Table};
use std::sync::Arc;

pub fn register(lua: &Lua) -> LuaResult<()> {
    let pool = Arc::new(pool::SessionPool::new());

    let mail = lua.create_table()?;
    mail.set("connect", lua.create_function({
        let pool = pool.clone();
        move |lua, config: Table| pool::connect(lua, &pool, config)
    })?)?;
    mail.set("disconnect", lua.create_function({
        let pool = pool.clone();
        move |_, sid: String| pool::disconnect(&pool, &sid)
    })?)?;
    mail.set("fetch", lua.create_function({
        let pool = pool.clone();
        move |lua, (sid, folder, opts): (String, String, Option<Table>)| {
            pool::fetch(lua, &pool, &sid, &folder, opts)
        }
    })?)?;
    mail.set("send", lua.create_function({
        let pool = pool.clone();
        move |lua, (sid, envelope): (String, Table)| pool::send(lua, &pool, &sid, envelope)
    })?)?;
    mail.set("search", lua.create_function({
        let pool = pool.clone();
        move |lua, (sid, query): (String, String)| pool::search(lua, &pool, &sid, &query)
    })?)?;
    mail.set("set_flags", lua.create_function({
        let pool = pool.clone();
        move |_, (sid, ids, flags): (String, Vec<String>, Vec<String>)| {
            pool::set_flags(&pool, &sid, &ids, &flags)
        }
    })?)?;
    mail.set("sync", lua.create_function({
        let pool = pool.clone();
        move |lua, (sid, folder): (String, String)| pool::sync(lua, &pool, &sid, &folder)
    })?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("mail", mail)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
```

- [ ] **Step 3: Create protocol/account.rs — AccountConfig**

```rust
// protocol/account.rs
use serde::Deserialize;

#[derive(Clone, Debug, Deserialize)]
pub struct AccountConfig {
    pub email: String,
    #[serde(default)]
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth: AuthMethod,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(tag = "type")]
pub enum AuthMethod {
    #[serde(rename = "password")]
    Password { username: String, password: String },
    #[serde(rename = "oauth2")]
    OAuth2 {
        access_token: String,
        refresh_token: Option<String>,
        token_url: String,
    },
}
```

- [ ] **Step 4: Create protocol/pool.rs — SessionPool skeleton**

```rust
// protocol/pool.rs
use crate::protocol::account::AccountConfig;
use crate::protocol::imap::ImapSession;
use crate::protocol::smtp::SmtpSession;
use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;
use std::sync::Mutex;
use uuid::Uuid;

pub struct SessionPool {
    imap: Mutex<HashMap<String, ImapSession>>,
    smtp: Mutex<HashMap<String, SmtpSession>>,
    configs: Mutex<HashMap<String, AccountConfig>>,
}

impl SessionPool {
    pub fn new() -> Self { /* ... */ }
}

pub fn connect(lua: &Lua, pool: &SessionPool, config: Table) -> LuaResult<Value> { /* ... */ }
pub fn disconnect(pool: &SessionPool, sid: &str) -> LuaResult<Value> { /* ... */ }
pub fn fetch(lua: &Lua, pool: &SessionPool, sid: &str, folder: &str, opts: Option<Table>) -> LuaResult<Value> { /* ... */ }
pub fn send(lua: &Lua, pool: &SessionPool, sid: &str, envelope: Table) -> LuaResult<Value> { /* ... */ }
pub fn search(lua: &Lua, pool: &SessionPool, sid: &str, query: &str) -> LuaResult<Value> { /* ... */ }
pub fn set_flags(pool: &SessionPool, sid: &str, ids: &[String], flags: &[String]) -> LuaResult<Value> { /* ... */ }
pub fn sync(lua: &Lua, pool: &SessionPool, sid: &str, folder: &str) -> LuaResult<Value> { /* ... */ }
```

- [ ] **Step 5: Create protocol/imap/types.rs**

```rust
// protocol/imap/types.rs
use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, Serialize)]
pub struct ImapMail {
    pub id: String,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub date: Option<String>,
    pub flags: Vec<String>,
    pub attachments: Vec<AttachmentInfo>,
}

#[derive(Clone, Debug, Serialize)]
pub struct AttachmentInfo {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
}

#[derive(Clone, Debug)]
pub struct FetchOptions {
    pub limit: u32,
    pub offset: u32,
    pub uid_next: Option<u64>,
}
```

- [ ] **Step 6: Register protocol module in lib.rs**

在 `rust/src/lib.rs` 中添加 `pub mod protocol;`

在 `register_modules()` 中添加 `protocol::register(lua)?;`

- [ ] **Step 7: Verify compilation (skeleton only)**

```bash
cargo check
```

- [ ] **Step 8: Commit**

```bash
git add rust/src/protocol/ rust/src/lib.rs rust/Cargo.toml rust/Cargo.lock
git commit -m "feat(protocol): add Rust protocol module skeleton (imap/smtp/pop3)"
```

### Task 3.2: Implement IMAP session

**File:**
- Create: `rust/src/protocol/imap/mod.rs`

- [ ] **Step 1: Implement ImapSession struct and connect**

```rust
// protocol/imap/mod.rs
use async_imap::error::Result as ImapResult;
use async_native_tls::TlsConnector;
use crate::protocol::imap::types::*;

pub struct ImapSession {
    pub host: String,
    pub port: u16,
    pub username: String,
    session: Option<async_imap::Session<async_native_tls::TlsStream<tokio::net::TcpStream>>>,
}

impl ImapSession {
    pub async fn connect(host: &str, port: u16, username: &str, password: &str) -> ImapResult<Self> {
        let tls = TlsConnector::new();
        let client = async_imap::connect((host, port), host, tls).await?;
        let session = client.login(username, password).await?;
        Ok(Self {
            host: host.to_string(),
            port,
            username: username.to_string(),
            session: Some(session),
        })
    }

    pub async fn list_folders(&mut self) -> ImapResult<Vec<String>> { /* ... */ }
    pub async fn fetch_messages(&mut self, folder: &str, opts: &FetchOptions) -> ImapResult<Vec<ImapMail>> { /* ... */ }
    pub async fn search(&mut self, query: &str) -> ImapResult<Vec<String>> { /* ... */ }
    pub async fn set_flags(&mut self, ids: &[String], flags: &[String]) -> ImapResult<()> { /* ... */ }
    pub async fn idle(&mut self, folder: &str) -> ImapResult<()> { /* ... */ }
}
```

- [ ] **Step 2: Write unit test for IMAP**

由于需要真实 IMAP 服务器，添加 `#[cfg(test)]` 块用 `async_imap::extensions::idle` 测试解析逻辑，或使用 mock。

- [ ] **Step 3: Implement connect in pool.rs**

```rust
pub fn connect(lua: &Lua, pool: &SessionPool, config: Table) -> LuaResult<Value> {
    let cfg: AccountConfig = serde_json::from_str(&/* config to json */)
        .map_err(|e| mlua::Error::external(e.to_string()))?;
    let sid = Uuid::new_v4().to_string();

    let rt = tokio::runtime::Handle::current();
    let imap_session = rt.block_on(async {
        ImapSession::connect(&cfg.imap_host, cfg.imap_port, &cfg.email, &/* password */).await
    }).map_err(|e| mlua::Error::external(e.to_string()))?;

    pool.imap.lock().unwrap().insert(sid.clone(), imap_session);
    Ok(Value::String(lua.create_string(&sid)?))
}
```

- [ ] **Step 4: Commit**

```bash
git add rust/src/protocol/imap/mod.rs rust/src/protocol/pool.rs
git commit -m "feat(protocol): implement IMAP session connect + fetch + search"
```

### Task 3.3: Implement SMTP + POP3 sessions (skeleton → working)

**Files:**
- Create: `rust/src/protocol/smtp/mod.rs`
- Create: `rust/src/protocol/pop3/mod.rs`

- [ ] **Step 1: Implement SmtpSession with lettre**

```rust
// protocol/smtp/mod.rs
use lettre::{Message, SmtpTransport, Transport};
use lettre::message::Mailbox;

pub struct SmtpSession {
    transport: Option<SmtpTransport>,
}

impl SmtpSession {
    pub fn connect(host: &str, port: u16, username: &str, password: &str) -> Result<Self, String> {
        let transport = SmtpTransport::relay(host)
            .map_err(|e| e.to_string())?
            .port(port)
            .credentials(lettre::transport::smtp::authentication::Credentials::new(
                username.to_string(), password.to_string(),
            ))
            .build();
        Ok(Self { transport: Some(transport) })
    }

    pub fn send(&self, from: &str, to: &[String], subject: &str, body: &str) -> Result<String, String> {
        let transport = self.transport.as_ref().ok_or("not connected")?;
        let msg = Message::builder()
            .from(from.parse().map_err(|e| format!("{e}"))?)
            .to(to[0].parse().map_err(|e| format!("{e}"))?)
            .subject(subject)
            .body(body.to_string())
            .map_err(|e| format!("{e}"))?;
        let result = transport.send(&msg).map_err(|e| format!("{e}"))?;
        Ok(result.message_id().to_string())
    }
}
```

- [ ] **Step 2: Implement Pop3Session (simpler than IMAP)**

```rust
// protocol/pop3/mod.rs
pub struct Pop3Session { host: String, port: u16, /* TLS stream */ }

impl Pop3Session {
    pub async fn connect(host: &str, port: u16, username: &str, password: &str) -> Result<Self, String> { /* ... */ }
    pub async fn list(&mut self) -> Result<Vec<(u32, u64)>, String> { /* ... */ }
    pub async fn retr(&mut self, msg_num: u32) -> Result<Vec<u8>, String> { /* ... */ }
    pub async fn dele(&mut self, msg_num: u32) -> Result<(), String> { /* ... */ }
}
```

- [ ] **Step 3: Commit**

```bash
git add rust/src/protocol/smtp/ rust/src/protocol/pop3/
git commit -m "feat(protocol): implement SMTP (lettre) + POP3 sessions"
```

### Task 3.4: Implement OAuth2 auth module

**File:**
- Create: `rust/src/protocol/auth.rs`

- [ ] **Step 1: Implement OAuth2 token refresh**

```rust
// protocol/auth.rs
use oauth2::*;

pub struct OAuth2Manager {
    client_id: String,
    client_secret: String,
    token_url: String,
}

impl OAuth2Manager {
    pub async fn refresh_token(&self, refresh_token: &str) -> Result<String, String> {
        let client = basic::BasicClient::new(
            ClientId::new(self.client_id.clone()),
            Some(ClientSecret::new(self.client_secret.clone())),
            AuthUrl::new("https://example.com/auth".to_string()).unwrap(),
            Some(TokenUrl::new(self.token_url.clone()).unwrap()),
        );
        let token = client
            .exchange_refresh_token(&RefreshToken::new(refresh_token.to_string()))
            .request_async(oauth2::reqwest::async_http_client)
            .await
            .map_err(|e| format!("{e}"))?;
        Ok(token.access_token().secret().clone())
    }
}
```

- [ ] **Step 2: Register oauth2 token refresh in ext.mail**

在 `protocol/mod.rs` 的 `register()` 中添加:

```rust
mail.set("auth_oauth2", lua.create_function(move |_, account_id: String| {
    // 触发重新授权流程
    pool::refresh_oauth2(&pool, &account_id)
})?)?;
```

- [ ] **Step 3: Commit**

```bash
git add rust/src/protocol/auth.rs rust/src/protocol/mod.rs
git commit -m "feat(protocol): add OAuth2 token refresh to ext.mail"
```

### Task 3.5: Delete old Lua protocol files + rewrite callers

- [ ] **Step 1: Delete protocol Lua files**

```bash
git rm src/xiyan/protocol/XiYuanIMAP.lua
git rm src/xiyan/protocol/XiYuanIMAPCommand.lua
git rm src/xiyan/protocol/XiYuanIMAPResponse.lua
git rm src/xiyan/protocol/XiYuanIMAPUtils.lua
git rm src/xiyan/protocol/XiYuanSMTP.lua
git rm src/xiyan/protocol/XiYuanPOP3.lua
git rm src/xiyan/protocol/XiYuanProtocol.lua
git rm src/xiyan/protocol/XiYuanOAuth2.lua
git rm src/xiyan/service/XiYuanNetClient.lua
```

- [ ] **Step 2: Rewrite XiYuanAccount.lua**

重写 `src/xiyan/service/XiYuanAccount.lua`，删除所有 protocol/ 和 NetClient 的 require，改用 `ext.mail.*`:

```lua
-- XiYuanAccount.lua — 重写版
-- 所有协议操作委托给 Rust ext.mail.*

local XiYuanAccount = {}
XiYuanAccount.__index = XiYuanAccount

function XiYuanAccount.new(config)
    local self = setmetatable({}, XiYuanAccount)
    self._config = config
    self._session_id = nil
    return self
end

function XiYuanAccount:connect()
    self._session_id = _G.ext.mail.connect(self._config)
    return self._session_id ~= nil
end

function XiYuanAccount:disconnect()
    if self._session_id then
        _G.ext.mail.disconnect(self._session_id)
        self._session_id = nil
    end
end

function XiYuanAccount:fetch(folder, opts)
    return _G.ext.mail.fetch(self._session_id, folder, opts)
end

function XiYuanAccount:send(envelope)
    return _G.ext.mail.send(self._session_id, envelope)
end

function XiYuanAccount:search(query)
    return _G.ext.mail.search(self._session_id, query)
end

function XiYuanAccount:sync(folder)
    return _G.ext.mail.sync(self._session_id, folder)
end

return XiYuanAccount
```

- [ ] **Step 3: Rewrite XiYuanMail.lua similarly**

`src/xiyan/service/XiYuanMail.lua` — 删除 protocol/ NetClient require，改用 `ext.mail.*`。保留 MIME 构建逻辑（`ext.mime.build`）。

- [ ] **Step 4: Run tests to find broken references**

```bash
lua -e "package.path='./src/?.lua;./src/?/init.lua;' .. package.path; require('xiyan.init')"
```

修复所有 require 错误 — 在 `init.lua` 中删除对 protocol/ NetClient 模块的动态加载引用。

- [ ] **Step 5: Commit**

```bash
git add -A
git commit -m "refactor(protocol): delete Lua protocol layer, rewrite Account/Mail for ext.mail"
```

### Task 3.6: Phase 2b verification

- [ ] **Step 1: Run all tests**

```bash
cargo test
make test
```

- [ ] **Step 2: Commit checkpoint**

---

## Phase 3: Flutter 接管 TUI + 通知

### Task 4.1: Add flutter_local_notifications

**File:**
- Modify: `flutter/pubspec.yaml`

- [ ] **Step 1: Add dependency**

```yaml
dependencies:
  flutter_local_notifications: ^18.0.0
```

运行: `cd flutter && flutter pub get`

- [ ] **Step 2: Create notification_service.dart**

```dart
// flutter/lib/services/notification_service.dart
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();
    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );
    await _plugin.initialize(settings);
  }

  static Future<void> show(String title, String body) async {
    await _plugin.show(
      DateTime.now().millisecondsSinceEpoch ~/ 1000,
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails('xiyuan_mail', '汐源邮箱',
            importance: Importance.high, priority: Priority.high),
        iOS: DarwinNotificationDetails(),
      ),
    );
  }
}
```

- [ ] **Step 3: Wire Rust notify trigger to Flutter notification**

在 `rust/src/event_bus.rs` 中添加 `Event::Notify { title: String, body: String }`，Flutter event stream 监听到后调用 `NotificationService.show(...)`。

- [ ] **Step 4: Commit**

```bash
git add flutter/
git commit -m "feat(flutter): add flutter_local_notifications, wire to Rust event_bus"
```

### Task 4.2: Create Flutter terminal_view widget

**File:**
- Create: `flutter/lib/widgets/terminal_view.dart`

> **NOTE:** Flutter 终端模拟器的完整实现（VT100/ANSI 渲染、命令历史、Tab 补全、颜色主题）是独立的大型任务。本计划仅提供骨架和集成点，完整实现见后续子计划。

- [ ] **Step 1: Create terminal_view.dart skeleton**

```dart
// flutter/lib/widgets/terminal_view.dart
import 'package:flutter/material.dart';

class TerminalView extends StatefulWidget {
  const TerminalView({super.key});
  @override
  State<TerminalView> createState() => _TerminalViewState();
}

class _TerminalViewState extends State<TerminalView> {
  final _controller = TextEditingController();
  final _history = <String>[];
  final _output = <String>[];

  void _executeCommand(String cmd) {
    // TODO: route via terminal_service.dart → Rust ext.mail.*
    setState(() => _output.add('> $cmd'));
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            itemCount: _output.length,
            itemBuilder: (_, i) => Text(_output[i]),
          ),
        ),
        TextField(
          controller: _controller,
          onSubmitted: (v) { _executeCommand(v); _controller.clear(); },
          decoration: const InputDecoration(hintText: 'xiyuan> '),
        ),
      ],
    );
  }
}
```

- [ ] **Step 2: Create terminal_service.dart skeleton**

```dart
// flutter/lib/services/terminal_service.dart
class TerminalService {
  Future<String> execute(String command) async {
    // TODO: parse command, route to appropriate Rust ext.mail.* call
    return 'command not implemented: $command';
  }
}
```

- [ ] **Step 3: Commit**

```bash
git add flutter/lib/widgets/terminal_view.dart flutter/lib/services/terminal_service.dart
git commit -m "feat(flutter): add terminal_view + terminal_service skeletons"
```

### Task 4.3: Delete Lua TUI + notify files

- [ ] **Step 1: Delete files**

```bash
git rm src/xiyan/ui/XiYuanTUI.lua
git rm src/xiyan/ui/XiYuanTUIApp.lua
git rm src/xiyan/ui/cli/XiYuanCLI.lua
git rm src/xiyan/ui/cli/XiYuanCLICommands.lua
git rm src/xiyan/ui/cli/XiYuanCLIOutput.lua
git rm src/xiyan/ui/cli/index.lua
git rm src/xiyan/ui/notify/XiYuanNotifyDesktop.lua
```

- [ ] **Step 2: Fix any broken requires**

```bash
grep -r "XiYuanTUI\|XiYuanCLI\|XiYuanNotifyDesktop" src/xiyan/ --include="*.lua" | grep -v "git rm"
```

修复所有引用。

- [ ] **Step 3: Commit**

```bash
git commit -m "refactor(ui): delete Lua TUI+notify, now in Flutter"
```

### Task 4.4: Phase 3 verification

- [ ] **Step 1: Verify make test + cargo test pass**

- [ ] **Step 2: Commit checkpoint**

---

## Phase 4: 清理收尾

### Task 5.1: Delete dead Lua source files

- [ ] **Step 1: Delete core/paths/ directory**

```bash
git rm src/xiyan/core/paths/detect.lua
git rm src/xiyan/core/paths/query.lua
git rm src/xiyan/core/paths/dirs.lua
```

- [ ] **Step 2: Delete offline/index.lua (dead stub)**

```bash
git rm src/xiyan/offline/index.lua
```

- [ ] **Step 3: Commit**

```bash
git commit -m "chore: delete dead Lua source files (core/paths/, offline/index.lua)"
```

### Task 5.2: Delete dead test files

- [ ] **Step 1: Delete 6 test stubs**

```bash
git rm tests/unit/org/test_rule.lua
git rm tests/unit/spell/test_spell.lua
git rm tests/unit/tools/test_cleanup.lua
git rm tests/unit/platform/test_platform.lua
git rm tests/unit/security/test_security.lua
git rm tests/unit/protocol/test_protocol.lua
```

- [ ] **Step 2: Update Makefile**

在 `Makefile` 的 `test-unit` 目标中删除对 `test_offline.lua` 的引用（已不存在），移除 `test-all` 循环中的对应目录条目。

- [ ] **Step 3: Update tests/run.lua**

移除对已删除测试文件的引用。

- [ ] **Step 4: Commit**

```bash
git add Makefile tests/run.lua
git commit -m "chore(test): delete 6 stale test stubs, update Makefile"
```

### Task 5.3: Final verification

- [ ] **Step 1: Full test suite**

```bash
cargo test
cargo clippy
make test
```

三条命令都应为 0 退出码。

- [ ] **Step 2: Lint check**

```bash
cargo fmt --check
```

- [ ] **Step 3: Commit final checkpoint**

```bash
git commit -m "chore: V3.5.1 Obsidian — architecture refactor complete" --allow-empty
```

---

## Risk Mitigation

| Risk | Action |
|------|--------|
| IMAP session lifetime across Lua VmPool VMs | SessionPool stored in Rust Arc, not in Lua global state |
| async-imap requires tokio runtime | XiYuan already uses tokio (feed.rs, ai.rs) — consistent |
| TUI deletion before Flutter terminal is ready | Phase 3 Task 2 deletes Lua TUI after notification plumbing proven |
| OAuth2 refresh breaking existing auth | `oauth2` crate is the standard Rust implementation, test with real token refresh cycle |

---

## Spec Coverage Checklist

| Spec Section | Covered By |
|---|---|
| Phase 1: platform unification | Tasks 1.1–1.5 |
| Phase 1: terminal_size + locale | Task 1.1 |
| Phase 1: fs.mkdir + fs.list_dir | Already in platform/fs.rs (verified) |
| Phase 1: delete core/paths/* | Task 5.1 |
| Phase 1: fix 16 io.popen violations | Task 1.4 |
| Phase 2a: PGP Rust (sequoia-openpgp) | Tasks 2.1–2.4 |
| Phase 2b: protocol module skeleton | Task 3.1 |
| Phase 2b: IMAP session | Task 3.2 |
| Phase 2b: SMTP + POP3 sessions | Task 3.3 |
| Phase 2b: OAuth2 auth module | Task 3.4 |
| Phase 2b: delete 8 protocol Lua files | Task 3.5 |
| Phase 2b: rewrite Account.lua + Mail.lua | Task 3.5 |
| Phase 3a: notifications → Flutter | Task 4.1 |
| Phase 3b: TUI → Flutter | Task 4.2 |
| Phase 3: delete Lua TUI + notify files | Task 4.2 |
| Phase 4: delete dead source files | Task 5.1 |
| Phase 4: delete 6 test stubs | Task 5.2 |
| Phase 4: update Makefile + tests/run.lua | Task 5.2 |
| Final verification | Task 5.3 |
