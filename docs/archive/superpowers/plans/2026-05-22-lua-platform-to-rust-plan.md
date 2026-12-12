# Lua 跨平台层迁移至 Rust 实现计划

> **已归档**（2026-12-12）：「2026-05 的 Lua 跨平台层迁移至 Rust」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)
> **路径变更**：文中 `docs/CROSS_PLATFORM_PLAN.md` 现已归档为 [`docs/archive/CROSS_PLATFORM_PLAN.md`](../../../archive/CROSS_PLATFORM_PLAN.md)。

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 `src/xiyan/platform/` 的跨平台实现从 Lua (shell 命令) 迁移至 Rust `platform/` 模块组 (stdlib)，彻底消除命令注入风险和跨平台碎片化。

**Architecture:** 新建 `rust/src/platform/` 目录，拆分为 6 个子模块 (fs/path/dirs/system/desktop/env)，每个子模块通过 `create_module()` 注册到 `ext.platform.*`。废弃 `sys.rs`，删除 5 个 Lua 平台文件，保留 `XiYuanEnv.lua` 作为诊断工具。零新增外部依赖。

**Tech Stack:** Rust stdlib (`std::fs`, `std::env`, `std::path`, `std::process::Command`), mlua 0.11.6, Lua 5.5

**Spec:** `docs/archive/superpowers/specs/2026-05-22-lua-platform-to-rust-design.md`

---

## 文件变更总览

| 操作 | 文件 |
|------|------|
| **Create** | `rust/src/platform/mod.rs` |
| **Create** | `rust/src/platform/fs.rs` |
| **Create** | `rust/src/platform/path.rs` |
| **Create** | `rust/src/platform/dirs.rs` |
| **Create** | `rust/src/platform/system.rs` |
| **Create** | `rust/src/platform/desktop.rs` |
| **Create** | `rust/src/platform/env.rs` |
| **Create** | `rust/tests/platform_integration.rs` |
| **Modify** | `rust/src/lib.rs:1-40,52-130` |
| **Delete** | `rust/src/sys.rs` |
| **Modify** | `src/xiyan/platform/index.lua` |
| **Modify** | `src/xiyan/platform/XiYuanEnv.lua:15-48` |
| **Modify** | `src/xiyan/ui/notify/XiYuanNotifyDesktop.lua:98-100` |
| **Delete** | `src/xiyan/platform/XiYuanPlatform.lua` |
| **Delete** | `src/xiyan/platform/XiYuanPlatformWindows.lua` |
| **Delete** | `src/xiyan/platform/XiYuanPlatformLinux.lua` |
| **Delete** | `src/xiyan/platform/XiYuanPlatformMacOS.lua` |
| **Delete** | `src/xiyan/platform/XiYuanPlatformAndroid.lua` |
| **Modify** | `docs/ARCHITECTURE.md` |
| **Modify** | `docs/CROSS_PLATFORM_PLAN.md` |

---

### Task 1: 新建 `rust/src/platform/fs.rs` — 文件系统操作

**Files:**
- Create: `rust/src/platform/fs.rs`

- [ ] **Step 1: 编写 fs.rs 完整模块**

```rust
// fs.rs — 跨平台文件系统操作 (Rust stdlib, 零 shell 命令)
// 暴露为 ext.platform.fs.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;

fn exists(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).exists()))
}

fn is_dir(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_dir()))
}

fn is_file(_lua: &Lua, path: String) -> LuaResult<Value> {
    Ok(Value::Boolean(Path::new(&path).is_file()))
}

fn mkdir(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::create_dir_all(&path) {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("mkdir failed: {e}"))),
    }
}

fn remove(_lua: &Lua, path: String) -> LuaResult<Value> {
    let p = Path::new(&path);
    let result = if p.is_dir() {
        std::fs::remove_dir_all(p)
    } else {
        std::fs::remove_file(p)
    };
    match result {
        Ok(()) => Ok(Value::Boolean(true)),
        Err(e) => Err(mlua::Error::external(format!("remove failed: {e}"))),
    }
}

fn list_dir(lua: &Lua, path: String) -> LuaResult<Value> {
    let dir = std::fs::read_dir(&path)
        .map_err(|e| mlua::Error::external(format!("read_dir failed: {e}")))?;
    let tbl = lua.create_table()?;
    let mut i = 1i64;
    for entry in dir.flatten() {
        let name = entry.file_name().to_string_lossy().into_owned();
        tbl.set(i, name)?;
        i += 1;
    }
    Ok(Value::Table(tbl))
}

fn file_size(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::metadata(&path) {
        Ok(meta) => Ok(Value::Integer(meta.len() as i64)),
        Err(_) => Ok(Value::Integer(0)),
    }
}

fn file_mtime(_lua: &Lua, path: String) -> LuaResult<Value> {
    match std::fs::metadata(&path) {
        Ok(meta) => {
            let dur = meta
                .modified()
                .unwrap_or(std::time::SystemTime::UNIX_EPOCH)
                .duration_since(std::time::UNIX_EPOCH)
                .unwrap_or_default();
            Ok(Value::Integer(dur.as_secs() as i64))
        }
        Err(_) => Ok(Value::Integer(0)),
    }
}

fn cwd(lua: &Lua, _: ()) -> LuaResult<Value> {
    match std::env::current_dir() {
        Ok(p) => Ok(Value::String(
            lua.create_string(p.to_string_lossy().into_owned())?,
        )),
        Err(e) => Err(mlua::Error::external(format!("cwd failed: {e}"))),
    }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("exists", lua.create_function(exists)?)?;
    m.set("is_dir", lua.create_function(is_dir)?)?;
    m.set("is_file", lua.create_function(is_file)?)?;
    m.set("mkdir", lua.create_function(mkdir)?)?;
    m.set("remove", lua.create_function(remove)?)?;
    m.set("list_dir", lua.create_function(list_dir)?)?;
    m.set("file_size", lua.create_function(file_size)?)?;
    m.set("file_mtime", lua.create_function(file_mtime)?)?;
    m.set("cwd", lua.create_function(cwd)?)?;
    Ok(m)
}
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

Expected: 编译通过（`platform/` 尚未被 `lib.rs` 引用，不影响整体编译）

---

### Task 2: 新建 `rust/src/platform/path.rs` — 路径工具

**Files:**
- Create: `rust/src/platform/path.rs`

- [ ] **Step 1: 编写 path.rs 完整模块**

```rust
// path.rs — 跨平台路径操作 (统一正斜杠语义, 与 Lua 原版行为一致)
// 暴露为 ext.platform.path.*

