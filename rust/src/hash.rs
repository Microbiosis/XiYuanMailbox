// hash.rs — 哈希模块
// 纯 Rust sha2/sha1/md-5/hmac，create_module 模式。

use anyhow;
use hmac::{Hmac, KeyInit, Mac};
use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods};
use sha2::{Digest, Sha256, Sha384, Sha512};
use std::sync::Mutex;

fn to_hex(bytes: &[u8]) -> String {
    use std::fmt::Write;
    bytes
        .iter()
        .fold(String::with_capacity(bytes.len() * 2), |mut s, b| {
            let _ = write!(s, "{:02x}", b);
            s
        })
}

type HmacSha256 = Hmac<Sha256>;
type HmacSha512 = Hmac<Sha512>;

enum HashInner {
    Md5(md5::Md5),
    Sha1(sha1::Sha1),
    Sha256(Sha256),
    Sha384(Sha384),
    Sha512(Sha512),
}

pub struct XiYuanHash {
    inner: Mutex<Option<HashInner>>,
    algo: String,
}

impl XiYuanHash {
    fn new(algo: &str) -> Option<Self> {
        let inner = match algo {
            "md5" => HashInner::Md5(md5::Md5::new()),
            "sha1" | "sha" => HashInner::Sha1(sha1::Sha1::new()),
            "sha256" => HashInner::Sha256(Sha256::new()),
            "sha384" => HashInner::Sha384(Sha384::new()),
            "sha512" => HashInner::Sha512(Sha512::new()),
            _ => return None,
        };
        Some(Self {
            inner: Mutex::new(Some(inner)),
            algo: algo.into(),
        })
    }

    fn finalize_hex(&self) -> LuaResult<String> {
        let mut guard = self.inner.lock().unwrap();
        match guard.take() {
            Some(h) => Ok(match h {
                HashInner::Md5(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha1(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha256(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha384(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha512(h) => to_hex(h.finalize().as_slice()),
            }),
            None => Err(mlua::Error::external("already finalized")),
        }
    }
}

impl UserData for XiYuanHash {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method("update", |_, this, data: mlua::String| {
            let mut guard = this.inner.lock().unwrap();
            if let Some(ref mut h) = *guard {
                let bytes = data.as_bytes();
                match h {
                    HashInner::Md5(h) => h.update(bytes),
                    HashInner::Sha1(h) => h.update(bytes),
                    HashInner::Sha256(h) => h.update(bytes),
                    HashInner::Sha384(h) => h.update(bytes),
                    HashInner::Sha512(h) => h.update(bytes),
                }
                Ok(true)
            } else {
                Err(mlua::Error::external("not initialized"))
            }
        });

        methods.add_method("final", |_, this, (): ()| this.finalize_hex());

        methods.add_method("reset", |_, this, (): ()| {
            let mut guard = this.inner.lock().unwrap();
            *guard = XiYuanHash::new(&this.algo)
                .and_then(|h| h.inner.into_inner().ok())
                .ok_or_else(|| mlua::Error::external("unknown algorithm"))?;
            Ok(true)
        });
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 4)?;

    // digest(algo, data) -> hex
    m.set(
        "digest",
        lua.create_function(|_, (algo, data): (String, mlua::String)| {
            let bytes = data.as_bytes();
            let hex = match algo.as_str() {
                "md5" => to_hex(md5::Md5::digest(bytes).as_slice()),
                "sha1" | "sha" => {
                    let mut h = sha1::Sha1::new();
                    h.update(bytes);
                    to_hex(h.finalize().as_slice())
                }
                "sha256" => to_hex(Sha256::digest(bytes).as_slice()),
                "sha384" => to_hex(Sha384::digest(bytes).as_slice()),
                "sha512" => to_hex(Sha512::digest(bytes).as_slice()),
                _ => return Err(mlua::Error::external(format!("unsupported: {}", algo))),
            };
            Ok(hex)
        })?,
    )?;

    // hmac(algo, data, key) -> hex
    m.set(
        "hmac",
        lua.create_function(
            |_, (algo, data, key): (String, mlua::String, mlua::String)| {
                let data = data.as_bytes();
                let key = &*key.as_bytes();
                let hex = match algo.as_str() {
                    "sha256" => {
                        let mut mac = HmacSha256::new_from_slice(key)
                            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;
                        mac.update(&data);
                        to_hex(mac.finalize().into_bytes().as_slice())
                    }
                    "sha512" => {
                        let mut mac = HmacSha512::new_from_slice(key)
                            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;
                        mac.update(&data);
                        to_hex(mac.finalize().into_bytes().as_slice())
                    }
                    _ => return Err(mlua::Error::external(format!("unsupported HMAC: {}", algo))),
                };
                Ok(hex)
            },
        )?,
    )?;

    // new(algo) -> XiYuanHash
    m.set(
        "new",
        lua.create_function(|lua, algo: String| {
            XiYuanHash::new(&algo)
                .map(|h| lua.create_userdata(h))
                .transpose()?
                .ok_or_else(|| mlua::Error::external(format!("unsupported: {}", algo)))
        })?,
    )?;

    Ok(m)
}
