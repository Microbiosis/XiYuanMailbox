// system.rs — 跨平台系统信息 (OS/架构/CPU/内存/主机名/用户/PID)
// 纯 Rust 系统信息。

use std::process::Command;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn os_name() -> &'static str {
    std::env::consts::OS
}
pub fn arch() -> &'static str {
    std::env::consts::ARCH
}
pub fn is_64bit() -> bool {
    std::mem::size_of::<usize>() == 8
}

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
    if std::mem::size_of::<usize>() == 8 {
        64
    } else {
        32
    }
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
    std::thread::available_parallelism()
        .map(|p| p.get() as i64)
        .unwrap_or(1)
}

pub fn total_memory() -> i64 {
    #[cfg(target_os = "linux")]
    {
        if let Ok(content) = std::fs::read_to_string("/proc/meminfo") {
            for line in content.lines() {
                if line.starts_with("MemTotal:") {
                    if let Some(kb) = line
                        .split_whitespace()
                        .nth(1)
                        .and_then(|s| s.parse::<u64>().ok())
                    {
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
                    && let Ok(kb) = val.trim().parse::<i64>()
                {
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

pub fn pid() -> i64 {
    std::process::id() as i64
}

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
