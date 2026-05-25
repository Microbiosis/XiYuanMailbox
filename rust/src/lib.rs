mod frb_generated; /* AUTO INJECTED BY flutter_rust_bridge. */
// xiyuan-core — Rust 宿主机运行时
//
// 架构原则（v5）：
//   - API 调用: VmPool 瞬态 VM — 每次请求借独立 VM，用完归还（零状态泄漏）。
//   - API 初始化: LuaHost 单例 — 仅用于全局配置（DATA_ROOT），不用于业务调用。
//   - 主会话: main.rs 创建独立 VM — 与 API 路径完全隔离。
//   - 模块嵌入: include_dir! 编译期焊死 Lua 源码至 package.preloaded。
//   - 数据库: Write Actor 模式 — 写操作经 mpsc channel 串行化，读操作通过 Arc<Database> MVCC 事务。

pub mod ai;
pub mod api;
pub mod bayes;
pub mod buffer;
pub mod canvas;
pub mod canvas_lua;
pub mod cleanup;
pub mod config;
pub mod crypto;
pub mod e2ee;
pub mod encoding;
pub mod export;
pub mod event_bus;
pub mod event_lua;
pub mod feed;
pub mod hash;
pub mod json;
pub mod log;
pub mod lru_cache;
pub mod lua_host;
pub mod mail;
pub mod maildir;
pub mod manifest;
pub mod mbox;
pub mod mime;
pub mod offline;
pub mod pgp;
pub mod platform;
pub mod plugin_loader;
pub mod plugin_sandbox;
pub mod protocol;
pub mod rule;
pub mod socket;
pub mod spell;
pub mod storage;
pub mod string;
pub mod template;
pub mod tls;
pub mod vault;
pub mod vm_pool;
pub mod watchdog;
pub mod wasm;
pub mod webdav;

use include_dir::{include_dir, Dir};
use mlua::{Lua, Result as LuaResult, Table};
use rand08::rngs::OsRng;
use rand08::RngCore;
use std::time::{SystemTime, UNIX_EPOCH};
use tracing::debug;

/// 编译期嵌入 Lua 源码目录（38 个 .lua 文件焊进二进制数据段）
static LUA_SOURCES: Dir<'_> = include_dir!("$CARGO_MANIFEST_DIR/../src");

// ═══════════════════════════════════════════════════════════
// 共享工具函数
// ═══════════════════════════════════════════════════════════

/// Unix 时间戳（秒）
pub(crate) fn now() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64
}

/// 安全随机字节
pub(crate) fn random_bytes(size: usize) -> Vec<u8> {
    let mut buf = vec![0u8; size];
    OsRng.fill_bytes(&mut buf);
    buf
}

// ═══════════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════════

