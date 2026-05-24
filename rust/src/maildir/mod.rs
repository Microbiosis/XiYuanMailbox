// maildir/mod.rs — Maildir/Maildir++ 邮件存储 (Lua ext.maildir.*)
// V3.5.2: 替代 Lua XiYuanMaildir.lua (875行)

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::fs;
use std::path::{Path, PathBuf};

/// Maildir 标准子目录
const SUBDIRS: [&str; 3] = ["new", "cur", "tmp"];

/// 获取 mail 文件名中的标志位（从 cur/ 目录文件名）
fn parse_flags_from_name(name: &str) -> (Vec<String>, bool) {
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
struct MailKey {
    unique: String,
    delivery_time: i64,
    hostname: String,
    _info: String, // 标志 + 其他后缀信息
}

fn parse_key(name: &str) -> Option<MailKey> {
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
    let info = basename
        .split(":2,")
        .nth(1)
        .unwrap_or("")
        .to_string();
    Some(MailKey {
        unique,
        delivery_time,
        hostname,
        _info: info,
    })
}

/// 列出 Maildir 中的邮件
fn list_mails(lua: &Lua, (root, folder, limit, offset): (String, Option<String>, Option<u32>, Option<u32>)) -> LuaResult<Value> {
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());
    let root_path = Path::new(&root);
    let folder_path = folder_to_path(root_path, &folder);

    let mails = lua.create_table()?;
    let mut idx = 1i64;
    let limit = limit.unwrap_or(50) as usize;
    let offset = offset.unwrap_or(0) as usize;
    let mut skipped = 0usize;
    let mut collected = 0usize;

    // 先扫描 cur/ 再扫描 new/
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
            let name = path.file_name().unwrap_or_default().to_string_lossy().to_string();
            if let Some(key) = parse_key(&name) {
                let mail = lua.create_table()?;
                mail.set("id", key.unique.as_str())?;
                mail.set("delivery_time", key.delivery_time)?;
                mail.set("hostname", key.hostname.as_str())?;
                mail.set("folder", folder.as_str())?;
                let (flags, unread) = parse_flags_from_name(&name);
                let flag_table = lua.create_table()?;
                for (fi, f) in flags.iter().enumerate() {
                    flag_table.set(fi + 1, f.as_str())?;
                }
                mail.set("flags", flag_table)?;
                mail.set("unread", unread)?;
                mail.set("path", path.to_string_lossy().to_string().as_str())?;
                mails.set(idx, mail)?;
                idx += 1;
                collected += 1;
            }
        }
        if collected >= limit {
            break;
        }
    }

    Ok(Value::Table(mails))
}

/// 读取单个邮件内容
fn read_mail(lua: &Lua, (_root, mail_path): (String, String)) -> LuaResult<Value> {
    let content = fs::read_to_string(&mail_path)
        .map_err(|e| mlua::Error::external(format!("cannot read {mail_path}: {e}")))?;
    Ok(Value::String(lua.create_string(&content)?))
}

/// 写入新邮件到 Maildir
fn write_mail(lua: &Lua, (root, folder, content): (String, Option<String>, String)) -> LuaResult<Value> {
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());
    let root_path = Path::new(&root);
    let folder_path = folder_to_path(root_path, &folder);
    let tmp_path = folder_path.join("tmp");
    let new_path = folder_path.join("new");

    // 确保目录存在
    for dir in &[&tmp_path, &new_path, &folder_path.join("cur")] {
        fs::create_dir_all(dir)
            .map_err(|e| mlua::Error::external(format!("mkdir failed: {e}")))?;
    }

    // 生成唯一文件名: timestamp.pid.hostname
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default();
    let hostname = std::env::var("HOSTNAME")
        .or_else(|_| std::env::var("COMPUTERNAME"))
        .unwrap_or_else(|_| "localhost".to_string());
    let unique = format!("{}.{}.{}", now.as_secs(), std::process::id(), hostname);

    // 先写入 tmp/ 避免读程序看到不完整的文件
    let tmp_file = tmp_path.join(&unique);
    fs::write(&tmp_file, &content)
        .map_err(|e| mlua::Error::external(format!("write failed: {e}")))?;

    // 原子移动到 new/
    let final_path = new_path.join(&unique);
    fs::rename(&tmp_file, &final_path)
        .map_err(|e| mlua::Error::external(format!("move failed: {e}")))?;

    Ok(Value::String(
        lua.create_string(&final_path.to_string_lossy().into_owned())?,
    ))
}

/// 移动邮件（更新标志，在不同文件夹间移动）
fn move_mail(_lua: &Lua, (src_path, dst_folder, root): (String, String, String)) -> LuaResult<Value> {
    let root_path = Path::new(&root);
    let dst_path = folder_to_path(root_path, &dst_folder).join("cur");
    fs::create_dir_all(&dst_path)
        .map_err(|e| mlua::Error::external(format!("mkdir failed: {e}")))?;

    let src = Path::new(&src_path);
    let name = src.file_name().unwrap_or_default().to_string_lossy();
    let dst = dst_path.join(&*name);
    fs::rename(src, &dst)
        .map_err(|e| mlua::Error::external(format!("move failed: {e}")))?;
    Ok(Value::Boolean(true))
}