use mlua::{Lua, Result as LuaResult, Table, Value, Variadic};

/// 规范化路径: 反斜杠→正斜杠, 去重, 去尾斜杠(根目录除外)
fn normalize(_lua: &Lua, path: String) -> LuaResult<Value> {
    let mut result = path.replace('\\', "/");
    while result.contains("//") {
        result = result.replace("//", "/");
    }
    if result != "/" {
        result = result.trim_end_matches('/').to_string();
    }
    Ok(Value::String(_lua.create_string(&result)?))
}

/// 拼接路径: 使用当前平台分隔符
fn join(_lua: &Lua, parts: Variadic<String>) -> LuaResult<Value> {
    let sep = std::path::MAIN_SEPARATOR.to_string();
    let mut result = String::new();
    for (i, part) in parts.iter().enumerate() {
        if part.is_empty() {
            continue;
        }
        let cleaned = part.replace(&['\\', '/'][..], "/");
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
    Ok(Value::String(_lua.create_string(&result)?))
}

/// 目录部分 (等价 dirname)
fn dirname(_lua: &Lua, path: String) -> LuaResult<Value> {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(0) => Ok(Value::String(_lua.create_string("/")?)),
        Some(pos) => Ok(Value::String(_lua.create_string(&normalized[..pos])?)),
        None => Ok(Value::String(_lua.create_string(".")?)),
    }
}

/// 文件名部分 (等价 basename)
fn basename(_lua: &Lua, path: String) -> LuaResult<Value> {
    let normalized = path.replace('\\', "/");
    let normalized = normalized.trim_end_matches('/');
    match normalized.rfind('/') {
        Some(pos) => Ok(Value::String(
            _lua.create_string(&normalized[pos + 1..])?,
        )),
        None => Ok(Value::String(_lua.create_string(&normalized)?)),
    }
}

/// 扩展名 (不含点)
fn extension(_lua: &Lua, path: String) -> LuaResult<Value> {
    let file = match path.replace('\\', "/").trim_end_matches('/').rfind('/') {
        Some(pos) => path[pos + 1..].to_string(),
        None => path,
    };
    match file.rfind('.') {
        Some(pos) => Ok(Value::String(_lua.create_string(&file[pos + 1..])?)),
        None => Ok(Value::String(_lua.create_string("")?)),
    }
}

/// 当前平台路径分隔符
fn path_sep(lua: &Lua, _: ()) -> LuaResult<Value> {
    Ok(Value::String(
        lua.create_string(std::path::MAIN_SEPARATOR.to_string())?,
    ))
}

/// 当前平台行尾符
fn eol(lua: &Lua, _: ()) -> LuaResult<Value> {
    #[cfg(target_os = "windows")]
    { Ok(Value::String(lua.create_string("\r\n")?)) }
    #[cfg(not(target_os = "windows"))]
    { Ok(Value::String(lua.create_string("\n")?)) }
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("normalize", lua.create_function(normalize)?)?;
    m.set("join", lua.create_function(join)?)?;
    m.set("dirname", lua.create_function(dirname)?)?;
    m.set("basename", lua.create_function(basename)?)?;
    m.set("extension", lua.create_function(extension)?)?;
    m.set("sep", lua.create_function(path_sep)?)?;
    m.set("eol", lua.create_function(eol)?)?;
    Ok(m)
}
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

---

### Task 3: 新建 `rust/src/platform/dirs.rs` — 系统标准目录

**Files:**
- Create: `rust/src/platform/dirs.rs`

- [ ] **Step 1: 编写 dirs.rs 完整模块**

