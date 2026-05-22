// pgp.rs — 纯 Rust OpenPGP 模块 (rpgp crate v0.14)
// 通过 ext.bindings.pgp 暴露给 Lua, 消除外部 C 库依赖

use mlua::{Lua, Result as LuaResult, Table, UserData, UserDataMethods};
use std::sync::Mutex;

pub struct PgpEngine {
    secret_key: Mutex<Option<pgp::SignedSecretKey>>,
    public_keys: Mutex<Vec<pgp::SignedPublicKey>>,
}

// pgp 0.14 依赖 rand 0.8 (rand_core 0.6), 使用独立 rand08 依赖
use rand08::rngs::OsRng as PgpRng;

impl UserData for PgpEngine {
    fn add_methods<M: UserDataMethods<Self>>(methods: &mut M) {
        use pgp::composed::Deserializable;
        use pgp::composed::Message;
        use pgp::crypto::hash::HashAlgorithm;
        use pgp::crypto::sym::SymmetricKeyAlgorithm;
        use pgp::types::SecretKeyTrait;
        use pgp::ArmorOptions;

        methods.add_method(
            "generate_key",
            |_lua, _this, (user_id, passphrase): (String, String)| {
                use pgp::{KeyType, SecretKeyParamsBuilder};
                let mut rng = PgpRng;
                let key_params = SecretKeyParamsBuilder::default()
                    .key_type(KeyType::Rsa(4096))
                    .primary_user_id(user_id)
                    .passphrase(Some(passphrase))
                    .build()
                    .map_err(|e| mlua::Error::external(format!("{e}")))?;
                let key = key_params
                    .generate(rng)
                    .map_err(|e| mlua::Error::external(format!("gen: {e}")))?;
                let signed = key
                    .sign(&mut rng, String::new)
                    .map_err(|e| mlua::Error::external(format!("sign: {e}")))?;
                let opts = ArmorOptions::default();
                Ok(
                    String::from_utf8_lossy(&signed.to_armored_bytes(opts).unwrap_or_default())
                        .to_string(),
                )
            },
        );

        methods.add_method(
            "encrypt",
            |_lua, _this, (plaintext, recipient_key): (String, String)| {
                let mut rng = PgpRng;
                let (pub_key, _) = pgp::SignedPublicKey::from_string(&recipient_key)
                    .map_err(|e| mlua::Error::external(format!("parse key: {e}")))?;
                pub_key
                    .verify()
                    .map_err(|e| mlua::Error::external(format!("verify key: {e}")))?;
                let msg = Message::new_literal_bytes("", plaintext.as_bytes());
                let encrypted = msg
                    .encrypt_to_keys_seipdv1(&mut rng, SymmetricKeyAlgorithm::AES256, &[&pub_key])
                    .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;
                let opts = ArmorOptions::default();
                Ok(
                    String::from_utf8_lossy(&encrypted.to_armored_bytes(opts).unwrap_or_default())
                        .to_string(),
                )
            },
        );

        methods.add_method(
            "decrypt",
            |_lua, this, (ciphertext, passphrase): (String, String)| {
                let (msg, _) = Message::from_string(&ciphertext)
                    .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
                let guard = this.secret_key.lock().unwrap();
                if let Some(ref key) = *guard {
                    let (decrypted, _) = msg
                        .decrypt(|| passphrase, &[key])
                        .map_err(|e| mlua::Error::external(format!("decrypt: {e}")))?;
                    let content = decrypted
                        .get_literal()
                        .map(|d| String::from_utf8_lossy(d.data()).to_string())
                        .unwrap_or_default();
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
                    let msg = Message::new_literal_bytes("", plaintext.as_bytes());
                    let signed = msg
                        .sign(&mut rng, key, || passphrase, HashAlgorithm::SHA2_256)
                        .map_err(|e| mlua::Error::external(format!("sign: {e}")))?;
                    let opts = ArmorOptions::default();
                    return Ok(String::from_utf8_lossy(
                        &signed.to_armored_bytes(opts).unwrap_or_default(),
                    )
                    .to_string());
                }
                Err(mlua::Error::external("no secret key loaded"))
            },
        );

        methods.add_method("verify", |_lua, this, signed_data: String| {
            let (msg, _) = Message::from_string(&signed_data)
                .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
            let pub_keys = this.public_keys.lock().unwrap();
            // verify takes &impl PublicKeyTrait (单个密钥)
            if pub_keys.is_empty() {
                return Err(mlua::Error::external("no public keys loaded"));
            }
            msg.verify(&pub_keys[0])
                .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
            // pgp 0.14: verify 返回 Result<()>, 签名有效时无 literal 内容
            // 需从原始消息提取 literal
            let content = msg
                .get_literal()
                .map(|d| String::from_utf8_lossy(d.data()).to_string())
                .unwrap_or_else(|| "signature verified".to_string());
            Ok(content)
        });

        methods.add_method(
            "load_secret_key",
            |_lua, this, (armored, passphrase): (String, String)| {
                let (key, _) = pgp::SignedSecretKey::from_string(&armored)
                    .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
                key.verify()
                    .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
                key.unlock(|| passphrase, |_| Ok(()))
                    .map_err(|e| mlua::Error::external(format!("unlock: {e}")))?;
                *this.secret_key.lock().unwrap() = Some(key);
                Ok(true)
            },
        );

        methods.add_method("load_public_key", |_lua, this, armored: String| {
            let (key, _) = pgp::SignedPublicKey::from_string(&armored)
                .map_err(|e| mlua::Error::external(format!("parse: {e}")))?;
            key.verify()
                .map_err(|e| mlua::Error::external(format!("verify: {e}")))?;
            this.public_keys.lock().unwrap().push(key);
            Ok(true)
        });

        methods.add_method("list_keys", |_lua, this, (): ()| {
            use pgp::types::PublicKeyTrait;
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
            use pgp::{ArmorOptions, KeyType, SecretKeyParamsBuilder};
            let mut rng = PgpRng;
            let key_params = SecretKeyParamsBuilder::default()
                .key_type(KeyType::Rsa(4096))
                .primary_user_id(user_id)
                .passphrase(Some(passphrase))
                .build()
                .map_err(|e| mlua::Error::external(format!("{e}")))?;
            let key = key_params
                .generate(rng)
                .map_err(|e| mlua::Error::external(format!("{e}")))?;
            let signed = key
                .sign(&mut rng, String::new)
                .map_err(|e| mlua::Error::external(format!("{e}")))?;
            let opts = ArmorOptions::default();
            Ok(
                String::from_utf8_lossy(&signed.to_armored_bytes(opts).unwrap_or_default())
                    .to_string(),
            )
        })?,
    )?;

