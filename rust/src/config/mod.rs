// config/mod.rs — TOML 配置管理 (Lua ext.config.*)
// V3.5.2: 替换 Lua XiYuanConfig.lua 的纯 Lua 实现

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::sync::Mutex;

/// 默认配置值
fn default_config() -> HashMap<String, toml::Value> {
    let mut defaults = HashMap::new();

    let mut app = toml::map::Map::new();
    app.insert("name".into(), toml::Value::String("XiYuan Mailbox".into()));
    app.insert("version".into(), toml::Value::String(env!("CARGO_PKG_VERSION").into()));
    app.insert("debug".into(), toml::Value::Boolean(false));
    defaults.insert("app".into(), toml::Value::Table(app));

    let mut logging = toml::map::Map::new();
    logging.insert("level".into(), toml::Value::String("INFO".into()));
    logging.insert("file".into(), toml::Value::String("logs/xiyuan.log".into()));
    logging.insert("max_size".into(), toml::Value::String("10MB".into()));
    logging.insert("max_files".into(), toml::Value::Integer(5));
    defaults.insert("logging".into(), toml::Value::Table(logging));

    let mut server = toml::map::Map::new();
    let mut imap = toml::map::Map::new();
    imap.insert("host".into(), toml::Value::String("imap.example.com".into()));
    imap.insert("port".into(), toml::Value::Integer(993));
    imap.insert("use_tls".into(), toml::Value::Boolean(true));
    imap.insert("timeout".into(), toml::Value::Integer(30));
    server.insert("imap".into(), toml::Value::Table(imap));
    let mut smtp = toml::map::Map::new();
    smtp.insert("host".into(), toml::Value::String("smtp.example.com".into()));
    smtp.insert("port".into(), toml::Value::Integer(587));
    smtp.insert("use_tls".into(), toml::Value::Boolean(true));
    smtp.insert("timeout".into(), toml::Value::Integer(30));
    server.insert("smtp".into(), toml::Value::Table(smtp));
    defaults.insert("server".into(), toml::Value::Table(server));

    let mut ui = toml::map::Map::new();
    ui.insert("theme".into(), toml::Value::String("moonlight".into()));
    ui.insert("locale".into(), toml::Value::String("zh_CN".into()));
    ui.insert("font_size".into(), toml::Value::Integer(14));
    defaults.insert("ui".into(), toml::Value::Table(ui));

    defaults
}

/// 深度合并两个 TOML 值
fn merge_values(base: toml::Value, override_val: toml::Value) -> toml::Value {
    match (base, override_val) {
        (toml::Value::Table(base_table), toml::Value::Table(override_table)) => {
            let mut merged = base_table;
            for (key, value) in override_table {
                if let Some(existing) = merged.get(&key) {
                    merged.insert(key, merge_values(existing.clone(), value));
                } else {
                    merged.insert(key, value);
                }
            }
            toml::Value::Table(merged)
        }
        (_, override_val) => override_val,
    }
}

/// TOML 值 → Lua 值
fn toml_to_lua(lua: &Lua, value: &toml::Value) -> LuaResult<Value> {
    match value {
        toml::Value::String(s) => Ok(Value::String(lua.create_string(s)?)),
        toml::Value::Integer(i) => Ok(Value::Integer(*i)),
        toml::Value::Float(f) => Ok(Value::Number(*f)),
        toml::Value::Boolean(b) => Ok(Value::Boolean(*b)),
        toml::Value::Array(arr) => {
            let table = lua.create_table()?;
            for (i, item) in arr.iter().enumerate() {
                table.set(i + 1, toml_to_lua(lua, item)?)?;
            }
            Ok(Value::Table(table))
        }
        toml::Value::Table(map) => {
            let table = lua.create_table()?;
            for (key, val) in map {
                table.set(key.as_str(), toml_to_lua(lua, val)?)?;
            }
            Ok(Value::Table(table))
        }
        toml::Value::Datetime(dt) => Ok(Value::String(lua.create_string(dt.to_string())?)),
    }
}

