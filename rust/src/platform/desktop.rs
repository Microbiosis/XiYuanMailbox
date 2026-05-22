// desktop.rs — 跨平台桌面交互 (URL/文件管理器/终端)
// 暴露为 ext.platform.desktop.*
// 使用 std::process::Command 参数数组，无命令注入风险

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::process::Command;

fn open_url(_lua: &Lua, url: String) -> LuaResult<Value> {
    let result = {
        #[cfg(target_os = "linux")]
        {
            Command::new("xdg-open").arg(&url).spawn()
        }
        #[cfg(target_os = "macos")]
        {
            Command::new("open").arg(&url).spawn()
        }
        #[cfg(target_os = "windows")]
        {
            Command::new("cmd").args(["/c", "start", "", &url]).spawn()
        }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        {
            Command::new("xdg-open").arg(&url).spawn()
        }
    };
    Ok(Value::Boolean(result.is_ok()))
}

fn open_file_manager(_lua: &Lua, path: String) -> LuaResult<Value> {
    let result = {
        #[cfg(target_os = "linux")]
        {
            Command::new("xdg-open").arg(&path).spawn()
        }
        #[cfg(target_os = "macos")]
        {
            Command::new("open").arg(&path).spawn()
        }
        #[cfg(target_os = "windows")]
        {
            Command::new("explorer")
                .arg(&path.replace('/', "\\"))
                .spawn()
        }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        {
            Command::new("xdg-open").arg(&path).spawn()
        }
    };
    Ok(Value::Boolean(result.is_ok()))
}

fn open_terminal(_lua: &Lua, cwd: Option<String>) -> LuaResult<Value> {
    let ok = {
        #[cfg(target_os = "linux")]
        {
            let terms = [
                "x-terminal-emulator",
                "gnome-terminal",
                "konsole",
                "xfce4-terminal",
                "xterm",
            ];
            terms.iter().any(|t| {
                let available = Command::new("which")
                    .arg(t)
                    .output()
                    .map(|o| o.status.success())
                    .unwrap_or(false);
                if !available {
                    return false;
                }
                let mut c = Command::new(t);
                if let Some(ref dir) = cwd {
                    c.current_dir(dir);
                }
                c.spawn().is_ok()
            })
        }
        #[cfg(target_os = "macos")]
        {
            Command::new("open")
                .args(["-a", "Terminal"])
                .spawn()
                .is_ok()
        }
        #[cfg(target_os = "windows")]
        {
            let mut c = Command::new("cmd");
            c.args(["/c", "start", "cmd"]);
            if let Some(ref dir) = cwd {
                c.current_dir(dir);
            }
            c.spawn().is_ok()
        }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        {
            let mut c = Command::new("xterm");
            if let Some(ref dir) = cwd {
                c.current_dir(dir);
            }
            c.spawn().is_ok()
        }
    };
    Ok(Value::Boolean(ok))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("open_url", lua.create_function(open_url)?)?;
    m.set("open_file_manager", lua.create_function(open_file_manager)?)?;
    m.set("open_terminal", lua.create_function(open_terminal)?)?;
    Ok(m)
}
