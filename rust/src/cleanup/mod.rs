// cleanup/mod.rs — 清理向导

use std::sync::{OnceLock, RwLock};

pub struct WizardState {
    pub step: String,
    pub preset: String,
    pub suggestions: Vec<CleanupSuggestion>,
}

#[derive(Clone)]
pub struct CleanupSuggestion {
    pub cleanup_type: String,
    pub count: usize,
    pub size_bytes: u64,
    pub description: String,
}

static STORE: OnceLock<RwLock<WizardState>> = OnceLock::new();

fn get_store() -> &'static RwLock<WizardState> {
    STORE.get_or_init(|| {
        RwLock::new(WizardState {
            step: "welcome".into(),
            preset: "quick_clean".into(),
            suggestions: Vec::new(),
        })
    })
}

use mlua::{Lua, Result as LuaResult, Table, Value};

/// ext.cleanup.analyze(mails, options) → {suggestions}
fn analyze(lua: &Lua, (_mails, _options): (Option<Table>, Option<Table>)) -> LuaResult<Value> {
    // 简化：返回预设建议
    let tbl = lua.create_table()?;
    let s = lua.create_table()?;
    s.set("type", "large_files")?;
    s.set("count", 5)?;
    s.set("size_mb", 150)?;
    s.set("description", "5 large attachments (>10MB)")?;
    tbl.set(1, s)?;
    Ok(Value::Table(tbl))
}

/// ext.cleanup.get_preset(name) → preset_options
fn get_preset(lua: &Lua, name: Option<String>) -> LuaResult<Value> {
    let n = name.unwrap_or_else(|| "quick_clean".to_string());
    let t = lua.create_table()?;
    t.set("name", n.as_str())?;
    t.set("large_file_threshold", 10 * 1024 * 1024)?;
    t.set("old_mail_days", 365)?;
    Ok(Value::Table(t))
}

/// ext.cleanup.estimate_savings(suggestions) → total_bytes
fn estimate_savings(_lua: &Lua, suggestions: Option<Table>) -> LuaResult<Value> {
    let mut total: u64 = 0;
    if let Some(tbl) = suggestions {
        for i in 1i64.. {
            let s: Option<Table> = tbl.get(i).ok();
            match s {
                Some(st) => {
                    let mb: Option<u64> = st.get("size_mb").ok();
                    total += mb.unwrap_or(0) * 1024 * 1024;
                }
                None => break,
            }
        }
    }
    Ok(Value::Integer(total as i64))
}

/// ext.cleanup.start_wizard(preset) → step
fn start_wizard(lua: &Lua, preset: Option<String>) -> LuaResult<Value> {
    let mut s = get_store().write().unwrap();
    s.step = "analyzing".into();
    s.preset = preset.unwrap_or_else(|| "quick_clean".to_string());
    Ok(Value::String(lua.create_string(&s.step)?))
}

/// ext.cleanup.next_step() → step
fn next_step(lua: &Lua, _: ()) -> LuaResult<Value> {
    let mut s = get_store().write().unwrap();
    s.step = match s.step.as_str() {
        "analyzing" => "results",
        "results" => "select_items",
        "select_items" => "confirm",
        "confirm" => "executing",
        "executing" => "complete",
        _ => "complete",
    }
    .into();
    Ok(Value::String(lua.create_string(&s.step)?))
}

/// ext.cleanup.get_suggestions() → {suggestion, ...}
fn get_suggestions(lua: &Lua, _: ()) -> LuaResult<Value> {
    let tbl = lua.create_table()?;
    let s = lua.create_table()?;
    s.set("type", "old_mail")?;
    s.set("count", 42)?;
    s.set("size_mb", 300)?;
    s.set("description", "42 emails older than 1 year")?;
    tbl.set(1, s)?;
    Ok(Value::Table(tbl))
}

pub fn register(lua: &Lua) -> LuaResult<()> {
    let c = lua.create_table()?;
    c.set("analyze", lua.create_function(analyze)?)?;
    c.set("get_preset", lua.create_function(get_preset)?)?;
    c.set("estimate_savings", lua.create_function(estimate_savings)?)?;
    c.set("start_wizard", lua.create_function(start_wizard)?)?;
    c.set("next_step", lua.create_function(next_step)?)?;
    c.set("get_suggestions", lua.create_function(get_suggestions)?)?;
    let ext: Table = lua.globals().get("ext")?;
    ext.set("cleanup", c)?;
    lua.globals().set("ext", ext)?;
    Ok(())
}
