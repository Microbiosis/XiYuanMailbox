// path.rs — 跨平台路径操作 (统一正斜杠语义, 与 Lua 原版行为一致)
// 暴露为 ext.platform.path.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Variadic};

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

/// 规范化路径: 反斜杠→正斜杠, 去重, 去尾斜杠(根目录除外)
pub fn path_normalize(path: &str) -> String {
    let mut result = path.replace('\\', "/");
    while result.contains("//") {
        result = result.replace("//", "/");
    }
    if result != "/" {
        result = result.trim_end_matches('/').to_string();
    }
    result
}

/// 拼接路径: 使用当前平台分隔符
pub fn path_join(parts: &[&str]) -> String {
    let sep = std::path::MAIN_SEPARATOR.to_string();
    let mut result = String::new();
    for (i, part) in parts.iter().enumerate() {
        if part.is_empty() {
            continue;
        }
        let cleaned = part.replace(['\\', '/'], "/");
        if i == 0 {
            result = cleaned;
        } else {
            let cleaned = cleaned.trim_start_matches('/');
            if !result.ends_with('/') && !result.ends_with('\\') {
                result.push_str(&sep);
            }
            result.push_str(cleaned);
        }
    }
    result
}

/// 目录部分 (等价 dirname)
pub fn path_dirname(path: &str) -> String {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(0) => "/".to_string(),
        Some(pos) => normalized[..pos].to_string(),
        None => ".".to_string(),
    }
}

/// 文件名部分 (等价 basename)
pub fn path_basename(path: &str) -> String {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(pos) => normalized[pos + 1..].to_string(),
        None => normalized.to_string(),
    }
}

/// 扩展名 (不含点)
pub fn path_extension(path: &str) -> String {
    let file = match path.replace('\\', "/").trim_end_matches('/').rfind('/') {
        Some(pos) => path[pos + 1..].to_string(),
        None => path.to_string(),
    };
    match file.rfind('.') {
        Some(pos) => file[pos + 1..].to_string(),
        None => String::new(),
    }
}

/// 当前平台路径分隔符
pub fn path_sep() -> &'static str {
    std::path::MAIN_SEPARATOR_STR
}

/// 当前平台行尾符
pub fn path_eol() -> &'static str {
    if cfg!(target_os = "windows") { "\r\n" } else { "\n" }
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("normalize", lua.create_function(|_, path: String| Ok(path_normalize(&path)))?)?;
    m.set("join", lua.create_function(|_, parts: Variadic<String>| {
        let refs: Vec<&str> = parts.iter().map(|s| s.as_str()).collect();
        Ok(path_join(&refs))
    })?)?;
    m.set("dirname", lua.create_function(|_, path: String| Ok(path_dirname(&path)))?)?;
    m.set("basename", lua.create_function(|_, path: String| Ok(path_basename(&path)))?)?;
    m.set("extension", lua.create_function(|_, path: String| Ok(path_extension(&path)))?)?;
    m.set("sep", lua.create_function(|_, (): ()| Ok(path_sep().to_string()))?)?;
    m.set("eol", lua.create_function(|_, (): ()| Ok(path_eol().to_string()))?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn test_normalize() {
        assert_eq!(path_normalize("foo\\\\bar//baz/"), "foo/bar/baz");
        assert_eq!(path_normalize("/"), "/");
    }

    #[test]
    fn test_dirname() {
        assert_eq!(path_dirname("/foo/bar/baz"), "/foo/bar");
        assert_eq!(path_dirname("baz"), ".");
        assert_eq!(path_dirname("/baz"), "/");
    }

    #[test]
    fn test_basename() {
        assert_eq!(path_basename("/foo/bar/baz"), "baz");
        assert_eq!(path_basename("baz"), "baz");
    }

    #[test]
    fn test_extension() {
        assert_eq!(path_extension("foo.tar.gz"), "gz");
        assert_eq!(path_extension("noext"), "");
    }
}
