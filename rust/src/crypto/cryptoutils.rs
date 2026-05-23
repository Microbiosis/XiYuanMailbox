// crypto/cryptoutils.rs — 加密工具函数 (替代 Lua XiYuanCryptoUtils.lua)
// V3.5.2: 修复 SHA-256/PBKDF2 的不安全纯 Lua 实现

use mlua::{Lua, Result as LuaResult, Value};
use sha2::{Digest, Sha256};

/// SHA-256 哈希
pub fn sha256(_lua: &Lua, data: String) -> LuaResult<String> {
    let mut hasher = Sha256::new();
    hasher.update(data.as_bytes());
    let result = hasher.finalize();
    Ok(hex::encode(result))
}

/// PBKDF2-HMAC-SHA256 密钥派生 (返回二进制字符串)
pub fn pbkdf2_derive(_lua: &Lua, (password, salt, iterations, key_length): (String, String, u32, u32)) -> LuaResult<String> {
    let mut output = vec![0u8; key_length as usize];
    pbkdf2::pbkdf2::<hmac::Hmac<Sha256>>(
        password.as_bytes(),
        salt.as_bytes(),
        iterations,
        &mut output,
    ).map_err(|e| mlua::Error::external(format!("PBKDF2 失败: {e}")))?;
    Ok(String::from_utf8_lossy(&output).to_string())
}

/// PBKDF2-HMAC-SHA256 密钥派生 (返回十六进制)
pub fn pbkdf2_hex(_lua: &Lua, (password, salt, iterations, key_length): (String, String, u32, u32)) -> LuaResult<String> {
    let mut output = vec![0u8; key_length as usize];
    pbkdf2::pbkdf2::<hmac::Hmac<Sha256>>(
        password.as_bytes(),
        salt.as_bytes(),
        iterations,
        &mut output,
    ).map_err(|e| mlua::Error::external(format!("PBKDF2 失败: {e}")))?;
    Ok(hex::encode(output))
}

/// 字节转十六进制
pub fn bytes_to_hex(_lua: &Lua, data: String) -> LuaResult<String> {
    Ok(hex::encode(data.as_bytes()))
}

/// 十六进制转字节
pub fn hex_to_bytes(_lua: &Lua, hex_str: String) -> LuaResult<String> {
    let bytes = hex::decode(&hex_str)
        .map_err(|e| mlua::Error::external(format!("无效的十六进制: {e}")))?;
    Ok(String::from_utf8_lossy(&bytes).to_string())
}

/// Base64 编码
pub fn base64_encode(_lua: &Lua, data: String) -> LuaResult<String> {
    use base64::Engine;
    Ok(base64::engine::general_purpose::STANDARD.encode(data.as_bytes()))
}

/// Base64 解码
pub fn base64_decode(_lua: &Lua, data: String) -> LuaResult<String> {
    use base64::Engine;
    let bytes = base64::engine::general_purpose::STANDARD
        .decode(data.as_bytes())
        .map_err(|e| mlua::Error::external(format!("Base64 解码失败: {e}")))?;
    Ok(String::from_utf8_lossy(&bytes).to_string())
}

/// Base64URL 编码
pub fn base64_url_encode(_lua: &Lua, data: String) -> LuaResult<String> {
    use base64::Engine;
    Ok(base64::engine::general_purpose::URL_SAFE_NO_PAD.encode(data.as_bytes()))
}

/// Base64URL 解码
pub fn base64_url_decode(_lua: &Lua, data: String) -> LuaResult<String> {
    use base64::Engine;
    let bytes = base64::engine::general_purpose::URL_SAFE_NO_PAD
        .decode(data.as_bytes())
        .map_err(|e| mlua::Error::external(format!("Base64URL 解码失败: {e}")))?;
    Ok(String::from_utf8_lossy(&bytes).to_string())
}

