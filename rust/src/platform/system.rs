// system.rs — 跨平台系统信息 (OS/架构/CPU/内存/主机名/用户/PID)
// 暴露为 ext.platform.system.*
//
// V3.5.2 阶段 D: 纯 Rust 核心函数为 pub，Lua 绑定为薄委托。

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::process::Command;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn os_name() -> &'static str { std::env::consts::OS }
pub fn arch() -> &'static str { std::env::consts::ARCH }
pub fn is_64bit() -> bool { std::mem::size_of::<usize>() == 8 }

pub fn arch_family() -> &'static str {
    match std::env::consts::ARCH {
        "x86_64" | "x86" => "x86",
        "aarch64" | "arm" => "arm",
        "riscv64" | "riscv32" => "riscv",
        a if a.starts_with("arm") => "arm",
        a if a.starts_with("riscv") => "riscv",
        _ => "unknown",
    }
}

pub fn arch_bits() -> i64 {
    if std::mem::size_of::<usize>() == 8 { 64 } else { 32 }
}

pub fn target_triple() -> String {
    let arch_map = match std::env::consts::ARCH {
        "x86_64" => "x86_64",
        "x86" => "i686",
        "aarch64" => "aarch64",
        "arm" => "armv7l",
        "riscv64" => "riscv64",
        "riscv32" => "riscv32",
        other => other,
    };
    format!("{}-{arch_map}", std::env::consts::OS)
}

pub fn cpu_count() -> i64 {
    std::thread::available_parallelism().map(|p| p.get() as i64).unwrap_or(1)
}

pub fn total_memory() -> i64 {
    #[cfg(target_os = "linux")]
    {
        if let Ok(content) = std::fs::read_to_string("/proc/meminfo") {
            for line in content.lines() {
                if line.starts_with("MemTotal:") {
                    if let Some(kb) = line.split_whitespace().nth(1).and_then(|s| s.parse::<u64>().ok()) {
                        return (kb * 1024) as i64;
                    }
                }
            }
        }
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(output) = Command::new("sysctl").args(["-n", "hw.memsize"]).output() {
            if let Ok(bytes) = String::from_utf8(output.stdout) {
                if let Ok(n) = bytes.trim().parse::<i64>() {
                    return n;
                }
            }
        }
    }
    #[cfg(target_os = "windows")]
    {
        if let Ok(output) = Command::new("wmic")
            .args(["OS", "get", "TotalVisibleMemorySize", "/value"])
            .output()
        {
            let stdout = String::from_utf8_lossy(&output.stdout);
            for line in stdout.lines() {
                if let Some(val) = line.strip_prefix("TotalVisibleMemorySize=")
                    && let Ok(kb) = val.trim().parse::<i64>() {
                        return kb * 1024;
                    }
            }
        }
    }
    1
}

pub fn username() -> String {
    std::env::var("USER")
        .or_else(|_| std::env::var("USERNAME"))
        .unwrap_or_else(|_| "user".to_string())
}

pub fn hostname() -> String {
    Command::new("hostname")
        .output()
        .ok()
        .and_then(|o| String::from_utf8(o.stdout).ok())
        .map(|s| s.trim().to_string())
        .unwrap_or_else(|| {
            std::env::var("HOSTNAME")
                .or_else(|_| std::env::var("COMPUTERNAME"))
                .unwrap_or_else(|_| "localhost".to_string())
        })
}

pub fn pid() -> i64 { std::process::id() as i64 }

pub fn os_version() -> String {
    #[cfg(target_os = "linux")]
    {
        if let Ok(content) = std::fs::read_to_string("/etc/os-release") {
            for line in content.lines() {
                if let Some(rest) = line.strip_prefix("PRETTY_NAME=") {
                    return rest.trim_matches('"').to_string();
                }
            }
        }
        return "Linux".to_string();
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(output) = Command::new("sw_vers").arg("-productVersion").output() {
            if let Ok(ver) = String::from_utf8(output.stdout) {
                return format!("macOS {}", ver.trim());
            }
        }
        return "macOS".to_string();
    }
    #[cfg(target_os = "windows")]
    {
        std::env::var("OS").unwrap_or_else(|_| "Windows".to_string())
    }
    #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
    {
        "Unknown".to_string()
    }
}

pub fn identifier() -> String {
    format!("{}-{}", std::env::consts::OS, std::env::consts::ARCH)
}

pub fn display_name() -> &'static str {
    match std::env::consts::OS {
        "linux" => "Linux",
        "macos" => "macOS",
        "windows" => "Windows",
        "android" => "Android",
        other => other,
    }
}

pub fn terminal_size() -> Option<(i64, i64)> {
    terminal_size::terminal_size().map(|(w, h)| (w.0 as i64, h.0 as i64))
}

pub fn locale() -> Option<String> {
    sys_locale::get_locale()
}

// ═══════════════════════════════════════
// Lua 绑定（薄委托）
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("os_name", lua.create_function(|lua, (): ()| lua.create_string(os_name()))?)?;
    m.set("arch", lua.create_function(|lua, (): ()| lua.create_string(arch()))?)?;
    m.set("is_64bit", lua.create_function(|_, (): ()| Ok(is_64bit()))?)?;
    m.set("arch_family", lua.create_function(|lua, (): ()| lua.create_string(arch_family()))?)?;
    m.set("arch_bits", lua.create_function(|_, (): ()| Ok(arch_bits()))?)?;
    m.set("target_triple", lua.create_function(|lua, (): ()| lua.create_string(target_triple()))?)?;
    m.set("cpu_count", lua.create_function(|_, (): ()| Ok(cpu_count()))?)?;
    m.set("total_memory", lua.create_function(|_, (): ()| Ok(total_memory()))?)?;
    m.set("username", lua.create_function(|lua, (): ()| lua.create_string(username()))?)?;
    m.set("hostname", lua.create_function(|lua, (): ()| lua.create_string(hostname()))?)?;
    m.set("pid", lua.create_function(|_, (): ()| Ok(pid()))?)?;
    m.set("os_version", lua.create_function(|lua, (): ()| lua.create_string(os_version()))?)?;
    m.set("identifier", lua.create_function(|lua, (): ()| lua.create_string(identifier()))?)?;
    m.set("display_name", lua.create_function(|lua, (): ()| lua.create_string(display_name()))?)?;
    m.set("terminal_size", lua.create_function(|lua, (): ()| -> LuaResult<Value> {
        match terminal_size() {
            Some((cols, rows)) => {
                let t = lua.create_table_with_capacity(0, 2)?;
                t.set("cols", cols)?;
                t.set("rows", rows)?;
                Ok(Value::Table(t))
            }
            None => Ok(Value::Nil),
        }
    })?)?;
    m.set("locale", lua.create_function(|lua, (): ()| -> LuaResult<Value> {
        match locale() {
            Some(loc) => Ok(Value::String(lua.create_string(&loc)?)),
            None => Ok(Value::Nil),
        }
    })?)?;
    Ok(m)
}
