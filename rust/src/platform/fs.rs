// fs.rs — 跨平台文件系统操作 (Rust stdlib, 零 shell 命令)
// 纯 Rust 文件系统操作。

use std::path::Path;

// ═══════════════════════════════════════
// 纯 Rust API
// ═══════════════════════════════════════

pub fn fs_exists(path: &str) -> bool {
    Path::new(path).exists()
}

pub fn fs_is_dir(path: &str) -> bool {
    Path::new(path).is_dir()
}

pub fn fs_is_file(path: &str) -> bool {
    Path::new(path).is_file()
}

pub fn fs_mkdir(path: &str) -> Result<(), String> {
    std::fs::create_dir_all(path).map_err(|e| format!("mkdir failed: {e}"))
}

/// 创建目录并设置安全权限（Unix: 0700，仅属主可读写执行）
///
/// 零信任：敏感数据目录（data/、config/、logs/）应限制访问权限。
/// Windows 上无效果（ACL 需要额外处理）。
pub fn secure_mkdir(path: &Path) -> std::io::Result<()> {
    std::fs::create_dir_all(path)?;
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        std::fs::set_permissions(path, std::fs::Permissions::from_mode(0o700))?;
    }
    Ok(())
}

pub fn fs_remove(path: &str) -> Result<(), String> {
    let p = Path::new(path);
    if p.is_dir() {
        std::fs::remove_dir_all(p)
    } else {
        std::fs::remove_file(p)
    }
    .map_err(|e| format!("remove failed: {e}"))
}

pub fn fs_list_dir(path: &str) -> Result<Vec<String>, String> {
    let dir = std::fs::read_dir(path).map_err(|e| format!("read_dir failed: {e}"))?;
    Ok(dir
        .flatten()
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .collect())
}

pub fn fs_file_size(path: &str) -> i64 {
    std::fs::metadata(path).map(|m| m.len() as i64).unwrap_or(0)
}

pub fn fs_file_mtime(path: &str) -> i64 {
    std::fs::metadata(path)
        .and_then(|m| m.modified())
        .map(|t| {
            t.duration_since(std::time::UNIX_EPOCH)
                .unwrap_or_default()
                .as_secs() as i64
        })
        .unwrap_or(0)
}

pub fn fs_cwd() -> Result<String, String> {
    std::env::current_dir()
        .map(|p| p.to_string_lossy().into_owned())
        .map_err(|e| format!("cwd failed: {e}"))
}