    // 模块级别 encrypt（无需先创建 engine）
    m.set(
        "encrypt",
        lua.create_function(|_lua, (plaintext, pubkey): (String, String)| {
            use pgp::composed::{Deserializable, Message};
            use pgp::crypto::sym::SymmetricKeyAlgorithm;
            use pgp::ArmorOptions;
            let mut rng = PgpRng;
            let (pub_key, _) = pgp::SignedPublicKey::from_string(&pubkey)
                .map_err(|e| mlua::Error::external(format!("parse key: {e}")))?;
            pub_key
                .verify()
                .map_err(|e| mlua::Error::external(format!("verify key: {e}")))?;
            let msg = Message::new_literal_bytes("", plaintext.as_bytes());
            let encrypted = msg
                .encrypt_to_keys_seipdv1(&mut rng, SymmetricKeyAlgorithm::AES256, &[&pub_key])
                .map_err(|e| mlua::Error::external(format!("encrypt: {e}")))?;
            Ok(String::from_utf8_lossy(
                &encrypted
                    .to_armored_bytes(ArmorOptions::default())
                    .unwrap_or_default(),
            )
            .to_string())
        })?,
    )?;

    m.set("is_available", lua.create_function(|_, (): ()| Ok(true))?)?;

    Ok(m)
}
