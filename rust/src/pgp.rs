// pgp.rs — 纯 Rust OpenPGP 模块 (pgp crate v0.19)
// 通过 ext.bindings.pgp 暴露给 Lua, 消除外部 C 库依赖

use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods};
use std::sync::Mutex;

use pgp::composed::{
    ArmorOptions, Deserializable, KeyType, Message, MessageBuilder, SecretKeyParamsBuilder,
    SignedPublicKey, SignedSecretKey,
};
use pgp::crypto::hash::HashAlgorithm;
use pgp::crypto::sym::SymmetricKeyAlgorithm;
use pgp::types::{KeyDetails, Password};

// pgp 0.19 依赖 rand 0.8 (rand_core 0.6), 使用独立 rand08 依赖
use rand08::rngs::OsRng as PgpRng;

pub struct PgpEngine {
    secret_key: Mutex<Option<SignedSecretKey>>,
    public_keys: Mutex<Vec<SignedPublicKey>>,
}

impl UserData for PgpEngine {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        methods.add_method(
            "generate_key",
            |_lua, _this, (user_id, passphrase): (String, String)| {
                let mut rng = PgpRng;
                let key_params = SecretKeyParamsBuilder::default()
                    .key_type(KeyType::Rsa(4096))
                    .primary_user_id(user_id)
                    .passphrase(Some(passphrase))
                    .build()
                    .map_err(|e| mlua::Error::external(format!("{e}")))?;
                let signed = key_params
                    .generate(&mut rng)
                    .map_err(|e| mlua::Error::external(format!("gen: {e}")))?;
                Ok(signed
                    .to_armored_string(ArmorOptions::default())
                    .unwrap_or_default())
            },
        );

        methods.add_method(
            "encrypt",
            |_lua, _this, (plaintext, recipient_key): (String, String)| {
                let mut rng = PgpRng;
                let (pub_key, _) = SignedPublicKey::from_string(&recipient_key)
                    .map_err(|e| mlua::Error::external(format!("parse key: {e}")))?;
                pub_key
                    .verify_bindings()
                    .map_err(|e| mlua::Error::external(format!("verify key: {e}")))?;
                let mut builder =
                    MessageBuilder::from_bytes("", plaintext.as_bytes().to_vec())
                        .seipd_v1(&mut rng, SymmetricKeyAlgorithm::AES256);
                builder
                    .encrypt_to_key(&mut rng, &pub_key.public_subkeys[0])
                    .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;
                Ok(builder
                    .to_armored_string(&mut rng, ArmorOptions::default())
                    .unwrap_or_default())
            },
        );

        methods.add_method(
            "decrypt",
            |_lua, this, (ciphertext, passphrase): (String, String)| {
                let (msg, _) = Message::from_string(&ciphertext)
                    .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
                let guard = this.secret_key.lock().unwrap();
                if let Some(ref key) = *guard {
                    let pw = Password::from(passphrase);
                    let mut decrypted = msg
                        .decrypt(&pw, key)
                        .map_err(|e| mlua::Error::external(format!("decrypt: {e}")))?;
                    let content = decrypted
                        .as_data_string()
                        .map_err(|e| mlua::Error::external(format!("data: {e}")))?;
                    return Ok(content);
                }
                Err(mlua::Error::external("no secret key loaded"))
            },
        );

        methods.add_method(
            "sign",
            |_lua, this, (plaintext, passphrase): (String, String)| {
                let mut rng = PgpRng;
                let guard = this.secret_key.lock().unwrap();
                if let Some(ref key) = *guard {
                    let pw = Password::from(passphrase);
                    let mut builder = MessageBuilder::from_bytes("", plaintext.as_bytes().to_vec());
                    builder.sign(&**key, pw, HashAlgorithm::Sha256);
                    return Ok(builder
                        .to_armored_string(&mut rng, ArmorOptions::default())
                        .unwrap_or_default());
                }
                Err(mlua::Error::external("no secret key loaded"))
            },
        );