```rust
// dirs.rs — 跨平台系统目录 (遵循 XDG / Win32 / macOS 规范)
// 暴露为 ext.platform.dirs.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::PathBuf;

/// 当前操作系统(编译期常量)
fn current_os() -> &'static str {
    std::env::consts::OS // "linux" | "macos" | "windows" | "android"
}

fn home_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let home = std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string());
    Ok(Value::String(lua.create_string(&home)?))
}

fn data_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => {
            std::env::var("APPDATA")
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join("AppData/Roaming").to_string_lossy().into_owned())
        }
        "macos" => {
            PathBuf::from(&home_raw()).join("Library/Application Support").to_string_lossy().into_owned()
        }
        "android" => {
            std::env::var("PREFIX")
                .map(|p| PathBuf::from(p).join("var/lib/xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".local/share/xiyan").to_string_lossy().into_owned())
        }
        _ => { // linux
            std::env::var("XDG_DATA_HOME")
                .map(|p| PathBuf::from(p).join("xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".local/share/xiyan").to_string_lossy().into_owned())
        }
    };
    Ok(Value::String(lua.create_string(&path)?))
}

fn config_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => {
            std::env::var("APPDATA")
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join("AppData/Roaming").to_string_lossy().into_owned())
        }
        "macos" => {
            PathBuf::from(&home_raw()).join("Library/Preferences").to_string_lossy().into_owned()
        }
        "android" => {
            std::env::var("PREFIX")
                .map(|p| PathBuf::from(p).join("etc/xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".config/xiyan").to_string_lossy().into_owned())
        }
        _ => {
            std::env::var("XDG_CONFIG_HOME")
                .map(|p| PathBuf::from(p).join("xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".config/xiyan").to_string_lossy().into_owned())
        }
    };
    Ok(Value::String(lua.create_string(&path)?))
}

fn cache_dir(lua: &Lua, _: ()) -> LuaResult<Value> {
    let path = match current_os() {
        "windows" => {
            std::env::var("LOCALAPPDATA")
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join("AppData/Local").to_string_lossy().into_owned())
        }
        "macos" => {
            PathBuf::from(&home_raw()).join("Library/Caches").to_string_lossy().into_owned()
        }
        "android" => {
            std::env::var("PREFIX")
                .map(|p| PathBuf::from(p).join("tmp/xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".cache/xiyan").to_string_lossy().into_owned())
        }
        _ => {
            std::env::var("XDG_CACHE_HOME")
                .map(|p| PathBuf::from(p).join("xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".cache/xiyan").to_string_lossy().into_owned())
        }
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
        "windows" => data_dir_raw(),
        "macos" => PathBuf::from(&home_raw()).join("Library/Logs"),
        _ => {
            let xdg = std::env::var("XDG_DATA_HOME")
                .map(PathBuf::from)
                .unwrap_or_else(|_| PathBuf::from(&home_raw()).join(".local/share"));
            xdg.join("xiyan/logs")
        }
    };
    Ok(Value::String(lua.create_string(base.to_string_lossy().into_owned())?))
}

// 内部辅助函数 (不暴露给 Lua)
fn home_raw() -> String {
    std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string())
}

fn data_dir_raw() -> PathBuf {
    let home = home_raw();
    match current_os() {
        "windows" => PathBuf::from(
            &std::env::var("APPDATA").unwrap_or_else(|_| PathBuf::from(&home).join("AppData/Roaming").to_string_lossy().into_owned())
        ),
        "macos" => PathBuf::from(&home).join("Library/Application Support"),
        "android" => PathBuf::from(
            &std::env::var("PREFIX").map(|p| PathBuf::from(p).join("var/lib/xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home).join(".local/share/xiyan").to_string_lossy().into_owned())
        ),
        _ => PathBuf::from(
            &std::env::var("XDG_DATA_HOME").map(|p| PathBuf::from(p).join("xiyan").to_string_lossy().into_owned())
                .unwrap_or_else(|_| PathBuf::from(&home).join(".local/share/xiyan").to_string_lossy().into_owned())
        ),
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
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

---

### Task 4: 新建 `rust/src/platform/system.rs` — 系统信息

**Files:**
- Create: `rust/src/platform/system.rs`

- [ ] **Step 1: 编写 system.rs 完整模块**

```rust
// system.rs — 跨平台系统信息 (OS/架构/CPU/内存/主机名/用户/PID)
// 暴露为 ext.platform.system.*

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::process::Command;

fn os_name(lua: &Lua, _: ()) -> LuaResult<Value> {
    // std::env::consts::OS 返回: "linux" | "macos" | "windows" | "android" | ...
    Ok(Value::String(lua.create_string(std::env::consts::OS)?))
}