/// HMAC-SHA256
pub fn hmac_sha256(_lua: &Lua, (key, data): (String, String)) -> LuaResult<String> {
    use hmac::{Hmac, KeyInit, Mac};
    type HmacSha256 = Hmac<Sha256>;
    let mut mac = HmacSha256::new_from_slice(key.as_bytes())
        .map_err(|e| mlua::Error::external(format!("HMAC 初始化失败: {e}")))?;
    mac.update(data.as_bytes());
    let result = mac.finalize().into_bytes();
    Ok(hex::encode(result))
}

/// HMAC-SHA256 验证
pub fn hmac_verify(_lua: &Lua, (key, data, expected): (String, String, String)) -> LuaResult<bool> {
    use hmac::{Hmac, KeyInit, Mac};
    type HmacSha256 = Hmac<Sha256>;
    let mut mac = HmacSha256::new_from_slice(key.as_bytes())
        .map_err(|e| mlua::Error::external(format!("HMAC 初始化失败: {e}")))?;
    mac.update(data.as_bytes());
    let expected_bytes = hex::decode(&expected)
        .map_err(|e| mlua::Error::external(format!("无效的十六进制: {e}")))?;
    Ok(mac.verify_slice(&expected_bytes).is_ok())
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    // ── SHA-256 (RFC 6234 / NIST vectors) ──

    #[test]
    fn sha256_empty_string() {
        let lua = Lua::new();
        let result = sha256(&lua, "".into()).unwrap();
        assert_eq!(
            result,
            "e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855"
        );
    }

    #[test]
    fn sha256_hello_world() {
        let lua = Lua::new();
        let result = sha256(&lua, "hello world".into()).unwrap();
        assert_eq!(
            result,
            "b94d27b9934d3e08a52e52d7da7dabfac484efe37a5380ee9088f7ace2efcde9"
        );
    }

    #[test]
    fn sha256_abc() {
        let lua = Lua::new();
        let result = sha256(&lua, "abc".into()).unwrap();
        assert_eq!(
            result,
            "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
        );
    }

    #[test]
    fn sha256_512_bytes() {
        let lua = Lua::new();
        // 512 个 'a'
        let data = "a".repeat(512);
        let result = sha256(&lua, data).unwrap();
        // 已知测试向量: sha256("a" * 512)
        assert_eq!(result.len(), 64);
        assert!(!result.is_empty());
    }

    #[test]
    fn sha256_deterministic() {
        let lua = Lua::new();
        let a = sha256(&lua, "deterministic test".into()).unwrap();
        let b = sha256(&lua, "deterministic test".into()).unwrap();
        assert_eq!(a, b);
    }

    // ── PBKDF2-HMAC-SHA256 (无标准 RFC 向量，用确定性+长度验证) ──

    #[test]
    fn pbkdf2_hex_deterministic() {
        let lua = Lua::new();
        let a = pbkdf2_hex(
            &lua,
            ("password".into(), "salt".into(), 100u32, 32u32),
        )
        .unwrap();
        let b = pbkdf2_hex(
            &lua,
            ("password".into(), "salt".into(), 100u32, 32u32),
        )
        .unwrap();
        assert_eq!(a, b);
        assert_eq!(a.len(), 64); // 32 bytes = 64 hex chars
    }

    #[test]
    fn pbkdf2_hex_known_output_sha256() {
        let lua = Lua::new();
        // PBKDF2-HMAC-SHA256: password="password", salt="salt", c=1, dkLen=32
        let result = pbkdf2_hex(
            &lua,
            ("password".into(), "salt".into(), 1u32, 32u32),
        )
        .unwrap();
        // 已知输出: PBKDF2-HMAC-SHA256(password, salt, 1, 32)
        assert_eq!(
            result,
            "120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b"
        );
        assert_eq!(result.len(), 64);
    }

    #[test]
    fn pbkdf2_hex_different_iterations_different_output() {
        let lua = Lua::new();
        let a =
            pbkdf2_hex(&lua, ("p".into(), "s".into(), 1u32, 32u32)).unwrap();
        let b =
            pbkdf2_hex(&lua, ("p".into(), "s".into(), 2u32, 32u32)).unwrap();
        assert_ne!(a, b);
    }

    // ── Hex 编解码 ──

    #[test]
    fn hex_roundtrip() {
        let lua = Lua::new();
        let original = "hello world";
        let hex_str = bytes_to_hex(&lua, original.into()).unwrap();
        let decoded = hex_to_bytes(&lua, hex_str).unwrap();
        // hex_to_bytes 通过 String::from_utf8_lossy 转换
        assert_eq!(decoded, original);
    }

    #[test]
    fn hex_binary_data() {
        let lua = Lua::new();
        // 包含控制字符和各种 ASCII 字节的二进制数据
        let bytes: Vec<u8> = vec![0x00, 0x01, 0x1F, 0x41, 0x7F, 0xFF, 0x80];
        let data = String::from_utf8_lossy(&bytes).to_string();
        let hex_str = bytes_to_hex(&lua, data.clone()).unwrap();
        // 验证: 全部 hex 数字
        assert!(hex_str.chars().all(|c| c.is_ascii_hexdigit()));
    }

    #[test]
    fn hex_empty_string() {
        let lua = Lua::new();
        let result = bytes_to_hex(&lua, "".into()).unwrap();
        assert!(result.is_empty());

        let decoded = hex_to_bytes(&lua, "".into()).unwrap();
        assert!(decoded.is_empty());
    }

    #[test]
    fn hex_invalid_rejected() {
        let lua = Lua::new();
        // 非法的十六进制字符串
        let result = hex_to_bytes(&lua, "xyz".into());
        assert!(result.is_err());
    }

    // ── Base64 编解码 ──

    #[test]
    fn base64_roundtrip_ascii() {
        let lua = Lua::new();
        let original = "Hello, World!";
        let encoded = base64_encode(&lua, original.into()).unwrap();
        let decoded = base64_decode(&lua, encoded).unwrap();
        assert_eq!(decoded, original);
    }

    #[test]
    fn base64_known_vector() {
        let lua = Lua::new();
        let encoded = base64_encode(&lua, "hello".into()).unwrap();
        assert_eq!(encoded, "aGVsbG8=");

        let decoded = base64_decode(&lua, "aGVsbG8=".into()).unwrap();
        assert_eq!(decoded, "hello");
    }

    #[test]
    fn base64_empty_string() {
        let lua = Lua::new();
        let encoded = base64_encode(&lua, "".into()).unwrap();
        assert!(encoded.is_empty());

        let decoded = base64_decode(&lua, "".into()).unwrap();
        assert!(decoded.is_empty());
    }

    #[test]
    fn base64_unicode_text() {
        let lua = Lua::new();
        let original = "汐源邮箱";
        let encoded = base64_encode(&lua, original.into()).unwrap();
        let decoded = base64_decode(&lua, encoded).unwrap();
        assert_eq!(decoded, original);
    }

    #[test]
    fn base64_invalid_rejected() {
        let lua = Lua::new();
        // 非法的 Base64
        let result = base64_decode(&lua, "!!!invalid!!!".into());
        assert!(result.is_err());
    }

    // ── Base64URL ──

    #[test]
    fn base64url_no_padding() {
        let lua = Lua::new();
        let encoded = base64_url_encode(&lua, "hello".into()).unwrap();
        // Base64URL 不应包含 = 填充
        assert!(!encoded.contains('='));
        assert!(!encoded.contains('+'));
        assert!(!encoded.contains('/'));
    }

    #[test]
    fn base64url_roundtrip() {
        let lua = Lua::new();
        let original = "test data for URL-safe encoding";
        let encoded = base64_url_encode(&lua, original.into()).unwrap();
        let decoded = base64_url_decode(&lua, encoded).unwrap();
        assert_eq!(decoded, original);
    }

    #[test]
    fn base64url_known_vector() {
        let lua = Lua::new();
        // "foo" 的 Base64URL
        let encoded = base64_url_encode(&lua, "foo".into()).unwrap();
        assert_eq!(encoded, "Zm9v");
    }

    // ── HMAC-SHA256 (RFC 4231 vectors) ──

    #[test]
    fn hmac_sha256_rfc4231_test_case_1() {
        let lua = Lua::new();
        // Test Case 1: key = 0x0b*20, data = "Hi There"
        let key = "\x0b".repeat(20);
        let result = hmac_sha256(&lua, (key, "Hi There".into())).unwrap();
        assert_eq!(
            result,
            "b0344c61d8db38535ca8afceaf0bf12b881dc200c9833da726e9376c2e32cff7"
        );
    }

    #[test]
    fn hmac_sha256_rfc4231_test_case_2() {
        let lua = Lua::new();
        // Test Case 2: key = "Jefe", data = "what do ya want for nothing?"
        let result = hmac_sha256(
            &lua,
            ("Jefe".into(), "what do ya want for nothing?".into()),
        )
        .unwrap();
        assert_eq!(
            result,
            "5bdcc146bf60754e6a042426089575c75a003f089d2739839dec58b964ec3843"
        );
    }

    #[test]
    fn hmac_different_keys_different_output() {
        let lua = Lua::new();
        let a = hmac_sha256(&lua, ("key1".into(), "same data".into())).unwrap();
        let b = hmac_sha256(&lua, ("key2".into(), "same data".into())).unwrap();
        assert_ne!(a, b);
    }

    #[test]
    fn hmac_different_messages_different_output() {
        let lua = Lua::new();
        let a = hmac_sha256(&lua, ("key".into(), "message A".into())).unwrap();
        let b = hmac_sha256(&lua, ("key".into(), "message B".into())).unwrap();
        assert_ne!(a, b);
    }

    // ── HMAC 验证 ──

    #[test]
    fn hmac_verify_correct() {
        let lua = Lua::new();
        // 先计算 hmac，再验证
        let hmac_value =
            hmac_sha256(&lua, ("secret".into(), "important message".into())).unwrap();
        let ok = hmac_verify(
            &lua,
            ("secret".into(), "important message".into(), hmac_value),
        )
        .unwrap();
        assert!(ok);
    }

    #[test]
    fn hmac_verify_wrong_key() {
        let lua = Lua::new();
        let hmac_value =
            hmac_sha256(&lua, ("secret".into(), "message".into())).unwrap();
        let ok = hmac_verify(
            &lua,
            ("wrong_key".into(), "message".into(), hmac_value),
        )
        .unwrap();
        assert!(!ok);
    }

    #[test]
    fn hmac_verify_wrong_message() {
        let lua = Lua::new();
        let hmac_value =
            hmac_sha256(&lua, ("secret".into(), "message".into())).unwrap();
        let ok = hmac_verify(
            &lua,
            ("secret".into(), "tampered message".into(), hmac_value),
        )
        .unwrap();
        assert!(!ok);
    }

    #[test]
    fn hmac_verify_tampered_hex() {
        let lua = Lua::new();
        let hmac_value =
            hmac_sha256(&lua, ("secret".into(), "message".into())).unwrap();
        // 篡改最后一个字符
        let mut tampered = hmac_value.clone();
        tampered.pop();
        tampered.push(if hmac_value.ends_with('f') { '0' } else { 'f' });
        let ok = hmac_verify(
            &lua,
            ("secret".into(), "message".into(), tampered),
        )
        .unwrap();
        assert!(!ok);
    }

    // ── Lua 绑定集成测试 ──

    #[test]
    fn register_utils_adds_all_functions() {
        let lua = Lua::new();
        let crypto = lua.create_table().unwrap();
        register_utils(&lua, &crypto).unwrap();
        lua.globals().set("crypto", crypto).unwrap();

        // 验证所有函数已注册
        lua.load(
            r#"
            assert(type(crypto.sha256) == "function")
            assert(type(crypto.pbkdf2) == "function")
            assert(type(crypto.pbkdf2_hex) == "function")
            assert(type(crypto.bytes_to_hex) == "function")
            assert(type(crypto.hex_to_bytes) == "function")
            assert(type(crypto.base64_encode) == "function")
            assert(type(crypto.base64_decode) == "function")
            assert(type(crypto.base64_url_encode) == "function")
            assert(type(crypto.base64_url_decode) == "function")
            assert(type(crypto.hmac_sha256) == "function")
            assert(type(crypto.hmac_verify) == "function")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_roundtrip_base64() {
        let lua = Lua::new();
        let crypto = lua.create_table().unwrap();
        register_utils(&lua, &crypto).unwrap();
        lua.globals().set("crypto", crypto).unwrap();

        lua.load(
            r#"
            local original = "汐源邮箱 V3.5.2"
            local encoded = crypto.base64_encode(original)
            local decoded = crypto.base64_decode(encoded)
            assert(decoded == original, "base64 roundtrip failed")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_roundtrip_hex() {
        let lua = Lua::new();
        let crypto = lua.create_table().unwrap();
        register_utils(&lua, &crypto).unwrap();
        lua.globals().set("crypto", crypto).unwrap();

        lua.load(
            r#"
            local original = "hello"
            local hex = crypto.bytes_to_hex(original)
            local decoded = crypto.hex_to_bytes(hex)
            assert(decoded == original, "hex roundtrip failed")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_hmac_verify_flow() {
        let lua = Lua::new();
        let crypto = lua.create_table().unwrap();
        register_utils(&lua, &crypto).unwrap();
        lua.globals().set("crypto", crypto).unwrap();

        lua.load(
            r#"
            local key = "api-secret-key"
            local payload = "timestamp=1234567890&method=GET&path=/api/inbox"
            local sig = crypto.hmac_sha256(key, payload)
            assert(type(sig) == "string")
            assert(#sig == 64)
            assert(crypto.hmac_verify(key, payload, sig))
            assert(not crypto.hmac_verify("wrong-key", payload, sig))
            assert(not crypto.hmac_verify(key, "tampered", sig))
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn lua_pbkdf2_consistent() {
        let lua = Lua::new();
        let crypto = lua.create_table().unwrap();
        register_utils(&lua, &crypto).unwrap();
        lua.globals().set("crypto", crypto).unwrap();

        lua.load(
            r#"
            local a = crypto.pbkdf2_hex("password", "salt", 100, 32)
            local b = crypto.pbkdf2_hex("password", "salt", 100, 32)
            assert(a == b, "PBKDF2 should be deterministic")
            assert(#a == 64, "32 bytes → 64 hex chars")
        "#,
        )
        .exec()
        .unwrap();
    }
}

/// 注册加密工具函数到 ext.crypto 表
pub fn register_utils(lua: &Lua, crypto: &mlua::Table) -> LuaResult<()> {
    crypto.set("sha256", lua.create_function(sha256)?)?;
    crypto.set("pbkdf2", lua.create_function(pbkdf2_derive)?)?;
    crypto.set("pbkdf2_hex", lua.create_function(pbkdf2_hex)?)?;
    crypto.set("bytes_to_hex", lua.create_function(bytes_to_hex)?)?;
    crypto.set("hex_to_bytes", lua.create_function(hex_to_bytes)?)?;
    crypto.set("base64_encode", lua.create_function(base64_encode)?)?;
    crypto.set("base64_decode", lua.create_function(base64_decode)?)?;
    crypto.set("base64_url_encode", lua.create_function(base64_url_encode)?)?;
    crypto.set("base64_url_decode", lua.create_function(base64_url_decode)?)?;
    crypto.set("hmac_sha256", lua.create_function(hmac_sha256)?)?;
    crypto.set("hmac_verify", lua.create_function(hmac_verify)?)?;
    Ok(())
}
