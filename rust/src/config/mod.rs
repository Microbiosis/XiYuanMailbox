// config/mod.rs — TOML 配置管理
// V3.5.3: 纯 Rust 配置管理

use std::collections::HashMap;
use std::fs;
use std::path::PathBuf;
use std::sync::Mutex;

/// 默认配置值
fn default_config() -> HashMap<String, toml::Value> {
    let mut defaults = HashMap::new();

    let mut app = toml::map::Map::new();
    app.insert("name".into(), toml::Value::String("XiYuan Mailbox".into()));
    app.insert(
        "version".into(),
        toml::Value::String(env!("CARGO_PKG_VERSION").into()),
    );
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
    imap.insert(
        "host".into(),
        toml::Value::String("imap.example.com".into()),
    );
    imap.insert("port".into(), toml::Value::Integer(993));
    imap.insert("use_tls".into(), toml::Value::Boolean(true));
    imap.insert("timeout".into(), toml::Value::Integer(30));
    server.insert("imap".into(), toml::Value::Table(imap));
    let mut smtp = toml::map::Map::new();
    smtp.insert(
        "host".into(),
        toml::Value::String("smtp.example.com".into()),
    );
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
                    table.insert(
                        (*part).to_string(),
                        toml::Value::Table(toml::map::Map::new()),
                    );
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
        let content =
            fs::read_to_string(&path_buf).map_err(|e| format!("读取配置文件失败: {e}"))?;
        let config: toml::Value =
            toml::from_str(&content).map_err(|e| format!("解析 TOML 失败: {e}"))?;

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
            fs::create_dir_all(parent).map_err(|e| format!("创建目录失败: {e}"))?;
        }
        let content =
            toml::to_string_pretty(&self.config).map_err(|e| format!("序列化 TOML 失败: {e}"))?;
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
// 纯 Rust API（供 api/mod.rs 直调）
// ═══════════════════════════════════════════════════════════

/// 加载配置文件（纯 Rust）
///
/// 路径不存在时静默忽略（使用默认值），其他错误返回 Err。
pub fn config_load_file(path: &str) -> Result<(), String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    m.load(path)
}

/// 按点分路径读取配置值（纯 Rust）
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

/// 按点分路径设置配置值（纯 Rust）
pub fn config_set_value(key: &str, value: toml::Value) -> Result<(), String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    set_by_path(&mut m.config, key, value);
    m.dirty = true;
    Ok(())
}

/// 按点分路径删除配置值（纯 Rust）
pub fn config_delete_value(key: &str) -> Result<bool, String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    let deleted = delete_by_path(&mut m.config, key);
    if deleted {
        m.dirty = true;
    }
    Ok(deleted)
}

/// 按点分路径检查配置是否存在（纯 Rust）
pub fn config_has_value(key: &str) -> Result<bool, String> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| e.to_string())?;
    Ok(get_by_path(&m.config, key).is_some())
}

/// 保存配置到文件（纯 Rust）
pub fn config_save_file(path: Option<&str>) -> Result<(), String> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| e.to_string())?;
    m.save(path)
}

/// 重置为默认配置（纯 Rust）
pub fn config_reset_defaults() -> Result<(), String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    let defaults = default_config();
    let mut table = toml::map::Map::new();
    for (key, value) in defaults {
        table.insert(key, value);
    }
    m.config = toml::Value::Table(table);
    m.dirty = true;
    Ok(())
}

/// 获取配置文件路径（纯 Rust）
pub fn config_get_path() -> Option<PathBuf> {
    let mgr = get_manager();
    let m = mgr.lock().ok()?;
    m.path.clone()
}

/// 是否有未保存的更改（纯 Rust）
pub fn config_is_dirty() -> Result<bool, String> {
    let mgr = get_manager();
    let m = mgr.lock().map_err(|e| e.to_string())?;
    Ok(m.dirty)
}

/// 重置脏标记（纯 Rust）
pub fn config_clear_dirty() -> Result<(), String> {
    let mgr = get_manager();
    let mut m = mgr.lock().map_err(|e| e.to_string())?;
    m.dirty = false;
    Ok(())
}
