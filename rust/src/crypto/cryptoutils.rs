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
