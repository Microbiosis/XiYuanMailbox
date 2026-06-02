// maildir/mod.rs — Maildir/Maildir++ 邮件存储
// 纯 Rust 辅助函数和常量。

use std::fs;
use std::path::{Path, PathBuf};

/// Maildir 标准子目录
pub const SUBDIRS: [&str; 3] = ["new", "cur", "tmp"];

/// 获取 mail 文件名中的标志位（从 cur/ 目录文件名）
pub fn parse_flags_from_name(name: &str) -> (Vec<String>, bool) {
    let flags = Vec::new();
    let _unread = true;
    if let Some(info_part) = name.rsplit(":2,").next() {
        let flag_chars: Vec<String> = info_part
            .chars()
            .filter(|c| c.is_ascii_uppercase())
            .map(|c| c.to_string())
            .collect();
        return (flag_chars, false);
    }
    // 在 new/ 目录中的邮件是未读的
    if name.contains("/new/") {
        return (flags, true);
    }
    (flags, true)
}

/// 邮件关键信息（从 Maildir 文件名解析）
pub struct MailKey {
    pub unique: String,
    pub delivery_time: i64,
    pub hostname: String,
    pub _info: String, // 标志 + 其他后缀信息
}

pub fn parse_key(name: &str) -> Option<MailKey> {
    let basename = Path::new(name).file_name()?.to_string_lossy();
    let name_part = basename.split(":2,").next()?;
    let parts: Vec<&str> = name_part.rsplitn(3, '.').collect();
    if parts.len() < 2 {
        return None;
    }
    let unique = parts.last()?.to_string();
    let delivery_time: i64 = if parts.len() >= 2 {
        parts[parts.len() - 2].parse().unwrap_or(0)
    } else {
        0
    };
    let hostname = if parts.len() >= 3 {
        parts[0].to_string()
    } else {
        "localhost".to_string()
    };
    let info = basename.split(":2,").nth(1).unwrap_or("").to_string();
    Some(MailKey {
        unique,
        delivery_time,
        hostname,
        _info: info,
    })
}

/// 文件夹名转路径（Maildir++ 约定：INBOX → . 的上级，子文件夹 → .folder）
pub fn folder_to_path(root: &Path, folder: &str) -> PathBuf {
    if folder == "INBOX" {
        root.to_path_buf()
    } else {
        root.join(format!(".{}", folder))
    }
}

/// 列出 Maildir 中的邮件（纯 Rust）
pub fn list_mails(
    root: &str,
    folder: Option<&str>,
    limit: Option<u32>,
    offset: Option<u32>,
) -> Result<Vec<MailInfo>, String> {
    let folder = folder.unwrap_or("INBOX");
    let root_path = Path::new(root);
    let folder_path = folder_to_path(root_path, folder);

    let mut mails = Vec::new();
    let limit = limit.unwrap_or(50) as usize;
    let offset = offset.unwrap_or(0) as usize;
    let mut skipped = 0usize;
    let mut collected = 0usize;

    for sub in &["cur", "new"] {
        let sub_path = folder_path.join(sub);
        if !sub_path.exists() {
            continue;
        }
        let dir = match fs::read_dir(&sub_path) {
            Ok(d) => d,
            Err(_) => continue,
        };
        for entry in dir.flatten() {
            let path = entry.path();
            if !path.is_file() {
                continue;
            }
            if skipped < offset {
                skipped += 1;
                continue;
            }
            if collected >= limit {
                break;
            }
            let name = path
                .file_name()
                .unwrap_or_default()
                .to_string_lossy()
                .to_string();
            if let Some(key) = parse_key(&name) {
                let (flags, unread) = parse_flags_from_name(&name);
                mails.push(MailInfo {
                    id: key.unique,
                    delivery_time: key.delivery_time,
                    hostname: key.hostname,
                    folder: folder.to_string(),
                    flags,
                    unread,
                    path: path.to_string_lossy().into_owned(),
                });
                collected += 1;
            }
        }
        if collected >= limit {
            break;
        }
    }

    Ok(mails)
}

/// 邮件信息结构
pub struct MailInfo {
    pub id: String,
    pub delivery_time: i64,
    pub hostname: String,
    pub folder: String,
    pub flags: Vec<String>,
    pub unread: bool,
    pub path: String,
}

/// 读取单个邮件内容（纯 Rust）
pub fn read_mail(mail_path: &str) -> Result<String, String> {
    fs::read_to_string(mail_path).map_err(|e| format!("cannot read {mail_path}: {e}"))
}

/// 写入新邮件到 Maildir（纯 Rust）
pub fn write_mail(root: &str, folder: Option<&str>, content: &str) -> Result<String, String> {
    let folder = folder.unwrap_or("INBOX");
    let root_path = Path::new(root);
    let folder_path = folder_to_path(root_path, folder);
    let tmp_path = folder_path.join("tmp");
    let new_path = folder_path.join("new");

    for dir in &[&tmp_path, &new_path, &folder_path.join("cur")] {
        fs::create_dir_all(dir).map_err(|e| format!("mkdir failed: {e}"))?;
    }

    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    let hostname = std::env::var("HOSTNAME")
        .or_else(|_| std::env::var("COMPUTERNAME"))
        .unwrap_or_else(|_| "localhost".to_string());
    let unique = format!("{}.{}.{}", now.as_secs(), std::process::id(), hostname);

    let tmp_file = tmp_path.join(&unique);
    fs::write(&tmp_file, content).map_err(|e| format!("write failed: {e}"))?;

    let final_path = new_path.join(&unique);
    fs::rename(&tmp_file, &final_path).map_err(|e| format!("move failed: {e}"))?;

    Ok(final_path.to_string_lossy().into_owned())
}

/// 删除邮件（纯 Rust）
pub fn delete_mail(path: &str) -> Result<(), String> {
    fs::remove_file(path).map_err(|e| format!("remove failed: {e}"))
}

/// 获取未读邮件数量（纯 Rust）
pub fn unread_count(root: &str, folder: Option<&str>) -> Result<usize, String> {
    let folder = folder.unwrap_or("INBOX");
    let root_path = Path::new(root);
    let folder_path = folder_to_path(root_path, folder);
    let new_path = folder_path.join("new");

    let count = if new_path.exists() {
        fs::read_dir(&new_path)
            .map(|d| {
                d.filter(|e| e.as_ref().is_ok_and(|e| e.path().is_file()))
                    .count()
            })
            .unwrap_or(0)
    } else {
        0
    };
    Ok(count)
}

/// 列出所有文件夹（纯 Rust）
pub fn list_folders(root: &str) -> Result<Vec<String>, String> {
    let root_path = Path::new(root);
    let mut folders = vec!["INBOX".to_string()];

    if let Ok(dir) = fs::read_dir(root_path) {
        for entry in dir.flatten() {
            let name = entry.file_name().to_string_lossy().to_string();
            if name.starts_with('.') && name.len() > 1 && entry.path().is_dir() {
                folders.push(name[1..].to_string());
            }
        }
    }
    Ok(folders)
}

/// 创建 Maildir 结构（纯 Rust）
pub fn create_maildir(root: &str, folder: Option<&str>) -> Result<(), String> {
    let folder = folder.unwrap_or("INBOX");
    let root_path = Path::new(root);
    let folder_path = folder_to_path(root_path, folder);

    for sub in &SUBDIRS {
        let p = folder_path.join(sub);
        fs::create_dir_all(&p).map_err(|e| format!("mkdir {p:?} failed: {e}"))?;
    }
    Ok(())
}