/// 更新邮件标志（重命名文件以修改 :2, 后缀）
fn set_flags(lua: &Lua, (path, flags): (String, Vec<String>)) -> LuaResult<Value> {
    let p = Path::new(&path);
    let parent = p.parent().and_then(|p| {
        if p.file_name().map_or(false, |n| n == "new") {
            Some(p.parent()?.join("cur"))
        } else {
            Some(p.to_path_buf())
        }
    }).unwrap_or_else(|| p.parent().unwrap_or(Path::new(".")).to_path_buf());

    let name = p.file_name().unwrap_or_default().to_string_lossy();
    let base = name.split(":2,").next().unwrap_or(&name);
    let flag_str: String = flags.iter().map(|f| f.as_str()).collect();
    let new_name = format!("{}:2,{}", base, flag_str);
    let new_path = parent.join(&new_name);

    fs::rename(p, &new_path)
        .map_err(|e| mlua::Error::external(format!("rename failed: {e}")))?;
    Ok(Value::String(
        lua.create_string(&new_path.to_string_lossy().into_owned())?,
    ))
}

/// 删除邮件
fn delete_mail(_lua: &Lua, path: String) -> LuaResult<Value> {
    fs::remove_file(&path)
        .map_err(|e| mlua::Error::external(format!("remove failed: {e}")))?;
    Ok(Value::Boolean(true))
}

/// 获取未读邮件数量
fn unread_count(_lua: &Lua, (root, folder): (String, Option<String>)) -> LuaResult<Value> {
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());
    let root_path = Path::new(&root);
    let folder_path = folder_to_path(root_path, &folder);
    let new_path = folder_path.join("new");

    let count = if new_path.exists() {
        fs::read_dir(&new_path)
            .map(|d| d.filter(|e| e.as_ref().map_or(false, |e| e.path().is_file())).count())
            .unwrap_or(0)
    } else {
        0
    };
    Ok(Value::Integer(count as i64))
}

/// 列出所有文件夹（基于 Maildir++ .folder 格式）
fn list_folders(lua: &Lua, root: String) -> LuaResult<Value> {
    let root_path = Path::new(&root);
    let folders = lua.create_table()?;
    let mut idx = 1i64;

    // INBOX 总是存在
    folders.set(idx, "INBOX")?;
    idx += 1;

    if let Ok(dir) = fs::read_dir(root_path) {
        for entry in dir.flatten() {
            let name = entry.file_name().to_string_lossy().to_string();
            // Maildir++ 文件夹以 . 开头
            if name.starts_with('.') && name.len() > 1 && entry.path().is_dir() {
                let folder_name = name[1..].to_string();
                folders.set(idx, folder_name.as_str())?;
                idx += 1;
            }
        }
    }
    Ok(Value::Table(folders))
}

/// 文件夹名转路径（Maildir++ 约定：INBOX → . 的上级，子文件夹 → .folder）
fn folder_to_path(root: &Path, folder: &str) -> PathBuf {
    if folder == "INBOX" {
        root.to_path_buf()
    } else {
        root.join(format!(".{}", folder))
    }
}

/// 创建 Maildir 结构
fn create_maildir(_lua: &Lua, (root, folder): (String, Option<String>)) -> LuaResult<Value> {
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());
    let root_path = Path::new(&root);
    let folder_path = folder_to_path(root_path, &folder);

    for sub in &SUBDIRS {
        let p = folder_path.join(sub);
        fs::create_dir_all(&p)
            .map_err(|e| mlua::Error::external(format!("mkdir {p:?} failed: {e}")))?;
    }
    Ok(Value::Boolean(true))
}

/// 统计文件夹中的邮件总数
fn mail_count(_lua: &Lua, (root, folder): (String, Option<String>)) -> LuaResult<Value> {
    let folder = folder.unwrap_or_else(|| "INBOX".to_string());
    let root_path = Path::new(&root);
    let folder_path = folder_to_path(root_path, &folder);

    let mut count = 0usize;
    for sub in &["cur", "new"] {
        let sub_path = folder_path.join(sub);
        if sub_path.exists() {
            if let Ok(dir) = fs::read_dir(&sub_path) {
                count += dir.filter(|e| e.as_ref().map_or(false, |e| e.path().is_file())).count();
            }
        }
    }
    Ok(Value::Integer(count as i64))
}

// ═══════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("list", lua.create_function(list_mails)?)?;
    m.set("read", lua.create_function(read_mail)?)?;
    m.set("write", lua.create_function(write_mail)?)?;
    m.set("move", lua.create_function(move_mail)?)?;
    m.set("set_flags", lua.create_function(set_flags)?)?;
    m.set("delete", lua.create_function(delete_mail)?)?;
    m.set("unread_count", lua.create_function(unread_count)?)?;
    m.set("list_folders", lua.create_function(list_folders)?)?;
    m.set("create", lua.create_function(create_maildir)?)?;
    m.set("count", lua.create_function(mail_count)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    #[test]
    fn create_and_list() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("md", m).unwrap();

        let tmp = std::env::temp_dir().join(format!("md_test_{}", std::process::id()));
        let root = tmp.to_string_lossy().replace('\\', "/");

        lua.load(&format!(
            "md.create('{root}', 'INBOX')
            local folders = md.list_folders('{root}')
            assert(#folders >= 1)
            local unread = md.unread_count('{root}')
            assert(unread == 0)"
        )).exec().unwrap();

        let _ = fs::remove_dir_all(&tmp);
    }

    #[test]
    fn write_read_delete() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("md", m).unwrap();

        let tmp = std::env::temp_dir().join(format!("md_test2_{}", std::process::id()));
        let root = tmp.to_string_lossy().replace('\\', "/");

        lua.load(&format!(
            "md.create('{root}', 'INBOX')
            local path = md.write('{root}', nil, [[From: test@test.com
Subject: Hello

Hello World]])
            assert(path ~= nil)
            local mails = md.list('{root}')
            assert(#mails >= 1)
            local content = md.read('{root}', mails[1].path)
            assert(string.find(content, 'Hello World'))
            md.delete(mails[1].path)
            local mails2 = md.list('{root}')
            assert(#mails2 == 0)"
        )).exec().unwrap();

        let _ = fs::remove_dir_all(&tmp);
    }
}