/// 将 Rust 原生模块注入 Lua VM 的 package.preloaded
pub fn register_modules(lua: &Lua) -> LuaResult<()> {
    // ext 全局表
    let ext = lua.create_table_with_capacity(0, 8)?;
    ext.set(
        "is_available",
        lua.create_function(|_, name: String| {
            Ok(matches!(
                name.as_str(),
                "socket"
                    | "hash"
                    | "json"
                    | "tls"
                    | "bayes"
                    | "vault"
                    | "webdav"
                    | "feed"
                    | "ai"
                    | "pgp"
                    | "encoding"
                    | "mbox"
                    | "platform"
                    | "mime"
                    | "spell"
                    | "crypto"
                    | "rule"
                    | "e2ee"
                    | "offline"
                    | "cleanup"
                    | "mail"
                    | "string"
                    | "maildir"
                    | "export"
                    | "template"
                    | "config"
                    | "log"
            ))
        })?,
    )?;

    // 注册各模块到 ext 表（直接可访问）
    ext.set("socket", socket::create_module(lua)?)?;
    ext.set("hash", hash::create_module(lua)?)?;
    ext.set("json", json::create_module(lua)?)?;
    ext.set("tls", tls::create_module(lua)?)?;
    ext.set("bayes", bayes::create_module(lua)?)?;
    ext.set("vault", vault::create_module(lua)?)?;
    ext.set("webdav", webdav::create_module(lua)?)?;
    ext.set("feed", feed::create_module(lua)?)?;
    ext.set("ai", ai::create_module(lua)?)?;
    ext.set("pgp", pgp::create_module(lua)?)?;
    ext.set("encoding", encoding::create_module(lua)?)?;
    ext.set("mbox", mbox::create_module(lua)?)?;
    ext.set("maildir", maildir::create_module(lua)?)?;
    ext.set("export", export::create_module(lua)?)?;
    ext.set("template", template::create_module(lua)?)?;
    ext.set("config", config::create_module(lua)?)?;
    ext.set("log", log::create_module(lua)?)?;
    ext.set("wasm", wasm::create_module(lua)?)?;

    // 字符串工具 (使用 register 模式)
    string::register(lua, &ext)?;

    // 活跃账户设置 — init.lua 调用, 存入 Rust OnceLock → 所有 VM 共享
    ext.set(
        "set_active_account",
        lua.create_function(|_, json: String| {
            let _ = crate::api::ACTIVE_ACCOUNT.set(json);
            Ok(true)
        })?,
    )?;

    lua.globals().set("ext", ext)?;

    // 注册 platform 子模块 (需要 ext 已在全局表中)
    platform::register(lua)?;

    // 注册 mime 子模块
    mime::register(lua)?;

    // 注册 spell 子模块
    spell::register(lua)?;

    // 注册 crypto 子模块
    crypto::register(lua)?;

    // 注册 rule 子模块
    rule::register(lua)?;

    // 注册 e2ee / offline / cleanup 子模块
    e2ee::register(lua)?;
    offline::register(lua)?;
    cleanup::register(lua)?;

    // 注册 protocol 子模块 (IMAP/SMTP/POP3)
    protocol::register(lua)?;

    // 通过 Lua 代码注册 preloaded + loaded（绕过 mlua Table 引用问题）
    lua.load(
        r#"
        local preload = package.preloaded or {}
        package.preloaded = preload
        local loaded = package.loaded or {}
        package.loaded = loaded
        -- 同时注册 preloaded（require 首次加载用）和 loaded（require 缓存查找）
        local function reg(name, mod)
            preload["ext.bindings." .. name] = function() return mod end
            loaded["ext.bindings." .. name] = mod
        end
        reg("socket",  ext.socket)
        reg("hash",    ext.hash)
        reg("json",    ext.json)
        reg("tls",     ext.tls)
        reg("bayes",   ext.bayes)
        reg("vault",   ext.vault)
        reg("webdav",  ext.webdav)
        reg("feed",    ext.feed)
        reg("ai",      ext.ai)
        reg("pgp",     ext.pgp)
        reg("encoding", ext.encoding)
        reg("mbox",     ext.mbox)
        reg("maildir",  ext.maildir)
        reg("export",   ext.export)
        reg("template", ext.template)
        reg("config",   ext.config)
        reg("log",      ext.log)
        reg("string",   ext.string)
        reg("platform", ext.platform)
        reg("mime",     ext.mime)
        reg("spell",    ext.spell)
        reg("crypto",   ext.crypto)
        reg("rule",     ext.rule)
        reg("e2ee",     ext.e2ee)
        reg("offline",  ext.offline)
        reg("cleanup",  ext.cleanup)
        reg("mail",     ext.mail)
    "#,
    )
    .exec()?;

    // 占位 mail_* 函数（Lua 业务层接入后覆盖）
    register_mail_stubs(lua)?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 瞬态 VM
// ═══════════════════════════════════════════════════════════

/// 创建全新的 Lua VM，注册所有原生模块 + Lua 业务层源码
/// 每次调用都是干净的新 VM，零状态泄漏
pub fn new_vm() -> LuaResult<Lua> {
    let lua = Lua::new();

    // GC 设置为增量模式
    lua.load(
        r#"
        pcall(collectgarbage, "param", "mode", "incremental")
        pcall(collectgarbage, "param", "stepmul", 300)
        pcall(collectgarbage, "param", "pause", 110)
    "#,
    )
    .exec()
    .ok();

    register_modules(&lua)?;

    // 嵌入 Lua 业务层源码（38 个 .lua → package.preloaded）
    embed_core(&lua).map_err(|e| mlua::Error::external(format!("{e}")))?;

    // 加载 ext_mail.lua 适配层（第 39 个，覆盖 Rust 占位函数）
    match lua.load(include_str!("ext_mail.lua")).exec() {
        Ok(_) => debug!("ext_mail.lua 已加载"),
        Err(e) => debug!("ext_mail.lua 加载失败（使用占位）: {e}"),
    }

    Ok(lua)
}

// ═══════════════════════════════════════════════════════════
// 占位函数（Lua 业务层接入前使用）
// ═══════════════════════════════════════════════════════════

fn register_mail_stubs(lua: &Lua) -> LuaResult<()> {
    let ext: Table = lua.globals().get("ext")?;

    // 占位函数仅在 ext_mail.lua 加载失败时使用（极罕见），
    // 使用 serde_json 安全序列化避免 JSON 结构注入
    ext.set(
        "mail_list",
        lua.create_function(|_, (folder, limit, offset): (String, u32, u32)| {
            let stub = serde_json::json!([{
                "id": format!("stub-1-{folder}"),
                "from": "stub@xiyan.dev",
                "to": "you@example.com",
                "subject": format!("汐源邮箱 ({folder}:{offset}/{limit})"),
                "body": "EventBus 已就绪，等待 Lua 业务层接入。",
                "date": "2026-05-09T10:00:00Z",
                "is_read": false,
                "is_starred": true,
                "tags": ["v3.5.0"],
                "attachments": [],
                "message_id": serde_json::Value::Null,
                "cc": serde_json::Value::Null,
            }]);
            Ok(stub.to_string())
        })?,
    )?;

    ext.set(
        "mail_get",
        lua.create_function(|_, _mail_id: String| {
            let stub = serde_json::json!({
                "id": "stub-detail",
                "from": "stub@xiyan.dev",
                "to": "you@example.com",
                "subject": "邮件详情",
                "body": "占位邮件正文。\n\nEventBus 架构已就绪。",
                "date": "2026-05-09T10:00:00Z",
                "is_read": true,
                "is_starred": false,
                "tags": [],
                "attachments": [],
                "message_id": serde_json::Value::Null,
                "cc": serde_json::Value::Null,
            });
            Ok(stub.to_string())
        })?,
    )?;

    ext.set(
        "mail_send",
        lua.create_function(|_, _params: Table| {
            Ok(r#"{"success":true,"message":"占位发送成功"}"#.to_string())
        })?,
    )?;

    ext.set(
        "mail_delete",
        lua.create_function(|_, _mail_id: String| Ok("true".to_string()))?,
    )?;

    ext.set(
        "mail_search",
        lua.create_function(|_, _query: String| {
            let stub = serde_json::json!({
                "mails": [{
                    "id": "search-1",
                    "from": "stub@xiyan.dev",
                    "to": "you@example.com",
                    "subject": "搜索结果",
                    "body": "搜索占位正文",
                    "date": "2026-05-09T10:00:00Z",
                    "is_read": false,
                    "is_starred": false,
                    "tags": [],
                    "attachments": [],
                    "message_id": serde_json::Value::Null,
                    "cc": serde_json::Value::Null,
                }],
                "total": 1,
            });
            Ok(stub.to_string())
        })?,
    )?;

    ext.set(
        "mail_toggle_star",
        lua.create_function(|_, _mail_id: String| Ok("true".to_string()))?,
    )?;

    ext.set(
        "mail_toggle_read",
        lua.create_function(|_, _mail_id: String| Ok("true".to_string()))?,
    )?;

    ext.set("account_info", lua.create_function(|_, _: ()| {
        Ok(r#"{"name":"默认账户","email":"stub@xiyan.dev","provider":"xiyuan","connected":true}"#.to_string())
    })?)?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// Lua 源码嵌入（编译期焊进二进制，零文件 I/O）
// ═══════════════════════════════════════════════════════════

/// 将编译期嵌入的 Lua 模块注册到 package.preloaded
fn embed_core(lua: &Lua) -> anyhow::Result<()> {
    let preload: Table = lua.globals().get::<Table>("package")?.get("preloaded")?;

    let mut count = 0usize;
    embed_dir(lua, &LUA_SOURCES, "", &preload, &mut count)?;
    debug!("已嵌入 {count} 个 Lua 核心模块到内存");
    Ok(())
}

fn embed_dir(
    lua: &Lua,
    dir: &Dir<'_>,
    prefix: &str,
    preload: &Table,
    count: &mut usize,
) -> mlua::Result<()> {
    for entry in dir.entries() {
        match entry {
            include_dir::DirEntry::Dir(sub) => {
                let p = if prefix.is_empty() {
                    sub.path().to_string_lossy().into_owned()
                } else {
                    format!("{}/{}", prefix, sub.path().to_string_lossy())
                };
                embed_dir(lua, sub, &p, preload, count)?;
            }
            include_dir::DirEntry::File(f) => {
                let path = f.path().to_string_lossy();
                if !path.ends_with(".lua") {
                    continue;
                }

                let mod_path = if prefix.is_empty() {
                    path.replace('/', ".").trim_end_matches(".lua").to_string()
                } else {
                    let rel = path.strip_prefix(&format!("{prefix}/")).unwrap_or(&path);
                    format!(
                        "{prefix}.{}",
                        rel.replace('/', ".").trim_end_matches(".lua")
                    )
                };

                let src = f.contents().to_vec();
                let key = mod_path.clone();
                let err_path = mod_path.clone();
                preload.set(
                    key,
                    lua.create_function(move |lua, _: ()| {
                        let s = String::from_utf8_lossy(&src).to_string();
                        lua.load(&s)
                            .eval::<mlua::Value>()
                            .map_err(|e| mlua::Error::external(format!("{err_path}: {e}")))
                    })?,
                )?;
                *count += 1;
            }
        }
    }
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fresh_vm_no_state_leak() {
        let vm1 = new_vm().unwrap();
        // 在 vm1 的 _G 中写入脏数据
        vm1.load("_DIRTY = 'yes'").exec().unwrap();
        drop(vm1);

        // vm2 是全新的 VM，不应有任何 vm1 的残留
        let vm2 = new_vm().unwrap();
        let dirty: Option<String> = vm2.globals().get("_DIRTY").ok();
        assert!(dirty.is_none());
    }

    #[test]
    fn require_bindings() {
        let lua = Lua::new();
        crate::register_modules(&lua).unwrap();

        // Lua 5.5 require 需 package.loaded 中有条目才能找到 preloaded 模块
        let json: Table = lua
            .load("return require('ext.bindings.json')")
            .eval()
            .unwrap();
        assert!(json.contains_key("parse").unwrap());
        assert!(json.contains_key("stringify").unwrap());
    }

    #[test]
    fn ext_direct_access() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.json ~= nil)").exec().unwrap();
    }

    #[test]
    fn is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua
            .load("return ext.is_available('platform')")
            .eval()
            .unwrap();
        assert!(r);
    }

    #[test]
    fn platform_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.platform ~= nil)").exec().unwrap();
        lua.load("assert(ext.platform.fs ~= nil)").exec().unwrap();
        lua.load("assert(ext.platform.system ~= nil)")
            .exec()
            .unwrap();
    }

    #[test]
    fn mime_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.mime ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.parse ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.build ~= nil)").exec().unwrap();
        lua.load("assert(ext.mime.base64_encode ~= nil)")
            .exec()
            .unwrap();
        lua.load("assert(ext.mime.qp_decode ~= nil)")
            .exec()
            .unwrap();
    }

    #[test]
    fn mime_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('mime')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn mime_base64_roundtrip() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local original = "Hello, World!"
            local encoded = ext.mime.base64_encode(original, 0)
            local decoded = ext.mime.base64_decode(encoded)
            assert(decoded == original, "base64 roundtrip failed")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn mime_qp_roundtrip() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local original = "Hello World! = test line"
            local encoded = ext.mime.qp_encode(original, 76)
            local decoded = ext.mime.qp_decode(encoded)
            assert(decoded == original, "QP roundtrip failed: got " .. decoded)
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn mime_parse_simple() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local raw = "From: sender@test.com\r\nTo: rcpt@test.com\r\nSubject: Test\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nHello World"
            local msg = ext.mime.parse(raw)
            assert(msg.headers ~= nil, "headers missing")
            assert(msg.content_type ~= nil, "content_type missing")
            assert(msg.content_type.type == "text", "wrong type: " .. (msg.content_type.type or "nil"))
            assert(msg.content_type.subtype == "plain", "wrong subtype")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn mime_parse_content_type() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local ct = ext.mime.parse_content_type('text/plain; charset="utf-8"; boundary=abc')
            assert(ct.type == "text", "wrong type: " .. ct.type)
            assert(ct.subtype == "plain", "wrong subtype: " .. ct.subtype)
            assert(ct.params.charset == "utf-8", "wrong charset")
            assert(ct.params.boundary == "abc", "wrong boundary")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn mime_format_date() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local date = ext.mime.format_date(0)
            assert(type(date) == "string", "not a string")
            assert(#date > 20, "date too short: " .. date)
        "#,
        )
        .exec()
        .unwrap();
    }

    // Spell 测试使用静态互斥锁序列化（全局 OnceLock 状态跨 VM 共享）
    static SPELL_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

    #[test]
    fn spell_module_registered() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load("assert(ext.spell ~= nil)").exec().unwrap();
        lua.load("assert(ext.spell.init ~= nil)").exec().unwrap();
        lua.load("assert(ext.spell.has_word ~= nil)")
            .exec()
            .unwrap();
        lua.load("assert(ext.spell.suggest ~= nil)").exec().unwrap();
    }

    #[test]
    fn spell_is_available() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('spell')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn spell_init_and_check() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            assert(ext.spell.has_word("hello"), "hello should exist")
            assert(ext.spell.has_word("email"), "email should exist")
            assert(not ext.spell.has_word("xyznonexistent"), "fake word should not exist")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_add_and_remove_word() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            ext.spell.add_word("microbiosis")
            assert(ext.spell.has_word("microbiosis"), "added word should exist")
            ext.spell.remove_word("microbiosis")
            assert(not ext.spell.has_word("microbiosis"), "removed word should not exist")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_suggest() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            local suggestions = ext.spell.suggest("recieve", 3)
            assert(#suggestions > 0, "should have suggestions")
            assert(suggestions[1] == "receive", "first suggestion should be receive")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn spell_check_text() {
        let _guard = SPELL_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.spell.init("./data/dictionaries", "en_US")
            local result = ext.spell.check_text("hello wrld xyz123")
            assert(result.errors ~= nil, "errors table missing")
            assert(result.stats ~= nil, "stats table missing")
            assert(result.stats.words_checked >= 2, "should check at least 2 words")
        "#,
        )
        .exec()
        .unwrap();
    }

    static CRYPTO_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

    #[test]
    fn crypto_module_registered() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load("assert(ext.crypto ~= nil)").exec().unwrap();
        lua.load("assert(ext.crypto.gen_symmetric ~= nil)")
            .exec()
            .unwrap();
        lua.load("assert(ext.crypto.store ~= nil)").exec().unwrap();
        lua.load("assert(ext.crypto.lock ~= nil)").exec().unwrap();
    }

    #[test]
    fn crypto_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua
            .load("return ext.is_available('crypto')")
            .eval()
            .unwrap();
        assert!(r);
    }

    #[test]
    fn crypto_gen_symmetric() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local key = ext.crypto.gen_symmetric("AES-256")
            assert(key ~= nil)
            assert(key.key_id ~= nil, "key_id missing")
            assert(type(key.key) == "string", "key not a string")
            assert(#key.key == 32, "wrong key size: " .. #key.key)
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn crypto_store_and_get() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local key = ext.crypto.gen_symmetric("AES-256")
            local ok = ext.crypto.store(key.key_id, key)
            assert(ok, "store failed")
            local got = ext.crypto.get(key.key_id)
            assert(got ~= nil, "get failed")
            assert(got.key_id == key.key_id, "key_id mismatch")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn crypto_lock_unlock() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            assert(ext.crypto.is_locked() == false, "should not be locked initially")
            ext.crypto.lock()
            assert(ext.crypto.is_locked(), "should be locked")
            ext.crypto.unlock("test_password")
            assert(ext.crypto.is_locked() == false, "should be unlocked")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn crypto_list_and_delete() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local key1 = ext.crypto.gen_symmetric("AES-256")
            local key2 = ext.crypto.gen_symmetric("AES-256")
            ext.crypto.store(key1.key_id, key1)
            ext.crypto.store(key2.key_id, key2)
            local list = ext.crypto.list()
            assert(#list >= 2, "list too short: " .. #list)
            ext.crypto.delete(key1.key_id)
            local list2 = ext.crypto.list()
            assert(#list2 == #list - 1, "delete didn't reduce count")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn crypto_derive_key() {
        let _guard = CRYPTO_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local derived = ext.crypto.derive_key("password123", "saltsalt", "AES-256")
            assert(derived ~= nil)
            assert(type(derived.key) == "string")
            assert(#derived.key == 32, "wrong derived key size")
        "#,
        )
        .exec()
        .unwrap();
    }

    static RULE_TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

    #[test]
    fn rule_module_registered() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load("assert(ext.rule ~= nil)").exec().unwrap();
        lua.load("assert(ext.rule.add_rule ~= nil)").exec().unwrap();
        lua.load("assert(ext.rule.evaluate ~= nil)").exec().unwrap();
    }

    #[test]
    fn rule_is_available() {
        let lua = new_vm().unwrap();
        let r: bool = lua.load("return ext.is_available('rule')").eval().unwrap();
        assert!(r);
    }

    #[test]
    fn rule_add_and_remove() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local rule = { id = "r1", name = "Test", conditions = {
                { field = "subject", operator = "contains", value = "hello" }
            }, actions = {{ type = "mark_read" }} }
            ext.rule.add_rule(rule)
            assert(ext.rule.get_rule("r1") ~= nil, "rule should exist")
            ext.rule.remove_rule("r1")
            assert(ext.rule.get_rule("r1") == nil, "rule should be removed")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn rule_evaluate() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.rule.add_rule({ id = "r2", name = "Spam",
                conditions = { { field = "subject", operator = "contains", value = "spam" } },
                actions = {{ type = "move_to_trash" }}
            })
            local r = ext.rule.get_rule("r2")
            assert(r ~= nil, "rule not stored")
            assert(r.conditions ~= nil, "conditions missing")
            assert(r.enabled == true, "enabled should default true, got: " .. tostring(r.enabled))
            local mail = { subject = "This is SPAM mail" }
            local matched = ext.rule.evaluate("r2", mail)
            assert(matched, "rule should match")
            ext.rule.remove_rule("r2")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn rule_get_rules() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.rule.add_rule({ id = "r3", name = "A", priority = 5 })
            ext.rule.add_rule({ id = "r4", name = "B", priority = 10 })
            local ids = ext.rule.get_rules()
            assert(#ids >= 2, "should have at least 2 rules")
            -- highest priority should come first
            local found_high = false
            for _, id in ipairs(ids) do if id == "r4" then found_high = true; break end end
            assert(found_high, "r4 (highest priority) should be in list")
            ext.rule.remove_rule("r3")
            ext.rule.remove_rule("r4")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn rule_execute() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.rule.add_rule({ id = "r5", name = "Match", conditions = {
                { field = "from", operator = "contains", value = "test" }
            }, actions = {{ type = "mark_read" }} })
            local mail = { from = "test@example.com" }
            local result = ext.rule.execute(mail)
            assert(#result.matched_ids == 1, "should have 1 match")
            assert(#result.actions == 1, "should have 1 action")
            ext.rule.remove_rule("r5")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn rule_set_enabled() {
        let _guard = RULE_TEST_LOCK.lock().unwrap();
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.rule.add_rule({ id = "r6", name = "Toggle" })
            ext.rule.set_enabled("r6", false)
            local r = ext.rule.get_rule("r6")
            assert(r.enabled == false, "should be disabled")
            ext.rule.set_enabled("r6", true)
            r = ext.rule.get_rule("r6")
            assert(r.enabled == true, "should be enabled")
            ext.rule.remove_rule("r6")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn e2ee_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.e2ee ~= nil)").exec().unwrap();
        lua.load("assert(ext.e2ee.create_session ~= nil)")
            .exec()
            .unwrap();
    }

    #[test]
    fn e2ee_create_and_close_session() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local s = ext.e2ee.create_session("peer1")
            assert(s.id ~= nil, "session id missing")
            assert(s.state == "active")
            ext.e2ee.close_session(s.id)
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn e2ee_encrypt_decrypt() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local s = ext.e2ee.create_session("peer1")
            local ct = ext.e2ee.encrypt(s.id, "Hello World")
            assert(ct ~= nil, "encrypt failed")
            local pt = ext.e2ee.decrypt(s.id, ct)
            assert(pt == "Hello World", "decrypt mismatch")
            ext.e2ee.close_session(s.id)
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn offline_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.offline ~= nil)").exec().unwrap();
        lua.load("assert(ext.offline.enqueue ~= nil)")
            .exec()
            .unwrap();
        lua.load("assert(ext.offline.dequeue ~= nil)")
            .exec()
            .unwrap();
    }

    #[test]
    fn offline_enqueue_dequeue() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            ext.offline.enqueue("send_mail", { to = "test@test.com" }, 1)
            assert(ext.offline.size() == 1, "size should be 1")
            local op = ext.offline.dequeue()
            assert(op ~= nil, "dequeue should return op")
            assert(op.type == "send_mail")
            assert(ext.offline.size() == 0, "size should be 0 after dequeue")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn cleanup_module_registered() {
        let lua = new_vm().unwrap();
        lua.load("assert(ext.cleanup ~= nil)").exec().unwrap();
        lua.load("assert(ext.cleanup.analyze ~= nil)")
            .exec()
            .unwrap();
        lua.load("assert(ext.cleanup.start_wizard ~= nil)")
            .exec()
            .unwrap();
    }

    #[test]
    fn cleanup_wizard_steps() {
        let lua = new_vm().unwrap();
        lua.load(
            r#"
            local step = ext.cleanup.start_wizard("quick_clean")
            assert(step == "analyzing")
            step = ext.cleanup.next_step()
            assert(step == "results")
            step = ext.cleanup.next_step()
            assert(step == "select_items")
        "#,
        )
        .exec()
        .unwrap();
    }
}
