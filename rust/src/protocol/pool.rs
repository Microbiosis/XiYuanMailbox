// protocol/pool.rs — 会话池管理，桥接 Lua 与 IMAP/SMTP 协议层
use crate::protocol::account::{AccountConfig, AuthMethod};
use crate::protocol::imap::ImapSession;
use crate::protocol::smtp::SmtpSession;
use mlua::{Lua, Result as LuaResult, Table, Value};
use std::collections::HashMap;
use std::sync::Mutex;
use uuid::Uuid;

pub struct SessionPool {
    pub imap_sessions: Mutex<HashMap<String, ImapSession>>,
    pub smtp_sessions: Mutex<HashMap<String, SmtpSession>>,
    pub configs: Mutex<HashMap<String, AccountConfig>>,
}

impl Default for SessionPool {
    fn default() -> Self {
        Self::new()
    }
}

impl SessionPool {
    pub fn new() -> Self {
        Self {
            imap_sessions: Mutex::new(HashMap::new()),
            smtp_sessions: Mutex::new(HashMap::new()),
            configs: Mutex::new(HashMap::new()),
        }
    }
}

/// 从 Lua Table 反序列化为 AccountConfig
fn table_to_config(tbl: &Table) -> LuaResult<AccountConfig> {
    let email: String = tbl.get("email")?;
    let name: String = tbl.get("name").unwrap_or_default();
    let imap_host: String = tbl.get("imap_host")?;
    let imap_port: u16 = tbl.get("imap_port").unwrap_or(993);
    let smtp_host: String = tbl.get("smtp_host")?;
    let smtp_port: u16 = tbl.get("smtp_port").unwrap_or(587);

    let auth: Table = tbl.get("auth")?;
    let auth_type: String = auth.get("type").unwrap_or_else(|_| "password".to_string());
    let auth_method = match auth_type.as_str() {
        "oauth2" => AuthMethod::OAuth2 {
            access_token: auth.get("access_token").unwrap_or_default(),
            refresh_token: auth.get("refresh_token").ok(),
            token_url: auth.get("token_url").unwrap_or_default(),
        },
        _ => AuthMethod::Password {
            username: auth.get("username").unwrap_or_else(|_| email.clone()),
            password: auth.get("password").unwrap_or_default(),
        },
    };

    Ok(AccountConfig {
        email,
        name,
        imap_host,
        imap_port,
        smtp_host,
        smtp_port,
        auth: auth_method,
    })
}

/// connect(config) → session_id
/// 根据配置创建 IMAP + SMTP 双会话，返回 UUID 会话标识
pub fn connect(lua: &Lua, pool: &SessionPool, config: Table) -> LuaResult<Value> {
    let cfg = table_to_config(&config)?;
    let sid = Uuid::new_v4().to_string();

    // 创建并连接 IMAP 会话
    let mut imap = ImapSession::new(&cfg.imap_host, cfg.imap_port, &cfg.email);
    let imap_password = match &cfg.auth {
        AuthMethod::Password { password, .. } => password.as_str(),
        AuthMethod::OAuth2 { access_token, .. } => access_token.as_str(),
    };
    imap.connect(imap_password).map_err(mlua::Error::external)?;

    // 创建并连接 SMTP 会话
    let mut smtp = SmtpSession::new(&cfg.smtp_host, cfg.smtp_port);
    let (smtp_user, smtp_pass) = match &cfg.auth {
        AuthMethod::Password { username, password } => (username.as_str(), password.as_str()),
        AuthMethod::OAuth2 { access_token, .. } => (cfg.email.as_str(), access_token.as_str()),
    };
    smtp.connect(smtp_user, smtp_pass)
        .map_err(mlua::Error::external)?;

    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.clone(), imap);
    pool.smtp_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.clone(), smtp);
    pool.configs
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.clone(), cfg);

    Ok(Value::String(lua.create_string(&sid)?))
}

/// disconnect(sid) → true
pub fn disconnect(pool: &SessionPool, sid: &str) -> LuaResult<Value> {
    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid);
    pool.smtp_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid);
    pool.configs
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid);
    Ok(Value::Boolean(true))
}