/// Lua 值 → TOML 值
fn lua_to_toml(value: Value) -> LuaResult<toml::Value> {
    match value {
        Value::Nil => Ok(toml::Value::String("".into())),
        Value::Boolean(b) => Ok(toml::Value::Boolean(b)),
        Value::Integer(i) => Ok(toml::Value::Integer(i)),
        Value::Number(n) => Ok(toml::Value::Float(n)),
        Value::String(s) => Ok(toml::Value::String(s.to_str()?.to_string())),
        Value::Table(table) => {
            let mut map = toml::map::Map::new();
            for pair in table.pairs::<String, Value>() {
                let (key, val) = pair?;
                map.insert(key, lua_to_toml(val)?);
            }
            Ok(toml::Value::Table(map))
        }
        _ => Err(mlua::Error::external("不支持的 Lua 值类型")),
    }
}

/// TOML 值按点分路径获取
///
/// 支持 `[[array]]` 语法：遇到 Array 时自动取第一个元素。
fn get_by_path<'a>(value: &'a toml::Value, key: &str) -> Option<&'a toml::Value> {
    let parts: Vec<&str> = key.split('.').collect();
    let mut current = value;
    for part in parts {
        match current {
            toml::Value::Table(table) => {
                current = table.get(part)?;
            }
            toml::Value::Array(arr) => {
                // [[array]] 语法：自动取第一个元素
                current = arr.first()?;
                if let toml::Value::Table(table) = current {
                    current = table.get(part)?;
                } else {
                    return None;
                }
            }
            _ => return None,
        }
    }
    Some(current)
}

/// TOML 值按点分路径设置
fn set_by_path(value: &mut toml::Value, key: &str, new_val: toml::Value) {
    let parts: Vec<&str> = key.split('.').collect();
    if parts.is_empty() {
        return;
    }
    let mut current = value;
    for part in &parts[..parts.len() - 1] {
        match current {
            toml::Value::Table(table) => {
                if !table.contains_key(*part) {
                    table.insert((*part).to_string(), toml::Value::Table(toml::map::Map::new()));
                }
                current = table.get_mut(*part).unwrap();
            }
            _ => return,
        }
    }
    if let toml::Value::Table(table) = current {
        table.insert(parts.last().unwrap().to_string(), new_val);
    }
}

/// TOML 值按点分路径删除
fn delete_by_path(value: &mut toml::Value, key: &str) -> bool {
    let parts: Vec<&str> = key.split('.').collect();
    if parts.is_empty() {
        return false;
    }
    let mut current = value;
    for part in &parts[..parts.len() - 1] {
        match current {
            toml::Value::Table(table) => {
                current = match table.get_mut(*part) {
                    Some(v) => v,
                    None => return false,
                };
            }
            _ => return false,
        }
    }
    if let toml::Value::Table(table) = current {
        table.remove(*parts.last().unwrap()).is_some()
    } else {
        false
    }
}

// ═══════════════════════════════════════════════════════════
// 全局默认配置实例（Mutex 保护）
// ═══════════════════════════════════════════════════════════

static DEFAULT_CONFIG: std::sync::OnceLock<Mutex<ConfigManager>> = std::sync::OnceLock::new();

struct ConfigManager {
    config: toml::Value,
    path: Option<PathBuf>,
    dirty: bool,
}

impl ConfigManager {
    fn new() -> Self {
        let defaults = default_config();
        let mut table = toml::map::Map::new();
        for (key, value) in defaults {
            table.insert(key, value);
        }
        Self {
            config: toml::Value::Table(table),
            path: None,
            dirty: false,
        }
    }

