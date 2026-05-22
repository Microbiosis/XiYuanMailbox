// dirs.rs — 跨平台系统目录 (遵循 XDG / Win32 / macOS 规范)
// 暴露为 ext.platform.dirs.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::PathBuf;

fn current_os() -> &'static str {
    std::env::consts::OS
}

fn home_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let home = std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string());
    Ok(Value::String(lua.create_string(&home)?))
}

fn data_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => std::env::var("APPDATA").unwrap_or_else(|_| {
            PathBuf::from(&home_raw())
                .join("AppData/Roaming")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(&home_raw())
            .join("Library/Application Support")
            .to_string_lossy()
            .into_owned(),
        "android" => std::env::var("PREFIX")
            .map(|p| {
                PathBuf::from(p)
                    .join("var/lib/xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".local/share/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
        _ => std::env::var("XDG_DATA_HOME")
            .map(|p| {
                PathBuf::from(p)
                    .join("xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".local/share/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    };
    Ok(Value::String(lua.create_string(&path)?))
}

fn config_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => std::env::var("APPDATA").unwrap_or_else(|_| {
            PathBuf::from(&home_raw())
                .join("AppData/Roaming")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(&home_raw())
            .join("Library/Preferences")
            .to_string_lossy()
            .into_owned(),
        "android" => std::env::var("PREFIX")
            .map(|p| {
                PathBuf::from(p)
                    .join("etc/xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".config/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
        _ => std::env::var("XDG_CONFIG_HOME")
            .map(|p| {
                PathBuf::from(p)
                    .join("xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".config/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    };
    Ok(Value::String(lua.create_string(&path)?))
}

fn cache_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => std::env::var("LOCALAPPDATA").unwrap_or_else(|_| {
            PathBuf::from(&home_raw())
                .join("AppData/Local")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(&home_raw())
            .join("Library/Caches")
            .to_string_lossy()
            .into_owned(),
        "android" => std::env::var("PREFIX")
            .map(|p| {
                PathBuf::from(p)
                    .join("tmp/xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".cache/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
        _ => std::env::var("XDG_CACHE_HOME")
            .map(|p| {
                PathBuf::from(p)
                    .join("xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home_raw())
                    .join(".cache/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    };
    Ok(Value::String(lua.create_string(&path)?))
}

fn temp_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let dir = std::env::temp_dir();
    Ok(Value::String(
        lua.create_string(dir.to_string_lossy().into_owned())?,
    ))
}

fn log_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let base = match current_os() {
        "windows" => PathBuf::from(&data_dir_raw()),
        "macos" => PathBuf::from(&home_raw()).join("Library/Logs"),
        _ => {
            let xdg = std::env::var("XDG_DATA_HOME")
                .map(PathBuf::from)
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".local/share"));
            xdg.join("xiyan/logs")
        }
    };
    Ok(Value::String(
        lua.create_string(base.to_string_lossy().into_owned())?,
    ))
}

fn home_raw() -> String {
    std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string())
}

fn data_dir_raw() -> String {
    let home = home_raw();
    match current_os() {
        "windows" => std::env::var("APPDATA").unwrap_or_else(|_| {
            PathBuf::from(&home)
                .join("AppData/Roaming")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(&home)
            .join("Library/Application Support")
            .to_string_lossy()
            .into_owned(),
        "android" => std::env::var("PREFIX")
            .map(|p| {
                PathBuf::from(p)
                    .join("var/lib/xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home)
                    .join(".local/share/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
        _ => std::env::var("XDG_DATA_HOME")
            .map(|p| {
                PathBuf::from(p)
                    .join("xiyan")
                    .to_string_lossy()
                    .into_owned()
            })
            .unwrap_or_else(|_| {
                PathBuf::from(&home)
                    .join(".local/share/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("home", lua.create_function(home_dir)?)?;
    m.set("data", lua.create_function(data_dir)?)?;
    m.set("config", lua.create_function(config_dir)?)?;
    m.set("cache", lua.create_function(cache_dir)?)?;
    m.set("temp", lua.create_function(temp_dir)?)?;
    m.set("log", lua.create_function(log_dir)?)?;
    Ok(m)
}