/// fetch(sid, folder, opts?) → [{id, from, to, cc?, subject, body?, date?, flags, attachments}]
pub fn fetch(
    lua: &Lua,
    pool: &SessionPool,
    sid: &str,
    folder: &str,
    opts: Option<Table>,
) -> LuaResult<Value> {
    let limit = opts
        .as_ref()
        .and_then(|o| o.get("limit").ok())
        .unwrap_or(50u32);
    let offset = opts
        .as_ref()
        .and_then(|o| o.get("offset").ok())
        .unwrap_or(0u32);
    let fetch_opts = crate::protocol::imap::types::FetchOptions { limit, offset };

    let mut sessions = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?;
    let imap = sessions
        .get_mut(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let mails = imap
        .fetch_messages(folder, &fetch_opts)
        .map_err(mlua::Error::external)?;

    let tbl = lua.create_table_with_capacity(mails.len(), 0)?;
    for (i, mail) in mails.iter().enumerate() {
        let row = lua.create_table_with_capacity(0, 8)?;
        row.set("id", mail.id.as_str())?;
        row.set("from", mail.from.as_str())?;
        row.set("to", mail.to.as_str())?;
        if let Some(ref cc) = mail.cc {
            row.set("cc", cc.as_str())?;
        }
        row.set("subject", mail.subject.as_str())?;
        if let Some(ref body) = mail.body {
            row.set("body", body.as_str())?;
        }
        if let Some(ref date) = mail.date {
            row.set("date", date.as_str())?;
        }

        let flags_tbl = lua.create_table_with_capacity(mail.flags.len(), 0)?;
        for (j, f) in mail.flags.iter().enumerate() {
            flags_tbl.set(j + 1, f.as_str())?;
        }
        row.set("flags", flags_tbl)?;

        let atts_tbl = lua.create_table_with_capacity(mail.attachments.len(), 0)?;
        for (j, a) in mail.attachments.iter().enumerate() {
            let at = lua.create_table_with_capacity(0, 3)?;
            at.set("filename", a.filename.as_str())?;
            at.set("mime_type", a.mime_type.as_str())?;
            at.set("size", a.size)?;
            atts_tbl.set(j + 1, at)?;
        }
        row.set("attachments", atts_tbl)?;

        tbl.set(i + 1, row)?;
    }
    Ok(Value::Table(tbl))
}

/// send(sid, envelope) → message_id
pub fn send(lua: &Lua, pool: &SessionPool, sid: &str, envelope: Table) -> LuaResult<Value> {
    let from: String = envelope.get("from")?;
    let to_tbl: Table = envelope.get("to")?;
    let to: Vec<String> = (1i64..)
        .map_while(|i| to_tbl.get::<String>(i).ok())
        .collect();
    let cc_tbl: Option<Table> = envelope.get("cc").ok();
    let cc: Option<Vec<String>> =
        cc_tbl.map(|t| (1i64..).map_while(|i| t.get::<String>(i).ok()).collect());
    let subject: String = envelope.get("subject").unwrap_or_default();
    let body: String = envelope.get("body").unwrap_or_default();

    let sessions = pool
        .smtp_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?;
    let smtp = sessions
        .get(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let message_id = smtp
        .send(&from, &to, cc.as_deref(), &subject, &body)
        .map_err(mlua::Error::external)?;
    Ok(Value::String(lua.create_string(&message_id)?))
}

/// search(sid, query) → [uid, ...]
pub fn search(lua: &Lua, pool: &SessionPool, sid: &str, query: &str) -> LuaResult<Value> {
    let mut sessions = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?;
    let imap = sessions
        .get_mut(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let ids = imap.search_ids(query).map_err(mlua::Error::external)?;
    let tbl = lua.create_table_with_capacity(ids.len(), 0)?;
    for (i, id) in ids.iter().enumerate() {
        tbl.set(i + 1, id.as_str())?;
    }
    Ok(Value::Table(tbl))
}

/// set_flags(sid, ids, flags) → true
pub fn set_flags(
    pool: &SessionPool,
    sid: &str,
    ids: &[String],
    flags: &[String],
) -> LuaResult<Value> {
    let mut sessions = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?;
    let imap = sessions
        .get_mut(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;
    imap.set_flags(ids, flags).map_err(mlua::Error::external)?;
    Ok(Value::Boolean(true))
}

/// sync(sid, folder) → {total: int, new: int}
pub fn sync(lua: &Lua, pool: &SessionPool, sid: &str, folder: &str) -> LuaResult<Value> {
    let mut sessions = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?;
    let imap = sessions
        .get_mut(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    imap.select(folder).map_err(mlua::Error::external)?;
    let all_ids = imap.search_ids("ALL").map_err(mlua::Error::external)?;
    let new_ids = imap.search_ids("UNSEEN").map_err(mlua::Error::external)?;

    let tbl = lua.create_table_with_capacity(0, 2)?;
    tbl.set("total", all_ids.len() as i64)?;
    tbl.set("new", new_ids.len() as i64)?;
    Ok(Value::Table(tbl))
}
