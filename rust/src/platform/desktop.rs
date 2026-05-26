// desktop.rs — 跨平台桌面交互 (URL/文件管理器/终端)
// 暴露为 ext.platform.desktop.*
// 使用 std::process::Command 参数数组，无命令注入风险
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table};
use std::process::Command;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn open_url(url: &str) -> bool {
    let result = {
        #[cfg(target_os = "linux")]
        { Command::new("xdg-open").arg(url).spawn() }
        #[cfg(target_os = "macos")]
        { Command::new("open").arg(url).spawn() }
        #[cfg(target_os = "windows")]
        { Command::new("cmd").args(["/c", "start", "", url]).spawn() }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        { Command::new("xdg-open").arg(url).spawn() }
    };
    result.is_ok()
}

pub fn open_file_manager(path: &str) -> bool {
    let result = {
        #[cfg(target_os = "linux")]
        { Command::new("xdg-open").arg(path).spawn() }
        #[cfg(target_os = "macos")]
        { Command::new("open").arg(path).spawn() }
        #[cfg(target_os = "windows")]
        { Command::new("explorer").arg(path.replace('/', "\\")).spawn() }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        { Command::new("xdg-open").arg(path).spawn() }
    };
    result.is_ok()
}

pub fn open_terminal(cwd: Option<&str>) -> bool {
    #[cfg(target_os = "linux")]
    {
        let terms = ["x-terminal-emulator", "gnome-terminal", "konsole", "xfce4-terminal", "xterm"];
        terms.iter().any(|t| {
            let available = Command::new("which").arg(t).output()
                .map(|o| o.status.success()).unwrap_or(false);
            if !available { return false; }
            let mut c = Command::new(t);
            if let Some(dir) = cwd { c.current_dir(dir); }
            c.spawn().is_ok()
        })
    }
    #[cfg(target_os = "macos")]
    {
        Command::new("open").args(["-a", "Terminal"]).spawn().is_ok()
    }
    #[cfg(target_os = "windows")]
    {
        let mut c = Command::new("cmd");
        c.args(["/c", "start", "cmd"]);
        if let Some(dir) = cwd { c.current_dir(dir); }
        c.spawn().is_ok()
    }
    #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
    {
        let mut c = Command::new("xterm");
        if let Some(dir) = cwd { c.current_dir(dir); }
        c.spawn().is_ok()
    }
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("open_url", lua.create_function(|_, url: String| Ok(open_url(&url)))?)?;
    m.set("open_file_manager", lua.create_function(|_, path: String| Ok(open_file_manager(&path)))?)?;
    m.set("open_terminal", lua.create_function(|_, cwd: Option<String>| Ok(open_terminal(cwd.as_deref())))?)?;
    Ok(m)
}
