// system.rs — 跨平台系统信息 (OS/架构/CPU/内存/主机名/用户/PID)
// 暴露为 ext.platform.system.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::process::Command;

fn os_name(lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::String(lua.create_string(std::env::consts::OS)?))
}

fn arch(lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::String(lua.create_string(std::env::consts::ARCH)?))
}

fn is_64bit(_lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::Boolean(std::mem::size_of::<usize>() == 8))
}

fn arch_family(lua: &Lua, _: ()) -> LuaResult<Value> {
    let family = match std::env::consts::ARCH {
        "x86_64" | "x86" => "x86",
        "aarch64" | "arm" => "arm",
        "riscv64" | "riscv32" => "riscv",
        a if a.starts_with("arm") => "arm",
        a if a.starts_with("riscv") => "riscv",
        _ => "unknown",
    };
    Ok(Value::String(lua.create_string(family)?))
}

fn arch_bits(_lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::Integer(if std::mem::size_of::<usize>() == 8 {
        64
    } else {
        32
    }))
}

fn target_triple(lua: &Lua, _: ()) -> LuaResult<Value> {
    let arch_map = match std::env::consts::ARCH {
        "x86_64" => "x86_64",
        "x86" => "i686",
        "aarch64" => "aarch64",
        "arm" => "armv7l",
        "riscv64" => "riscv64",
        "riscv32" => "riscv32",
        other => other,
    };
    Ok(Value::String(
        lua.create_string(format!("{}-{}", std::env::consts::OS, arch_map))?,
    ))
}

fn cpu_count(_lua: &Lua, _: ()) -> LuaResult<Value> {
    let n = std::thread::available_parallelism()
        .map(|p| p.get() as i64)
        .unwrap_or(1);
    Ok(Value::Integer(n))
}

fn total_memory(_lua: &Lua, _: ()) -> LuaResult<Value> {
    #[cfg(target_os = "linux")]
    {
        if let Ok(content) = std::fs::read_to_string("/proc/meminfo") {
            for line in content.lines() {
                if line.starts_with("MemTotal:") {
                    let kb: u64 = line
                        .split_whitespace()
                        .nth(1)
                        .and_then(|s| s.parse().ok())
                        .unwrap_or(0);
                    return Ok(Value::Integer((kb * 1024) as i64));
                }
            }
        }
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(output) = Command::new("sysctl")
            .args(["-n", "hw.memsize"])
            .output()
        {
            if let Ok(bytes) = String::from_utf8(output.stdout) {
                if let Ok(n) = bytes.trim().parse::<i64>() {
                    return Ok(Value::Integer(n));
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
                if let Some(val) = line.strip_prefix("TotalVisibleMemorySize=") {
                    if let Ok(kb) = val.trim().parse::<i64>() {
                        return Ok(Value::Integer(kb * 1024));
                    }
                }
            }
        }
    }
    Ok(Value::Integer(1))
}

fn username(lua: &Lua, _: ()) -> LuaResult<Value> {
    let user = std::env::var("USER")
        .or_else(|_| std::env::var("USERNAME"))
        .unwrap_or_else(|_| "user".to_string());
    Ok(Value::String(lua.create_string(&user)?))
}

fn hostname(lua: &Lua, _: ()) -> LuaResult<Value> {
    let name = Command::new("hostname")
        .output()
        .ok()
        .and_then(|o| String::from_utf8(o.stdout).ok())
        .map(|s| s.trim().to_string())
        .unwrap_or_else(|| {
            std::env::var("HOSTNAME")
                .or_else(|_| std::env::var("COMPUTERNAME"))
                .unwrap_or_else(|_| "localhost".to_string())
        });
    Ok(Value::String(lua.create_string(&name)?))
}

fn pid(_lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::Integer(std::process::id() as i64))
}

fn os_version(lua: &Lua, _: ()) -> LuaResult<Value> {
    #[cfg(target_os = "linux")]
    {
        if let Ok(content) = std::fs::read_to_string("/etc/os-release") {
            for line in content.lines() {
                if let Some(rest) = line.strip_prefix("PRETTY_NAME=") {
                    let name = rest.trim_matches('"').to_string();
                    return Ok(Value::String(lua.create_string(&name)?));
                }
            }
        }
        return Ok(Value::String(lua.create_string("Linux")?));
    }
    #[cfg(target_os = "macos")]
    {
        if let Ok(output) = Command::new("sw_vers")
            .arg("-productVersion")
            .output()
        {
            if let Ok(ver) = String::from_utf8(output.stdout) {
                return Ok(Value::String(
                    lua.create_string(&format!("macOS {}", ver.trim()))?,
                ));
            }
        }
        return Ok(Value::String(lua.create_string("macOS")?));
    }
    #[cfg(target_os = "windows")]
    {
        let ver = std::env::var("OS").unwrap_or_else(|_| "Windows".to_string());
        return Ok(Value::String(lua.create_string(&ver)?));
    }
    #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
    {
        Ok(Value::String(lua.create_string("Unknown")?))
    }
}

fn identifier(lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::String(lua.create_string(format!(
        "{}-{}",
        std::env::consts::OS,
        std::env::consts::ARCH
    ))?))
}

fn display_name(lua: &Lua, _: ()) -> LuaResult<Value> {
    let name = match std::env::consts::OS {
        "linux" => "Linux",
        "macos" => "macOS",
        "windows" => "Windows",
        "android" => "Android",
        other => other,
    };
    Ok(Value::String(lua.create_string(name)?))
}

fn terminal_size(lua: &Lua, _: ()) -> LuaResult<Value> {
    match terminal_size::terminal_size() {
        Some((w, h)) => {
            let t = lua.create_table_with_capacity(0, 2)?;
            t.set("cols", w.0 as i64)?;
            t.set("rows", h.0 as i64)?;
            Ok(Value::Table(t))
        }
        None => Ok(Value::Nil),
    }
}

fn locale(lua: &Lua, _: ()) -> LuaResult<Value> {
    match sys_locale::get_locale() {
        Some(loc) => Ok(Value::String(lua.create_string(&loc)?)),
        None => Ok(Value::Nil),
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("os_name", lua.create_function(os_name)?)?;
    m.set("arch", lua.create_function(arch)?)?;
    m.set("is_64bit", lua.create_function(is_64bit)?)?;
    m.set("arch_family", lua.create_function(arch_family)?)?;
    m.set("arch_bits", lua.create_function(arch_bits)?)?;
    m.set("target_triple", lua.create_function(target_triple)?)?;
    m.set("cpu_count", lua.create_function(cpu_count)?)?;
    m.set("total_memory", lua.create_function(total_memory)?)?;
    m.set("username", lua.create_function(username)?)?;
    m.set("hostname", lua.create_function(hostname)?)?;
    m.set("pid", lua.create_function(pid)?)?;
    m.set("os_version", lua.create_function(os_version)?)?;
    m.set("identifier", lua.create_function(identifier)?)?;
    m.set("terminal_size", lua.create_function(terminal_size)?)?;
    m.set("locale", lua.create_function(locale)?)?;
    m.set("display_name", lua.create_function(display_name)?)?;
    Ok(m)
}
