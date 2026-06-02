// crypto/cryptoutils.rs — 加密工具函数
// 纯 Rust 加密工具函数。

use sha2::{Digest, Sha256};

pub fn sha256_hex(data: &[u8]) -> String {
    let mut hasher = Sha256::new();
    hasher.update(data);
    hex::encode(hasher.finalize())
}

pub fn pbkdf2_derive(password: &[u8], salt: &[u8], iterations: u32, key_length: usize) -> Vec<u8> {
    let mut output = vec![0u8; key_length];
    pbkdf2::pbkdf2::<hmac::Hmac<Sha256>>(password, salt, iterations, &mut output)
        .expect("PBKDF2 failed");
    output
}

pub fn pbkdf2_hex(password: &[u8], salt: &[u8], iterations: u32, key_length: usize) -> String {
    hex::encode(pbkdf2_derive(password, salt, iterations, key_length))
}

pub fn hmac_sha256_hex(key: &[u8], data: &[u8]) -> String {
    use hmac::{Hmac, KeyInit, Mac};
    type HmacSha256 = Hmac<Sha256>;
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC key");
    mac.update(data);
    hex::encode(mac.finalize().into_bytes())
}

pub fn hmac_verify(key: &[u8], data: &[u8], expected_hex: &str) -> bool {
    use hmac::{Hmac, KeyInit, Mac};
    type HmacSha256 = Hmac<Sha256>;
    let mut mac = HmacSha256::new_from_slice(key).expect("HMAC key");
    mac.update(data);
    let expected_bytes = match hex::decode(expected_hex) {
        Ok(b) => b,
        Err(_) => return false,
    };
    mac.verify_slice(&expected_bytes).is_ok()
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn sha256_empty_string() {
        let result = sha256_hex(b"");
        assert_eq!(
            result,
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
    }

    #[test]
    fn sha256_hello_world() {
        let result = sha256_hex(b"hello world");
        assert_eq!(
            result,
            "b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9"
        );
    }

    #[test]
    fn sha256_abc() {
        let result = sha256_hex(b"abc");
        assert_eq!(
            result,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }

    #[test]
    fn pbkdf2_hex_known_output() {
        let result = pbkdf2_hex(b"password", b"salt", 1, 32);
        assert_eq!(
            result,
            "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
        );
    }

    #[test]
    fn pbkdf2_hex_deterministic() {
        let a = pbkdf2_hex(b"password", b"salt", 100, 32);
        let b = pbkdf2_hex(b"password", b"salt", 100, 32);
        assert_eq!(a, b);
        assert_eq!(a.len(), 64);
    }

    #[test]
    fn hmac_sha256_rfc4231_case1() {
        let key = "\x0b".repeat(20);
        let result = hmac_sha256_hex(key.as_bytes(), b"Hi There");
        assert_eq!(
            result,
            "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
        );
    }

    #[test]
    fn hmac_sha256_rfc4231_case2() {
        let result = hmac_sha256_hex(b"Jefe", b"what do ya want for nothing?");
        assert_eq!(
            result,
            "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
        );
    }

    #[test]
    fn hmac_verify_correct() {
        let sig = hmac_sha256_hex(b"secret", b"message");
        assert!(hmac_verify(b"secret", b"message", &sig));
    }

    #[test]
    fn hmac_verify_wrong_key() {
        let sig = hmac_sha256_hex(b"secret", b"message");
        assert!(!hmac_verify(b"wrong", b"message", &sig));
    }
}
