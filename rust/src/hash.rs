// hash.rs — 哈希模块
// 纯 Rust sha2/sha1/md-5/hmac，create_module 模式。

use anyhow;
use hmac::{Hmac, Mac};
use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods};
use sha2::{Digest, Sha256, Sha384, Sha512};
use std::sync::Mutex;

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
                HashInner::Md5(h) => format!("{:x}", h.finalize()),
                HashInner::Sha1(h) => format!("{:x}", h.finalize()),
                HashInner::Sha256(h) => format!("{:x}", h.finalize()),
                HashInner::Sha384(h) => format!("{:x}", h.finalize()),
                HashInner::Sha512(h) => format!("{:x}", h.finalize()),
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
                "md5" => format!("{:x}", md5::Md5::digest(bytes)),
                "sha1" | "sha" => {
                    let mut h = sha1::Sha1::new();
                    h.update(bytes);
                    format!("{:x}", h.finalize())
                }
                "sha256" => format!("{:x}", Sha256::digest(bytes)),
                "sha384" => format!("{:x}", Sha384::digest(bytes)),
                "sha512" => format!("{:x}", Sha512::digest(bytes)),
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
                        format!("{:x}", mac.finalize().into_bytes())
                    }
                    "sha512" => {
                        let mut mac = HmacSha512::new_from_slice(key)
                            .map_err(|e| mlua::Error::external(anyhow::anyhow!("{}", e)))?;
                        mac.update(&data);
                        format!("{:x}", mac.finalize().into_bytes())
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
