// hash.rs — 哈希模块
// 纯 Rust sha2/sha1/md-5/hmac，create_module 模式。
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use hmac::{Hmac, KeyInit, Mac};
use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods};
use sha2::{Digest, Sha256, Sha384, Sha512};
use std::sync::Mutex;

fn to_hex(bytes: &[u8]) -> String {
    crate::encoding::hex_encode(bytes)
}

type HmacSha256 = Hmac<Sha256>;
type HmacSha512 = Hmac<Sha512>;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 一次性哈希（digest）→ 十六进制字符串
pub fn hash_digest(algo: &str, data: &[u8]) -> Result<String, String> {
    let hex = match algo {
        "md5" => to_hex(md5::Md5::digest(data).as_slice()),
        "sha1" | "sha" => {
            let mut h = sha1::Sha1::new();
            h.update(data);
            to_hex(h.finalize().as_slice())
        }
        "sha256" => to_hex(Sha256::digest(data).as_slice()),
        "sha384" => to_hex(Sha384::digest(data).as_slice()),
        "sha512" => to_hex(Sha512::digest(data).as_slice()),
        _ => return Err(format!("unsupported: {algo}")),
    };
    Ok(hex)
}

/// HMAC → 十六进制字符串
pub fn hash_hmac(algo: &str, data: &[u8], key: &[u8]) -> Result<String, String> {
    let hex = match algo {
        "sha256" => {
            let mut mac = HmacSha256::new_from_slice(key)
                .map_err(|e| format!("HMAC init: {e}"))?;
            mac.update(data);
            to_hex(mac.finalize().into_bytes().as_slice())
        }
        "sha512" => {
            let mut mac = HmacSha512::new_from_slice(key)
                .map_err(|e| format!("HMAC init: {e}"))?;
            mac.update(data);
            to_hex(mac.finalize().into_bytes().as_slice())
        }
        _ => return Err(format!("unsupported HMAC: {algo}")),
    };
    Ok(hex)
}

// ═══════════════════════════════════════
// 增量哈希（UserData 模式）
// ═══════════════════════════════════════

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
    pub fn new(algo: &str) -> Option<Self> {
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

    pub fn update(&self, data: &[u8]) -> Result<(), String> {
        let mut guard = self.inner.lock().unwrap();
        if let Some(ref mut h) = *guard {
            match h {
                HashInner::Md5(h) => h.update(data),
                HashInner::Sha1(h) => h.update(data),
                HashInner::Sha256(h) => h.update(data),
                HashInner::Sha384(h) => h.update(data),
                HashInner::Sha512(h) => h.update(data),
            }
            Ok(())
        } else {
            Err("already finalized".into())
        }
    }

    pub fn finalize_hex(&self) -> Result<String, String> {
        let mut guard = self.inner.lock().unwrap();
        match guard.take() {
            Some(h) => Ok(match h {
                HashInner::Md5(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha1(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha256(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha384(h) => to_hex(h.finalize().as_slice()),
                HashInner::Sha512(h) => to_hex(h.finalize().as_slice()),
            }),
            None => Err("already finalized".into()),
        }
    }

    pub fn reset(&self) -> Result<(), String> {
        let mut guard = self.inner.lock().unwrap();
        *guard = XiYuanHash::new(&self.algo)
            .and_then(|h| h.inner.into_inner().ok())
            .ok_or_else(|| "unknown algorithm".to_string())?;
        Ok(())
    }
}

impl UserData for XiYuanHash {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method("update", |_, this, data: mlua::String| {
            this.update(&data.as_bytes()).map_err(mlua::Error::external)?;
            Ok(true)
        });

        methods.add_method("final", |_, this, (): ()| {
            this.finalize_hex().map_err(mlua::Error::external)
        });

        methods.add_method("reset", |_, this, (): ()| {
            this.reset().map_err(mlua::Error::external)?;
            Ok(true)
        });
    }
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 4)?;

    m.set(
        "digest",
        lua.create_function(|_, (algo, data): (String, mlua::String)| {
            hash_digest(&algo, &data.as_bytes()).map_err(mlua::Error::external)
        })?,
    )?;

    m.set(
        "hmac",
        lua.create_function(|_, (algo, data, key): (String, mlua::String, mlua::String)| {
            hash_hmac(&algo, &data.as_bytes(), &key.as_bytes()).map_err(mlua::Error::external)
        })?,
    )?;

    m.set(
        "new",
        lua.create_function(|lua, algo: String| {
            XiYuanHash::new(&algo)
                .map(|h| lua.create_userdata(h))
                .transpose()?
                .ok_or_else(|| mlua::Error::external(format!("unsupported: {algo}")))
        })?,
    )?;

    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_hash_digest() {
        let hex = hash_digest("sha256", b"hello").unwrap();
        assert_eq!(hex.len(), 64);
    }

    #[test]
    fn test_hash_hmac() {
        let hex = hash_hmac("sha256", b"hello", b"key").unwrap();
        assert_eq!(hex.len(), 64);
    }

    #[test]
    fn test_incremental_hash() {
        let h = XiYuanHash::new("sha256").unwrap();
        h.update(b"hello").unwrap();
        h.update(b" world").unwrap();
        let hex = h.finalize_hex().unwrap();
        assert_eq!(hex, hash_digest("sha256", b"hello world").unwrap());
    }
}
