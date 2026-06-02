// dirs.rs — 跨平台系统目录 (遵循 XDG / Win32 / macOS 规范)
// 纯 Rust 系统目录。

use std::path::PathBuf;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

fn home_raw() -> String {
    std::env::var("HOME")
        .or_else(|_| std::env::var("USERPROFILE"))
        .unwrap_or_else(|_| ".".to_string())
}

pub fn home_dir() -> String {
    home_raw()
}

pub fn data_dir() -> String {
    match std::env::consts::OS {
        "windows" => std::env::var("APPDATA").unwrap_or_else(|_| {
            PathBuf::from(home_raw())
                .join("AppData/Roaming")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
                    .join(".local/share/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    }
}

pub fn config_dir() -> String {
    match std::env::consts::OS {
        "windows" => std::env::var("APPDATA").unwrap_or_else(|_| {
            PathBuf::from(home_raw())
                .join("AppData/Roaming")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
                    .join(".config/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    }
}

pub fn cache_dir() -> String {
    match std::env::consts::OS {
        "windows" => std::env::var("LOCALAPPDATA").unwrap_or_else(|_| {
            PathBuf::from(home_raw())
                .join("AppData/Local")
                .to_string_lossy()
                .into_owned()
        }),
        "macos" => PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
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
                PathBuf::from(home_raw())
                    .join(".cache/xiyan")
                    .to_string_lossy()
                    .into_owned()
            }),
    }
}

pub fn temp_dir() -> String {
    std::env::temp_dir().to_string_lossy().into_owned()
}

pub fn log_dir() -> String {
    let base = match std::env::consts::OS {
        "windows" => PathBuf::from(data_dir()),
        "macos" => PathBuf::from(home_raw()).join("Library/Logs"),
        _ => {
            let xdg = std::env::var("XDG_DATA_HOME")
                .map(PathBuf::from)
                .unwrap_or_else(|_| PathBuf::from(home_raw()).join(".local/share"));
            xdg.join("xiyan/logs")
        }
    };
    base.to_string_lossy().into_owned()
}