    fn load(&mut self, path: &str) -> Result<(), String> {
        let path_buf = PathBuf::from(path);
        if !path_buf.exists() {
            self.path = Some(path_buf);
            return Ok(());
        }
        let content = fs::read_to_string(&path_buf)
            .map_err(|e| format!("读取配置文件失败: {e}"))?;
        let config: toml::Value = toml::from_str(&content)
            .map_err(|e| format!("解析 TOML 失败: {e}"))?;

        let defaults = default_config();
        let mut merged_table = toml::map::Map::new();
        for (key, default_value) in defaults {
            if let Some(file_value) = config.get(&key) {
                merged_table.insert(key, merge_values(default_value, file_value.clone()));
            } else {
                merged_table.insert(key, default_value);
            }
        }
        if let toml::Value::Table(file_table) = &config {
            for (key, value) in file_table {
                if !merged_table.contains_key(key) {
                    merged_table.insert(key.clone(), value.clone());
                }
            }
        }
        self.config = toml::Value::Table(merged_table);
        self.path = Some(path_buf);
        self.dirty = false;
        Ok(())
    }

    fn save(&self, path: Option<&str>) -> Result<(), String> {
        let save_path = match path {
            Some(p) => PathBuf::from(p),
            None => match &self.path {
                Some(p) => p.clone(),
                None => return Err("未指定保存路径".into()),
            },
        };
        if let Some(parent) = save_path.parent() {
            fs::create_dir_all(parent)
                .map_err(|e| format!("创建目录失败: {e}"))?;
        }
        let content = toml::to_string_pretty(&self.config)
            .map_err(|e| format!("序列化 TOML 失败: {e}"))?;
        let header = "# XiYuan Mailbox Configuration\n# 汐源邮箱配置文件\n\n";
        fs::write(&save_path, format!("{header}{content}"))
            .map_err(|e| format!("写入配置文件失败: {e}"))?;
        Ok(())
    }
}

fn get_manager() -> &'static Mutex<ConfigManager> {
    DEFAULT_CONFIG.get_or_init(|| Mutex::new(ConfigManager::new()))
}

// ═══════════════════════════════════════════════════════════
// 纯 Rust API（无 Lua 依赖，供 api/mod.rs 直调）
// ═══════════════════════════════════════════════════════════

/// 加载配置文件（纯 Rust，无 Lua 依赖）
///
/// 路径不存在时静默忽略（使用默认值），其他错误返回 Err。
pub fn config_load_file(path: &str) -> Result<(), String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    m.load(path)
}

/// 按点分路径读取配置值（纯 Rust，无 Lua 依赖）
pub fn config_get_string(key: &str) -> Option<String> {
    let mgr = get_manager();
    let m = mgr.lock().ok()?;
    get_by_path(&m.config, key).map(|v| {
        if let toml::Value::String(s) = v {
            s.clone()
        } else {
            v.to_string()
        }
    })
}

/// 按点分路径读取整数配置值
pub fn config_get_int(key: &str) -> Option<i64> {
    let mgr = get_manager();
    let m = mgr.lock().ok()?;
    get_by_path(&m.config, key).and_then(|v| {
        if let toml::Value::Integer(i) = v {
            Some(*i)
        } else {
            None
        }
    })
}

/// 按点分路径读取布尔配置值
pub fn config_get_bool(key: &str) -> Option<bool> {
    let mgr = get_manager();
    let m = mgr.lock().ok()?;
    get_by_path(&m.config, key).and_then(|v| {
        if let toml::Value::Boolean(b) = v {
            Some(*b)
        } else {
            None
        }
    })
}

// ═══════════════════════════════════════════════════════════
// Lua 绑定函数（全局单例模式）
// ═══════════════════════════════════════════════════════════

fn config_load(_lua: &Lua, path: String) -> LuaResult<Value> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    match m.load(&path) {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Ok(Value::String(_lua.create_string(&e)?)),
    }
}

fn config_save(_lua: &Lua, path: Option<String>) -> LuaResult<Value> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    match m.save(path.as_deref()) {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Ok(Value::String(_lua.create_string(&e)?)),
    }
}

fn config_get(lua: &Lua, (key, default): (String, Option<Value>)) -> LuaResult<Value> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    match get_by_path(&m.config, &key) {
        Some(value) => toml_to_lua(lua, value),
        None => Ok(default.unwrap_or(Value::Nil)),
    }
}

