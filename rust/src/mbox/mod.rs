// mbox/mod.rs — Unix MBOX 格式解析器 (Lua ext.mbox.*)
// V3.5.1: 替代 Lua XiYuanMboxParser.lua (518行)

use mlua::{Lua, Result as LuaResult, Table, Value};
use std::io::{BufRead, BufReader, Read};

/// 解析 MBOX 文件内容，返回邮件数组
fn parse(lua: &Lua, source: String) -> LuaResult<Value> {
    let mails = lua.create_table()?;
    let mut idx = 1i64;
    let mut current: Vec<String> = Vec::new();
    let mut in_message = false;

    for line in source.lines() {
        // Unix MBOX: 以 "From " 开头的行作为消息边界
        if line.starts_with("From ") && is_mbox_separator(line) {
            if in_message && !current.is_empty() {
                let raw = current.join("\n");
                if let Ok(mail) = parse_mail(lua, &raw) {
                    mails.set(idx, mail)?;
                    idx += 1;
                }
                current.clear();
            }
            in_message = true;
        }
        if in_message {
            // UUCP 风格转义：>From → From
            if line.starts_with(">From ") {
                current.push(line[1..].to_string());
            } else {
                current.push(line.to_string());
            }
        }
    }
    // 处理最后一条消息
    if in_message && !current.is_empty() {
        let raw = current.join("\n");
        if let Ok(mail) = parse_mail(lua, &raw) {
            mails.set(idx, mail)?;
        }
    }

    Ok(Value::Table(mails))
}

fn is_mbox_separator(line: &str) -> bool {
    // From_ 行格式: "From user@host date"
    let after_from = &line[5..];
    after_from.contains('@') && after_from.contains(' ')
}

fn parse_mail(lua: &Lua, raw: &str) -> LuaResult<Table> {
    let mail = lua.create_table()?;

    let (headers_raw, body) = split_headers_body(raw);
    mail.set("raw", raw)?;
    mail.set("body", body.as_str())?;

    // 解析关键头部
    let headers = lua.create_table()?;
    let mut current_key = String::new();
    let mut current_value = String::new();

    for line in headers_raw.lines() {
        if line.starts_with(' ') || line.starts_with('\t') {
            current_value.push(' ');
            current_value.push_str(line.trim());
        } else {
            if !current_key.is_empty() {
                headers.set(current_key.to_lowercase(), current_value.as_str())?;
            }
            if let Some((k, v)) = line.split_once(':') {
                current_key = k.trim().to_string();
                current_value = v.trim().to_string();
            }
        }
    }
    if !current_key.is_empty() {
        headers.set(current_key.to_lowercase(), current_value.as_str())?;
    }

    mail.set("headers", headers.clone())?;

    // 提取常用字段
    extract_header(&headers, "from", "from", &mail, lua)?;
    extract_header(&headers, "to", "to", &mail, lua)?;
    extract_header(&headers, "subject", "subject", &mail, lua)?;
    extract_header(&headers, "date", "date", &mail, lua)?;
    extract_header(&headers, "message-id", "message_id", &mail, lua)?;
    extract_header(&headers, "cc", "cc", &mail, lua)?;

    mail.set("attachments", lua.create_table()?)?;
    Ok(mail)
}

fn extract_header(
    headers: &Table,
    header_key: &str,
    field_name: &str,
    mail: &Table,
    lua: &Lua,
) -> LuaResult<()> {
    if let Ok(val) = headers.get::<String>(header_key) {
        mail.set(field_name, val.as_str())?;
    } else {
        mail.set(field_name, Value::Nil)?;
    }
    Ok(())
}

fn split_headers_body(raw: &str) -> (String, String) {
    if let Some(pos) = raw.find("\r\n\r\n") {
        (raw[..pos].to_string(), raw[pos + 4..].to_string())
    } else if let Some(pos) = raw.find("\n\n") {
        (raw[..pos].to_string(), raw[pos + 2..].to_string())
    } else {
        (raw.to_string(), String::new())
    }
}

/// 从文件路径解析 MBOX
fn parse_file(lua: &Lua, path: String) -> LuaResult<Value> {
    let content = std::fs::read_to_string(&path)
        .map_err(|e| mlua::Error::external(format!("cannot read {path}: {e}")))?;
    parse(lua, content)
}

/// 检测是否为 MBOX 文件（检查 From_ 行）
fn is_mbox(_lua: &Lua, source: String) -> LuaResult<Value> {
    let first_line = source.lines().next().unwrap_or("");
    Ok(Value::Boolean(
        first_line.starts_with("From ") && first_line.contains('@'),
    ))
}

