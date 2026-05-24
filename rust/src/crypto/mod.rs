// crypto/mod.rs — 密钥管理模块组入口
// 密钥管理：rand/sha2/hmac 密钥派生 + aes-gcm 密钥库加密

pub mod keygen;
pub mod keystore;
pub mod cryptoutils;

use std::collections::{HashMap, HashSet};
use std::sync::{OnceLock, RwLock};

#[derive(Clone)]
pub struct KeyInfo {
    pub key_id: String,
    pub key_type: String,
    pub algorithm: String,
    pub key: Option<Vec<u8>>,
    pub usage: Vec<String>,
    pub created: i64,
    pub expires: i64,
    pub metadata: HashMap<String, String>,
    pub fingerprint: String,
    pub status: String,
}

pub struct KeyStore {
    pub keys: HashMap<String, KeyInfo>,
    pub keyring: HashMap<String, Vec<String>>,
    pub revoked: HashSet<String>,
    pub locked: bool,
    pub master_key: Option<[u8; 32]>,
}

static STORE: OnceLock<RwLock<KeyStore>> = OnceLock::new();

pub(crate) fn get_store() -> &'static RwLock<KeyStore> {
    STORE.get_or_init(|| {
        RwLock::new(KeyStore {
            keys: HashMap::new(),
            keyring: HashMap::new(),
            revoked: HashSet::new(),
            locked: false,
            master_key: None,
        })
    })
}

use mlua::{Lua, Result as LuaResult, Table};

/// 注册 ext.crypto 子表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let crypto = lua.create_table()?;
    crypto.set("gen_symmetric", lua.create_function(keygen::gen_symmetric)?)?;
    crypto.set("gen_keypair", lua.create_function(keygen::gen_keypair)?)?;
    crypto.set("gen_session", lua.create_function(keygen::gen_session)?)?;
    crypto.set("derive_key", lua.create_function(keygen::derive_key)?)?;
    crypto.set(
        "random_bytes",
        lua.create_function(keygen::random_bytes_lua)?,
    )?;
    crypto.set("store", lua.create_function(keystore::store_key)?)?;
    crypto.set("get", lua.create_function(keystore::get_key)?)?;
    crypto.set("delete", lua.create_function(keystore::delete_key)?)?;
    crypto.set("list", lua.create_function(keystore::list_keys)?)?;
    crypto.set("rotate", lua.create_function(keystore::rotate_key)?)?;
    crypto.set("revoke", lua.create_function(keystore::revoke_key)?)?;
    crypto.set("import", lua.create_function(keystore::import_key)?)?;
    crypto.set("export", lua.create_function(keystore::export_key)?)?;
    crypto.set("lock", lua.create_function(keystore::lock_store)?)?;
    crypto.set("unlock", lua.create_function(keystore::unlock_store)?)?;
    crypto.set("save", lua.create_function(keystore::save_store)?)?;
    crypto.set("load", lua.create_function(keystore::load_store)?)?;
    crypto.set("is_locked", lua.create_function(keystore::is_locked)?)?;

    // 注册加密工具函数 (替代 Lua XiYuanCryptoUtils)
    cryptoutils::register_utils(lua, &crypto)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("crypto", crypto)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
