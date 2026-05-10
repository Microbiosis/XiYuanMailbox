// string.rs — 字符串工具（替代 xiyuan.c 的字符串函数）
//
// Rust 标准库已提供绝大多数功能，这里提供 Lua 绑定的适配层。

use mlua::{Lua, Result as LuaResult, Table};

use crate::buffer::Buffer;

/// 安全字符串拼接（NULL 终止的可变参数替代）
pub fn strjoin(sep: &str, parts: &[&str]) -> String {
    let mut buf = Buffer::new(256);
    for (i, s) in parts.iter().enumerate() {
        if i > 0 && !sep.is_empty() {
            buf.append(sep);
        }
        buf.append(s);
    }
    buf.into_string()
}

/// 检查字符串后缀
pub fn strendswith(s: &str, suffix: &str) -> bool {
    s.ends_with(suffix)
}

/// 检查字符串前缀
pub fn strstartswith(s: &str, prefix: &str) -> bool {
    s.starts_with(prefix)
}

/// 去除首尾空白
pub fn strtrim(s: &str) -> &str {
    s.trim()
}

pub fn strltrim(s: &str) -> &str {
    s.trim_start()
}

pub fn strrtrim(s: &str) -> &str {
    s.trim_end()
}

/// 注册字符串工具到 Lua
pub fn register(lua: &Lua, parent: &Table) -> LuaResult<()> {
    let m = lua.create_table()?;

    m.set(
        "strendswith",
        lua.create_function(|_, (s, suffix): (String, String)| Ok(strendswith(&s, &suffix)))?,
    )?;

    m.set(
        "strstartswith",
        lua.create_function(|_, (s, prefix): (String, String)| Ok(strstartswith(&s, &prefix)))?,
    )?;

    m.set(
        "trim",
        lua.create_function(|_, s: String| Ok(strtrim(&s).to_string()))?,
    )?;

    m.set(
        "ltrim",
        lua.create_function(|_, s: String| Ok(strltrim(&s).to_string()))?,
    )?;

    m.set(
        "rtrim",
        lua.create_function(|_, s: String| Ok(strrtrim(&s).to_string()))?,
    )?;

    m.set(
        "join",
        lua.create_function(|_, (sep, args): (String, Vec<String>)| {
            let refs: Vec<&str> = args.iter().map(|s| s.as_str()).collect();
            Ok(strjoin(&sep, &refs))
        })?,
    )?;

    parent.set("string", m)?;
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_strjoin() {
        let result = strjoin(", ", &["a", "b", "c"]);
        assert_eq!(result, "a, b, c");
    }

    #[test]
    fn test_strendswith() {
        assert!(strendswith("hello.lua", ".lua"));
        assert!(!strendswith("hello.lua", ".rs"));
    }
}