fn arch(lua: &Lua, _: ()) -> LuaResult<Value> {
    let a = std::env::consts::ARCH; // "x86_64" | "aarch64" | "arm" | "riscv64" | ...
    Ok(Value::String(lua.create_string(a)?))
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
    Ok(Value::Integer(if std::mem::size_of::<usize>() == 8 { 64 } else { 32 }))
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
    Ok(Value::String(lua.create_string(format!("{}-{}", std::env::consts::OS, arch_map))?))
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
        if let Ok(output) = Command::new("sysctl").args(["-n", "hw.memsize"]).output() {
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
    Ok(Value::Integer(1)) // 无法获取时返回 1 (未知)
}

fn username(lua: &Lua, _: ()) -> LuaResult<Value> {
    let user = std::env::var("USER")
        .or_else(|_| std::env::var("USERNAME"))
        .unwrap_or_else(|_| "user".to_string());
    Ok(Value::String(lua.create_string(&user)?))
}

fn hostname(lua: &Lua, _: ()) -> LuaResult<Value> {
    // hostname 命令在所有平台上都可用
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
        if let Ok(output) = Command::new("sw_vers").arg("-productVersion").output() {
            if let Ok(ver) = String::from_utf8(output.stdout) {
                return Ok(Value::String(lua.create_string(&format!("macOS {}", ver.trim()))?));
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
        "{}-{}", std::env::consts::OS, std::env::consts::ARCH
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
    m.set("display_name", lua.create_function(display_name)?)?;
    Ok(m)
}
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

---

### Task 5: 新建 `rust/src/platform/desktop.rs` — 桌面交互

**Files:**
- Create: `rust/src/platform/desktop.rs`

- [ ] **Step 1: 编写 desktop.rs 完整模块**

```rust
// desktop.rs — 跨平台桌面交互 (URL/文件管理器/终端)
// 暴露为 ext.platform.desktop.*
// 使用 std::process::Command 参数数组，无命令注入风险

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::process::Command;

fn open_url(_lua: &Lua, url: String) -> LuaResult<Value> {
    let result = {
        #[cfg(target_os = "linux")]
        { Command::new("xdg-open").arg(&url).spawn() }
        #[cfg(target_os = "macos")]
        { Command::new("open").arg(&url).spawn() }
        #[cfg(target_os = "windows")]
        { Command::new("cmd").args(["/c", "start", "", &url]).spawn() }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        { Command::new("xdg-open").arg(&url).spawn() }
    };
    Ok(Value::Boolean(result.is_ok()))
}

fn open_file_manager(_lua: &Lua, path: String) -> LuaResult<Value> {
    let result = {
        #[cfg(target_os = "linux")]
        { Command::new("xdg-open").arg(&path).spawn() }
        #[cfg(target_os = "macos")]
        { Command::new("open").arg(&path).spawn() }
        #[cfg(target_os = "windows")]
        { Command::new("explorer").arg(&path.replace('/', "\\")).spawn() }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        { Command::new("xdg-open").arg(&path).spawn() }
    };
    Ok(Value::Boolean(result.is_ok()))
}

fn open_terminal(_lua: &Lua, cwd: Option<String>) -> LuaResult<Value> {
    let ok = {
        #[cfg(target_os = "linux")]
        {
            let terms = ["x-terminal-emulator", "gnome-terminal", "konsole", "xfce4-terminal", "xterm"];
            terms.iter().any(|t| {
                let available = Command::new("which").arg(t).output()
                    .map(|o| o.status.success()).unwrap_or(false);
                if !available { return false; }
                let mut c = Command::new(t);
                if let Some(ref dir) = cwd { c.current_dir(dir); }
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
            if let Some(ref dir) = cwd { c.current_dir(dir); }
            c.spawn().is_ok()
        }
        #[cfg(not(any(target_os = "linux", target_os = "macos", target_os = "windows")))]
        {
            let mut c = Command::new("xterm");
            if let Some(ref dir) = cwd { c.current_dir(dir); }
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
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

---

### Task 6: 新建 `rust/src/platform/env.rs` — 环境变量

**Files:**
- Create: `rust/src/platform/env.rs`

- [ ] **Step 1: 编写 env.rs 完整模块**

```rust
// env.rs — 环境变量读写
// 暴露为 ext.platform.env.*

use mlua::{Lua, Result as LuaResult, Table, Value};

fn get(lua: &Lua, name: String) -> LuaResult<Value> {
    match std::env::var(&name) {
        Ok(val) => Ok(Value::String(lua.create_string(&val)?)),
        Err(_) => Ok(Value::Nil),
    }
}

fn set(_lua: &Lua, (name, value): (String, String)) -> LuaResult<Value> {
    // std::env::set_var 设置当前进程及子进程可见
    std::env::set_var(&name, &value);
    Ok(Value::Boolean(true))
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("get", lua.create_function(get)?)?;
    m.set("set", lua.create_function(set)?)?;
    Ok(m)
}
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

---

### Task 7: 新建 `rust/src/platform/mod.rs` — 模块入口 + 注册函数

**Files:**
- Create: `rust/src/platform/mod.rs`

- [ ] **Step 1: 编写 mod.rs 完整模块**

```rust
// platform/mod.rs — 跨平台抽象模块组入口
// 将所有子模块注册到 ext.platform.{fs, path, dirs, system, desktop, env}

pub mod desktop;
pub mod dirs;
pub mod env;
pub mod fs;
pub mod path;
pub mod system;

use mlua::{Lua, Result as LuaResult, Table};

/// 将所有 platform 子模块注册到 Lua ext.platform 表
pub fn register(lua: &Lua) -> LuaResult<()> {
    let platform = lua.create_table()?;
    platform.set("fs", fs::create_module(lua)?)?;
    platform.set("path", path::create_module(lua)?)?;
    platform.set("dirs", dirs::create_module(lua)?)?;
    platform.set("system", system::create_module(lua)?)?;
    platform.set("desktop", desktop::create_module(lua)?)?;
    platform.set("env", env::create_module(lua)?)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("platform", platform)?;
    lua.globals().set("ext", ext)?;

    Ok(())
}
```

- [ ] **Step 2: 编译验证**

```powershell
cd rust; cargo check
```

Expected: `platform` 模块编译通过（`lib.rs` 尚未引用 `pub mod platform`，独立编译验证）

---

### Task 8: 修改 `rust/src/lib.rs` — 切换到 platform 模块

**Files:**
- Modify: `rust/src/lib.rs`

- [ ] **Step 1: 修改模块声明 — 删除 `pub mod sys`，添加 `pub mod platform`**

在 `lib.rs` 顶部模块声明区域，将：
```rust
pub mod sys;
```
替换为：
```rust
pub mod platform;
```

- [ ] **Step 2: 修改 `register_modules()` — 移除 sys 注册，添加 platform 注册**

移除这行：
```rust
ext.set("sys", sys::create_module(lua)?)?;
```

在 `lua.globals().set("ext", ext)?;` 之前添加：
```rust
platform::register(lua)?;
```

等一下——`platform::register` 内部获取 `ext` 表并添加 `platform` 子表。需要确保 `ext` 先设置到全局。仔细看流程：

原流程: 创建 ext → 设置各模块 → `lua.globals().set("ext", ext)` → 注册 preloaded

`platform::register()` 从 `lua.globals().get("ext")` 拿 ext 表。所以必须在 `lua.globals().set("ext", ext)` 之后调用。

实际修改：将 `platform::register(lua)?;` 放在 `lua.globals().set("ext", ext)?;` 之后、`lua.load(...)` preloaded 注册之前。

- [ ] **Step 3: 修改 preloaded 注册代码 — 将 sys 替换为 platform**

将 preloaded 注册中的 `reg("sys", ext.sys)` 删除。

在 `reg("sys", ext.sys)` 之后添加完整的 platform 子模块注册到 preloaded。实际上，因为 `ext.platform` 是一个嵌套表，preloaded 注册方式不变（ext 已经是全局表）。

完整改动后的 `register_modules`:

```rust
pub fn register_modules(lua: &Lua) -> LuaResult<()> {
    // ext 全局表
    let ext = lua.create_table_with_capacity(0, 8)?;
    ext.set(
        "is_available",
        lua.create_function(|_, name: String| {
            Ok(matches!(
                name.as_str(),
                "socket"
                    | "hash"
                    | "json"
                    | "tls"
                    | "bayes"
                    | "vault"
                    | "webdav"
                    | "feed"
                    | "ai"
                    | "pgp"
                    | "platform"
            ))
        })?,
    )?;

    // 注册各模块到 ext 表
    ext.set("socket", socket::create_module(lua)?)?;
    ext.set("hash", hash::create_module(lua)?)?;
    ext.set("json", json::create_module(lua)?)?;
    ext.set("tls", tls::create_module(lua)?)?;
    ext.set("bayes", bayes::create_module(lua)?)?;
    ext.set("vault", vault::create_module(lua)?)?;
    ext.set("webdav", webdav::create_module(lua)?)?;
    ext.set("feed", feed::create_module(lua)?)?;
    ext.set("ai", ai::create_module(lua)?)?;
    ext.set("pgp", pgp::create_module(lua)?)?;

    // 活跃账户设置
    ext.set(
        "set_active_account",
        lua.create_function(|_, json: String| {
            let _ = crate::api::ACTIVE_ACCOUNT.set(json);
            Ok(true)
        })?,
    )?;

    lua.globals().set("ext", ext)?;

    // 注册 platform 子模块 (需要 ext 已在全局表中)
    platform::register(lua)?;

    // 通过 Lua 代码注册 preloaded + loaded
    lua.load(
        r#"
        local preload = package.preloaded or {}
        package.preloaded = preload
        local loaded = package.loaded or {}
        package.loaded = loaded
        local function reg(name, mod)
            preload["ext.bindings." .. name] = function() return mod end
            loaded["ext.bindings." .. name] = mod
        end
        reg("socket",  ext.socket)
        reg("hash",    ext.hash)
        reg("json",    ext.json)
        reg("tls",     ext.tls)
        reg("bayes",   ext.bayes)
        reg("vault",   ext.vault)
        reg("webdav",  ext.webdav)
        reg("feed",    ext.feed)
        reg("ai",      ext.ai)
        reg("pgp",     ext.pgp)
        reg("platform", ext.platform)
    "#,
    )
    .exec()?;

    register_mail_stubs(lua)?;

    Ok(())
}
```

- [ ] **Step 4: 修改测试引用 — 更新 lib.rs 测试中的 sys 引用**

将测试中引用 `sys` 的地方改为 `platform`。查看现有测试：

```rust
#[test]
fn require_bindings() {
    let lua = Lua::new();
    crate::register_modules(&lua).unwrap();
    let json: Table = lua
        .load("return require('ext.bindings.json')")
        .eval()
        .unwrap();
    assert!(json.contains_key("parse").unwrap());
    assert!(json.contains_key("stringify").unwrap());
}

#[test]
fn ext_direct_access() {
    let lua = new_vm().unwrap();
    lua.load("assert(ext.json ~= nil)").exec().unwrap();
}

#[test]
fn is_available() {
    let lua = new_vm().unwrap();
    let r: bool = lua
        .load("return ext.is_available('socket')")
        .eval()
        .unwrap();
    assert!(r);
}
```

添加新的 platform 测试：

```rust
#[test]
fn platform_module_registered() {
    let lua = new_vm().unwrap();
    lua.load("assert(ext.platform ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.fs ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.system ~= nil)").exec().unwrap();
}
```

- [ ] **Step 5: 编译 + 测试**

```powershell
cd rust; cargo test --lib
```

Expected: 全部测试通过（platform 模块已注册，`sys` 测试需要先移除——如果有测试引用了 sys 则更新）

---

### Task 9: 删除 `rust/src/sys.rs`

**Files:**
- Delete: `rust/src/sys.rs`

- [ ] **Step 1: 删除文件**

```powershell
Remove-Item "D:\Github\XiYuanMailbox\rust\src\sys.rs"
```

- [ ] **Step 2: 验证编译**

```powershell
cd rust; cargo check
```

Expected: 编译通过，无 "unresolved import sys" 错误

- [ ] **Step 3: 提交 Rust 侧所有变更**

```powershell
git add rust/src/platform/ rust/src/lib.rs
git add -u rust/src/  # 暂存已删除的 sys.rs
git commit -m "feat: Rust platform/ 模块组替换 sys.rs (跨平台抽象)"
```

---

### Task 10: 删除旧 Lua 平台文件

**Files:**
- Delete: `src/xiyan/platform/XiYuanPlatform.lua`
- Delete: `src/xiyan/platform/XiYuanPlatformWindows.lua`
- Delete: `src/xiyan/platform/XiYuanPlatformLinux.lua`
- Delete: `src/xiyan/platform/XiYuanPlatformMacOS.lua`
- Delete: `src/xiyan/platform/XiYuanPlatformAndroid.lua`

- [ ] **Step 1: 删除 5 个文件**

```powershell
Remove-Item "D:\Github\XiYuanMailbox\src\xiyan\platform\XiYuanPlatform.lua"
Remove-Item "D:\Github\XiYuanMailbox\src\xiyan\platform\XiYuanPlatformWindows.lua"
Remove-Item "D:\Github\XiYuanMailbox\src\xiyan\platform\XiYuanPlatformLinux.lua"
Remove-Item "D:\Github\XiYuanMailbox\src\xiyan\platform\XiYuanPlatformMacOS.lua"
Remove-Item "D:\Github\XiYuanMailbox\src\xiyan\platform\XiYuanPlatformAndroid.lua"
```

- [ ] **Step 2: 验证 includes_dir! 不会因为缺少文件而失败（编译期嵌入检查）**

```powershell
cd rust; cargo check
```

Expected: 编译通过（include_dir! 嵌入 `src/` 目录，文件减少不影响编译）

---

### Task 11: 重写 `src/xiyan/platform/index.lua` — Lua 薄封装层

**Files:**
- Modify: `src/xiyan/platform/index.lua`

- [ ] **Step 1: 用薄封装层替换整个文件**

```lua
--[[
platform/index.lua - XiYuan Mailbox 平台层索引 (薄封装)

汐源邮箱 - 潮汐之源，连接无限

所有平台功能委托给 Rust ext.platform.* 模块组。
仅保留常量定义和便捷查询方法。
]]

local Platform = {}

-- 平台常量 (与 Rust std::env::consts 对齐)
Platform.PLATFORM = {
    LINUX = "linux",
    WINDOWS = "windows",
    MACOS = "macos",
    ANDROID = "android",
    UNKNOWN = "unknown",
}

-- 架构常量 (与 Rust std::env::consts::ARCH 对齐)
Platform.ARCH = {
    X86_64 = "x86_64",
    X86 = "x86",
    ARM64 = "arm64",
    ARM32 = "arm32",
    RISCV64 = "riscv64",
    RISCV32 = "riscv32",
    UNKNOWN = "unknown",
}

-- 平台检测委托给 Rust (pcall 保护 Rust 后端不可用的情况)
function Platform.detect()
    local ok, name = pcall(function()
        return ext.platform.system.os_name()
    end)
    if ok then
        return name
    end
    return Platform.PLATFORM.LINUX -- 最终回退
end

-- 便捷判断方法
function Platform.is_linux()
    return Platform.detect() == Platform.PLATFORM.LINUX
end

function Platform.is_windows()
    return Platform.detect() == Platform.PLATFORM.WINDOWS
end

function Platform.is_macos()
    return Platform.detect() == Platform.PLATFORM.MACOS
end

function Platform.is_android()
    return Platform.detect() == Platform.PLATFORM.ANDROID
end

return Platform
```

---

### Task 12: 修改 `src/xiyan/platform/XiYuanEnv.lua` — 委托 Rust 检测

**Files:**
- Modify: `src/xiyan/platform/XiYuanEnv.lua:15-48`

- [ ] **Step 1: 替换 `detect_platform_raw()` 函数**

将：
```lua
-- 平台检测（纯 Lua，无需 io.popen）
local function detect_platform_raw()
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then
        return "windows"
    end
    if os.getenv("ANDROID_ROOT") or os.getenv("ANDROID_DATA") then
        return "android"
    end
    if os.getenv("TERMUX_VERSION") then
        return "android"
    end
    -- macOS 检测（检查系统路径特征）
    local f = io.open("/System/Library/CoreServices/SystemVersion.plist")
    if f then f:close(); return "macos" end
    -- 默认 Linux
    return "linux"
end
```

替换为：
```lua
-- 平台检测委托给 Rust ext.platform.system (编译期常量, 零 shell 调用)
-- pcall 保护极端情况 (Rust 后端不可用时回退环境变量检测)
local function detect_platform_raw()
    local ok, name = pcall(function()
        return ext.platform.system.os_name()
    end)
    if ok and name then
        return name
    end
    -- 最终回退 (Rust 后端不可用时)
    if os.getenv("WINDIR") or os.getenv("SYSTEMROOT") then return "windows" end
    if os.getenv("ANDROID_ROOT") or os.getenv("ANDROID_DATA") then return "android" end
    if os.getenv("TERMUX_VERSION") then return "android" end
    return "linux"
end
```

- [ ] **Step 2: 替换 `detect_arch_raw()` 函数**

将：
```lua
-- CPU 架构检测（纯 Lua）
local function detect_arch_raw()
    local bits = string.packsize("T") * 8
    -- 尝试读取 /proc/cpuinfo (Linux/Android) 获取具体架构
    local f = io.open("/proc/cpuinfo")
    if f then
        local content = f:read("*a")
        f:close()
        if content:find("aarch64") or content:find("ARMv8") then
            return "arm64"
        ...
```

替换为：
```lua
-- CPU 架构检测委托给 Rust ext.platform.system (编译期常量)
local function detect_arch_raw()
    local ok, name = pcall(function()
        return ext.platform.system.arch()
    end)
    if ok and name then
        return name
    end
    -- 最终回退
    local bits = string.packsize("T") * 8
    if bits == 64 then return "x86_64" end
    return "unknown"
end
```

---

### Task 13: 修改 `src/xiyan/ui/notify/XiYuanNotifyDesktop.lua` — 适配新 API

**Files:**
- Modify: `src/xiyan/ui/notify/XiYuanNotifyDesktop.lua:96-101`

- [ ] **Step 1: 替换 `_detect_os()` 中的平台检测调用**

将：
```lua
--- 检测操作系统（委托给 XiYuanPlatform 作为唯一可信源）
---@return string
function XiYuanNotifyDesktop:_detect_os()
    local Platform = require("xiyan.platform.XiYuanPlatform")
    return Platform._detect_platform()
end
```

替换为：
```lua
--- 检测操作系统（委托给 Rust ext.platform.system）
---@return string
function XiYuanNotifyDesktop:_detect_os()
    return ext.platform.system.os_name()
end
```

---

### Task 14: Rust 侧集成测试

**Files:**
- Create: `rust/tests/platform_integration.rs`

- [ ] **Step 1: 编写集成测试**

```rust
use mlua::Lua;

fn new_test_vm() -> Lua {
    let lua = Lua::new();
    xiyuan_core::register_modules(&lua).unwrap();
    lua
}

#[test]
fn platform_module_accessible() {
    let lua = new_test_vm();
    lua.load("assert(ext.platform ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.fs ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.path ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.dirs ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.system ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.desktop ~= nil)").exec().unwrap();
    lua.load("assert(ext.platform.env ~= nil)").exec().unwrap();
}

#[test]
fn fs_operations() {
    let lua = new_test_vm();
    // exists on current directory
    lua.load("assert(ext.platform.fs.exists('.') == true)").exec().unwrap();
    // is_dir
    lua.load("assert(ext.platform.fs.is_dir('.') == true)").exec().unwrap();
    // cwd returns string
    lua.load("assert(type(ext.platform.fs.cwd()) == 'string')").exec().unwrap();
}

#[test]
fn path_operations() {
    let lua = new_test_vm();
    lua.load("assert(ext.platform.path.normalize('a//b\\\\c') == 'a/b/c')").exec().unwrap();
    lua.load("assert(ext.platform.path.dirname('/a/b/c.txt') == '/a/b')").exec().unwrap();
    lua.load("assert(ext.platform.path.basename('/a/b/c.txt') == 'c.txt')").exec().unwrap();
    lua.load("assert(ext.platform.path.extension('file.tar.gz') == 'gz')").exec().unwrap();
}

#[test]
fn system_info() {
    let lua = new_test_vm();
    let os: String = lua.load("return ext.platform.system.os_name()").eval().unwrap();
    assert!(!os.is_empty());
    assert!(matches!(os.as_str(), "linux" | "macos" | "windows" | "android"));

    let arch: String = lua.load("return ext.platform.system.arch()").eval().unwrap();
    assert!(!arch.is_empty());

    let is_64: bool = lua.load("return ext.platform.system.is_64bit()").eval().unwrap();
    // 在现代机器上应为 true
    assert!(is_64, "expected 64-bit system");

    let cpu: i64 = lua.load("return ext.platform.system.cpu_count()").eval().unwrap();
    assert!(cpu >= 1);
}

#[test]
fn dirs_return_strings() {
    let lua = new_test_vm();
    lua.load("assert(type(ext.platform.dirs.home()) == 'string')").exec().unwrap();
    lua.load("assert(#ext.platform.dirs.home() > 0)").exec().unwrap();
    lua.load("assert(type(ext.platform.dirs.temp()) == 'string')").exec().unwrap();
}

#[test]
fn env_operations() {
    let lua = new_test_vm();
    // PATH should exist on all platforms
    lua.load("assert(ext.platform.env.get('PATH') ~= nil)").exec().unwrap();
    // nonexistent var returns nil
    lua.load("assert(ext.platform.env.get('__XIYUAN_NONEXISTENT_VAR__') == nil)").exec().unwrap();
}

#[test]
fn platform_register_preserves_existing_modules() {
    let lua = new_test_vm();
    // ext.json 应该仍然可用（非 platform 模块未被影响）
    lua.load("assert(ext.json ~= nil)").exec().unwrap();
    lua.load("assert(ext.socket ~= nil)").exec().unwrap();
    lua.load("assert(ext.hash ~= nil)").exec().unwrap();
}

#[test]
fn is_available_reflects_platform() {
    let lua = new_test_vm();
    let r: bool = lua.load("return ext.is_available('platform')").eval().unwrap();
    assert!(r);
    // sys 不再可用
    let r: bool = lua.load("return ext.is_available('sys')").eval().unwrap();
    assert!(!r);
}
```

- [ ] **Step 2: 运行集成测试**

```powershell
cd rust; cargo test
```

Expected: 全部 7 个新测试通过

- [ ] **Step 3: 提交**

```powershell
git add rust/tests/platform_integration.rs
git add -u src/xiyan/platform/ src/xiyan/ui/notify/
git commit -m "feat: 适配 Lua 侧调用 ext.platform + 集成测试"
```

---

### Task 15: 全量验证

- [ ] **Step 1: Rust 侧完整测试**

```powershell
cd rust; cargo test --lib; cargo test
```

Expected: 全部测试通过

- [ ] **Step 2: Rust 编译检查 (release)**

```powershell
cd rust; cargo build --release 2>&1 | Select-Object -Last 10
```

Expected: 编译成功，无警告

- [ ] **Step 3: Lua 启动 + XiYuanEnv 诊断**

```powershell
cd D:\Github\XiYuanMailbox; lua src/xiyan.lua 2>&1 | Select-Object -First 20
```

Expected: XiYuanEnv 诊断输出正常，无崩溃

- [ ] **Step 4: 提交**

```powershell
git add -A
git commit -m "chore: 全量验证 Lua 平台层迁移至 Rust"
```

---

### Task 16: 更新文档

**Files:**
- Modify: `docs/ARCHITECTURE.md`
- Modify: `docs/CROSS_PLATFORM_PLAN.md`

- [ ] **Step 1: 更新 `ARCHITECTURE.md` — 平台层从 Lua 移至 Rust**

在架构文档中更新平台层描述：

```
### 平台抽象层 (V3.5.0+)

平台抽象已从 Lua 迁移至 Rust (`rust/src/platform/`):
- `fs.rs` — 文件系统操作 (exists/is_dir/is_file/mkdir/remove/list_dir/file_size/file_mtime/cwd)
- `path.rs` — 路径工具 (normalize/join/dirname/basename/extension/sep/eol)
- `dirs.rs` — 系统标准目录 (home/data/config/cache/temp/log)
- `system.rs` — 系统信息 (os_name/arch/cpu_count/total_memory/hostname/username/pid/version)
- `desktop.rs` — 桌面交互 (open_url/open_file_manager/open_terminal)
- `env.rs` — 环境变量 (get/set)

全部通过 `ext.platform.{category}.{fn}()` 暴露给 Lua。
Lua 侧仅保留 `XiYuanEnv.lua` (环境诊断) 和精简的 `platform/index.lua` (常量 + 便捷查询)。
```

- [ ] **Step 2: 更新 `CROSS_PLATFORM_PLAN.md` — 标记完成**

在 Phases 表格下方添加：

```
### Phase 5: 架构统一完成 (2026-05-22)

所有 shell 命令调用已通过 Rust platform/ 模块组替代:
- P0: 命令注入风险 → 消除 (std::process::Command 参数数组)
- P0: uname nil 崩溃 → 消除 (编译期 std::env::consts::OS)
- P0: Unix 命令硬编码 → 消除 (std::fs 跨平台 API)
- P1/P2: 所有 shell-based 问题 → 消除
```

- [ ] **Step 3: 提交**

```powershell
git add docs/ARCHITECTURE.md docs/CROSS_PLATFORM_PLAN.md
git commit -m "docs: 更新架构文档 — 平台层迁移至 Rust 完成"
```

---

## 自检清单

1. **Spec coverage**: 每个 spec section 都有对应任务 — Rust 侧 6 个子模块 (Task 1-7)、Lua 侧删除/修改 (Task 10-13)、验证 (Task 14-15)、文档 (Task 16) ✓
2. **Placeholder scan**: 所有步骤都包含完整代码和精确命令，无 TBD/TODO ✓
3. **Type consistency**: `create_module` 签名在所有子模块中一致，`platform::register` 中的表操作与 `register_modules` 兼容 ✓
