// pgp.rs — 纯 Rust OpenPGP 模块 (pgp crate v0.19)
// 消除外部 C 库依赖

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
    pub secret_key: Mutex<Option<SignedSecretKey>>,
    pub public_keys: Mutex<Vec<SignedPublicKey>>,
}

impl PgpEngine {
    pub fn new() -> Self {
        Self {
            secret_key: Mutex::new(None),
            public_keys: Mutex::new(Vec::new()),
        }
    }

    pub fn generate_key(&self, user_id: &str, passphrase: &str) -> Result<String, String> {
        let mut rng = PgpRng;
        let key_params = SecretKeyParamsBuilder::default()
            .key_type(KeyType::Rsa(4096))
            .primary_user_id(user_id.to_string())
            .passphrase(Some(passphrase.to_string()))
            .build()
            .map_err(|e| format!("{e}"))?;
        let signed = key_params
            .generate(&mut rng)
            .map_err(|e| format!("gen: {e}"))?;
        Ok(signed
            .to_armored_string(ArmorOptions::default())
            .unwrap_or_default())
    }

    pub fn encrypt(&self, plaintext: &str, recipient_key: &str) -> Result<String, String> {
        let mut rng = PgpRng;
        let (pub_key, _) = SignedPublicKey::from_string(recipient_key)
            .map_err(|e| format!("parse key: {e}"))?;
        pub_key
            .verify_bindings()
            .map_err(|e| format!("verify key: {e}"))?;
        let mut builder =
            MessageBuilder::from_bytes("", plaintext.as_bytes().to_vec())
                .seipd_v1(&mut rng, SymmetricKeyAlgorithm::AES256);
        builder
            .encrypt_to_key(&mut rng, &pub_key.public_subkeys[0])
            .map_err(|e| format!("encrypt: {e}"))?;
        Ok(builder
            .to_armored_string(&mut rng, ArmorOptions::default())
            .unwrap_or_default())
    }

    pub fn decrypt(&self, ciphertext: &str, passphrase: &str) -> Result<String, String> {
        let (msg, _) = Message::from_string(ciphertext)
            .map_err(|e| format!("parse: {e}"))?;
        let guard = self.secret_key.lock().unwrap();
        if let Some(ref key) = *guard {
            let pw = Password::from(passphrase);
            let mut decrypted = msg
                .decrypt(&pw, key)
                .map_err(|e| format!("decrypt: {e}"))?;
            let content = decrypted
                .as_data_string()
                .map_err(|e| format!("data: {e}"))?;
            return Ok(content);
        }
        Err("no secret key loaded".into())
    }

    pub fn sign(&self, plaintext: &str, passphrase: &str) -> Result<String, String> {
        let mut rng = PgpRng;
        let guard = self.secret_key.lock().unwrap();
        if let Some(ref key) = *guard {
            let pw = Password::from(passphrase);
            let mut builder = MessageBuilder::from_bytes("", plaintext.as_bytes().to_vec());
            builder.sign(&**key, pw, HashAlgorithm::Sha256);
            return Ok(builder
                .to_armored_string(&mut rng, ArmorOptions::default())
                .unwrap_or_default());
        }
        Err("no secret key loaded".into())
    }

    pub fn verify(&self, signed_data: &str) -> Result<String, String> {
        let (mut msg, _) = Message::from_string(signed_data)
            .map_err(|e| format!("parse: {e}"))?;
        let pub_keys = self.public_keys.lock().unwrap();
        if pub_keys.is_empty() {
            return Err("no public keys loaded".into());
        }
        let mut sink = vec![];
        std::io::Read::read_to_end(&mut msg, &mut sink)
            .map_err(|e| format!("read: {e}"))?;
        msg.verify(&pub_keys[0])
            .map_err(|e| format!("verify: {e}"))?;
        Ok(String::from_utf8_lossy(&sink).to_string())
    }

    pub fn load_secret_key(&self, armored: &str, passphrase: &str) -> Result<bool, String> {
        let (key, _) = SignedSecretKey::from_string(armored)
            .map_err(|e| format!("parse: {e}"))?;
        key.verify_bindings()
            .map_err(|e| format!("verify: {e}"))?;
        let pw = Password::from(passphrase);
        key.unlock(&pw, |_, _| Ok(()))
            .map_err(|e| format!("unlock: {e}"))?
            .map_err(|e| format!("unlock inner: {e}"))?;
        *self.secret_key.lock().unwrap() = Some(key);
        Ok(true)
    }

    pub fn load_public_key(&self, armored: &str) -> Result<bool, String> {
        let (key, _) = SignedPublicKey::from_string(armored)
            .map_err(|e| format!("parse: {e}"))?;
        key.verify_bindings()
            .map_err(|e| format!("verify: {e}"))?;
        self.public_keys.lock().unwrap().push(key);
        Ok(true)
    }

    pub fn list_keys(&self) -> Vec<String> {
        let pk = self.public_keys.lock().unwrap();
        pk.iter()
            .map(|k| {
                k.fingerprint()
                    .as_bytes()
                    .iter()
                    .map(|b| format!("{:02X}", b))
                    .collect()
            })
            .collect()
    }
}

impl Default for PgpEngine {
    fn default() -> Self {
        Self::new()
    }
}