fn config_set(_lua: &Lua, (key, value): (String, Value)) -> LuaResult<bool> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    let toml_value = lua_to_toml(value)?;
    set_by_path(&mut m.config, &key, toml_value);
    m.dirty = true;
    Ok(true)
}

fn config_delete(_lua: &Lua, key: String) -> LuaResult<bool> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    let deleted = delete_by_path(&mut m.config, &key);
    if deleted {
        m.dirty = true;
    }
    Ok(deleted)
}

fn config_has(_lua: &Lua, key: String) -> LuaResult<bool> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    Ok(get_by_path(&m.config, &key).is_some())
}

fn config_reset(_lua: &Lua, _: ()) -> LuaResult<bool> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    let defaults = default_config();
    let mut table = toml::map::Map::new();
    for (key, value) in defaults {
        table.insert(key, value);
    }
    m.config = toml::Value::Table(table);
    m.dirty = true;
    Ok(true)
}

fn config_all(lua: &Lua, _: ()) -> LuaResult<Value> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    toml_to_lua(lua, &m.config)
}

fn config_is_dirty(_lua: &Lua, _: ()) -> LuaResult<bool> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    Ok(m.dirty)
}

fn config_get_path(lua: &Lua, _: ()) -> LuaResult<Value> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    match &m.path {
        Some(path) => Ok(Value::String(lua.create_string(path.to_string_lossy().into_owned())?)),
        None => Ok(Value::Nil),
    }
}

/// 重置脏标记（测试辅助）
fn config_clear_dirty(_lua: &Lua, _: ()) -> LuaResult<bool> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| mlua::Error::external(e.to_string()))?;
    m.dirty = false;
    Ok(true)
}

// ═══════════════════════════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;

    m.set("load", lua.create_function(config_load)?)?;
    m.set("save", lua.create_function(config_save)?)?;
    m.set("get", lua.create_function(config_get)?)?;
    m.set("set", lua.create_function(config_set)?)?;
    m.set("delete", lua.create_function(config_delete)?)?;
    m.set("has", lua.create_function(config_has)?)?;
    m.set("reset", lua.create_function(config_reset)?)?;
    m.set("all", lua.create_function(config_all)?)?;
    m.set("is_dirty", lua.create_function(config_is_dirty)?)?;
    m.set("get_path", lua.create_function(config_get_path)?)?;
    m.set("clear_dirty", lua.create_function(config_clear_dirty)?)?;

    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    // 全局单例需要串行化测试（避免状态泄漏）
    static TEST_LOCK: std::sync::Mutex<()> = std::sync::Mutex::new(());

    #[test]
    fn test_config_get_default() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.reset()
            config.clear_dirty()
            local name = config.get("app.name", "unknown")
            assert(name == "XiYuan Mailbox", "default app.name, got: " .. tostring(name))
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn test_config_set_get() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.reset()
            config.clear_dirty()
            config.set("app.name", "Test App")
            local name = config.get("app.name", "unknown")
            assert(name == "Test App", "should return set value, got: " .. tostring(name))
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn test_config_has() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.reset()
            config.clear_dirty()
            assert(config.has("app.name"), "should have app.name")
            assert(not config.has("nonexistent.key"), "should not have nonexistent key")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn test_config_delete() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.reset()
            config.clear_dirty()
            assert(config.has("app.name"), "should have app.name before delete")
            local deleted = config.delete("app.name")
            assert(deleted, "delete should return true")
            assert(not config.has("app.name"), "should not have app.name after delete")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn test_config_dirty() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.reset()
            config.clear_dirty()
            assert(not config.is_dirty(), "should not be dirty initially")
            config.set("app.name", "Test")
            assert(config.is_dirty(), "should be dirty after set")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn test_config_reset() {
        let _guard = TEST_LOCK.lock().unwrap();
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("config", m).unwrap();

        lua.load(
            r#"
            config.set("app.name", "Modified")
            config.reset()
            local name = config.get("app.name", "unknown")
            assert(name == "XiYuan Mailbox", "should reset to default, got: " .. tostring(name))
        "#,
        )
        .exec()
        .unwrap();
    }
}