/// 提取 MBOX 发件人地址
fn extract_address(lua: &Lua, from_line: String) -> LuaResult<Value> {
    let addr = from_line
        .strip_prefix("From ")
        .unwrap_or(&from_line)
        .split_whitespace()
        .next()
        .unwrap_or("");
    Ok(Value::String(lua.create_string(addr)?))
}

/// 清理邮件正文（去除 >From 转义）
fn clean_body(lua: &Lua, body: String) -> LuaResult<Value> {
    let cleaned: String = body
        .lines()
        .map(|line| {
            if line.starts_with(">From ") {
                &line[1..]
            } else {
                line
            }
        })
        .collect::<Vec<&str>>()
        .join("\n");
    Ok(Value::String(lua.create_string(&cleaned)?))
}

/// 统计 MBOX 中的邮件数量
fn count_mails(_lua: &Lua, source: String) -> LuaResult<Value> {
    let count = source.lines().filter(|line| {
        line.starts_with("From ") && is_mbox_separator(line)
    }).count();
    Ok(Value::Integer(count.max(0) as i64))
}

// ═══════════════════════════════════════
// 模块注册
// ═══════════════════════════════════════

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table()?;
    m.set("parse", lua.create_function(parse)?)?;
    m.set("parse_file", lua.create_function(parse_file)?)?;
    m.set("is_mbox", lua.create_function(is_mbox)?)?;
    m.set("extract_address", lua.create_function(extract_address)?)?;
    m.set("clean_body", lua.create_function(clean_body)?)?;
    m.set("count_mails", lua.create_function(count_mails)?)?;
    Ok(m)
}

#[cfg(test)]
mod tests {
    use super::*;
    use mlua::Lua;

    fn sample_mbox() -> String {
        concat!(
            "From alice@example.com Mon Jan 01 10:00:00 2024\n",
            "From: alice@example.com\n",
            "To: bob@example.com\n",
            "Subject: Hello\n",
            "Date: Mon, 01 Jan 2024 10:00:00 +0000\n",
            "\n",
            "Hello Bob!\n",
            "\n",
            "From bob@example.com Tue Jan 02 11:00:00 2024\n",
            "From: bob@example.com\n",
            "To: alice@example.com\n",
            "Subject: Re: Hello\n",
            "Date: Tue, 02 Jan 2024 11:00:00 +0000\n",
            "\n",
            "Hi Alice!\n",
            "\n",
        ).to_string()
    }

    #[test]
    fn parse_two_mails() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mbox", m).unwrap();
        lua.load(
            r#"
            local source = [[From alice@example.com Mon Jan 01 10:00:00 2024
From: alice@example.com
To: bob@example.com
Subject: Hello

Hello from Alice!

From bob@example.com Tue Jan 02 11:00:00 2024
From: bob@example.com
To: alice@example.com
Subject: Re: Hello

Hello from Bob!
]]
            local mails = mbox.parse(source)
            assert(#mails == 2, "expected 2 mails, got " .. #mails)
            assert(mails[1].from == "alice@example.com")
            assert(mails[1].subject == "Hello")
            assert(mails[2].from == "bob@example.com")
            assert(mails[2].subject == "Re: Hello")
        "#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn is_mbox_detection() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mbox", m).unwrap();
        lua.load(r#"assert(mbox.is_mbox("From user@host date\nContent..."))"#)
            .exec()
            .unwrap();
        lua.load(r#"assert(not mbox.is_mbox("From: sender@test.com\nSubject: Hi"))"#)
            .exec()
            .unwrap();
    }

    #[test]
    fn extract_address_from_from_line() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mbox", m).unwrap();
        lua.load(r#"assert(mbox.extract_address("From sender@test.com Mon Jan 01") == "sender@test.com")"#)
            .exec()
            .unwrap();
    }

    #[test]
    fn count_mails() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mbox", m).unwrap();
        lua.load(
            r#"local src = "From a@b.com 1\nbody1\n\nFrom c@d.com 2\nbody2\n"
            assert(mbox.count_mails(src) == 2)"#,
        )
        .exec()
        .unwrap();
    }

    #[test]
    fn clean_body_unstashes_from() {
        let lua = Lua::new();
        let m = create_module(&lua).unwrap();
        lua.globals().set("mbox", m).unwrap();
        lua.load(r#"assert(mbox.clean_body(">From escaped\nnormal") == "From escaped\nnormal")"#)
            .exec()
            .unwrap();
    }
}