        methods.add_method("verify", |_lua, this, signed_data: String| {
            let (mut msg, _) = Message::from_string(&signed_data)
                .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
            let pub_keys = this.public_keys.lock().unwrap();
            if pub_keys.is_empty() {
                return Err(mlua::Error::external("no public keys loaded"));
            }
            let mut sink = vec![];
            std::io::Read::read_to_end(&mut msg, &mut sink)
                .map_err(|e| mlua::Error::external(format!("read: {e}")))?;
            msg.verify(&pub_keys[0])
                .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
            Ok(String::from_utf8_lossy(&sink).to_string())
        });

        methods.add_method(
            "load_secret_key",
            |_lua, this, (armored, passphrase): (String, String)| {
                let (key, _) = SignedSecretKey::from_string(&armored)
                    .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
                key.verify_bindings()
                    .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
                let pw = Password::from(passphrase);
                key.unlock(&pw, |_, _| Ok(()))
                    .map_err(|e| mlua::Error::external(format!("unlock: {e}")))?
                    .map_err(|e| mlua::Error::external(format!("unlock inner: {e}")))?;
                *this.secret_key.lock().unwrap() = Some(key);
                Ok(true)
            },
        );

        methods.add_method("load_public_key", |_lua, this, armored: String| {
            let (key, _) = SignedPublicKey::from_string(&armored)
                .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
            key.verify_bindings()
                .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
            this.public_keys.lock().unwrap().push(key);
            Ok(true)
        });

        methods.add_method("list_keys", |_lua, this, (): ()| {
            let pk = this.public_keys.lock().unwrap();
            let list: Vec<String> = pk
                .iter()
                .map(|k| {
                    k.fingerprint()
                        .as_bytes()
                        .iter()
                        .map(|b| format!("{:02X}", b))
                        .collect()
                })
                .collect();
            Ok(list)
        });
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 3)?;

    m.set(
        "new_engine",
        lua.create_function(|lua, (): ()| {
            lua.create_userdata(PgpEngine {
                secret_key: Mutex::new(None),
                public_keys: Mutex::new(Vec::new()),
            })
        })?,
    )?;

    m.set(
        "generate_key",
        lua.create_function(|_lua, (user_id, passphrase): (String, String)| {
            let mut rng = PgpRng;
            let key_params = SecretKeyParamsBuilder::default()
                .key_type(KeyType::Rsa(4096))
                .primary_user_id(user_id)
                .passphrase(Some(passphrase))
                .build()
                .map_err(|e| mlua::Error::external(format!("{e}")))?;
            let signed = key_params
                .generate(&mut rng)
                .map_err(|e| mlua::Error::external(format!("{e}")))?;
            Ok(signed
                .to_armored_string(ArmorOptions::default())
                .unwrap_or_default())
        })?,
    )?;

    // 模块级别 encrypt（无需先创建 engine）
    m.set(
        "encrypt",
        lua.create_function(|_lua, (plaintext, pubkey): (String, String)| {
            let mut rng = PgpRng;
            let (pub_key, _) = SignedPublicKey::from_string(&pubkey)
                .map_err(|e| mlua::Error::external(format!("parse key: {e}")))?;
            pub_key
                .verify_bindings()
                .map_err(|e| mlua::Error::external(format!("verify key: {e}")))?;
            let mut builder =
                MessageBuilder::from_bytes("", plaintext.as_bytes().to_vec())
                    .seipd_v1(&mut rng, SymmetricKeyAlgorithm::AES256);
            builder
                .encrypt_to_key(&mut rng, &pub_key.public_subkeys[0])
                .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;
            Ok(builder
                .to_armored_string(&mut rng, ArmorOptions::default())
                .unwrap_or_default())
        })?,
    )?;

    m.set("is_available", lua.create_function(|_, (): ()| Ok(true))?)?;

    Ok(m)
}
