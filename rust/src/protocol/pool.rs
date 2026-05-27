// protocol/pool.rs — 会话池管理，桥接 Lua 与 IMAP/SMTP 协议层
//
// 所有阻塞协议 I/O 通过 spawn_blocking 隔离到 Tokio 阻塞线程池，
// 避免恶劣网速下饿死异步宿主线程导致 UI 假死。
use crate::protocol::account::{AccountConfig, AuthMethod};
use crate::protocol::auth::OAuth2Store;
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
    pub oauth2: OAuth2Store,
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
            oauth2: OAuth2Store::new(),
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
/// IMAP + SMTP 双会话并行连接，阻塞 I/O 隔离到 spawn_blocking
pub async fn connect(lua: &Lua, pool: &SessionPool, config: Table) -> LuaResult<Value> {
    let cfg = table_to_config(&config)?;
    let sid = Uuid::new_v4().to_string();

    let (imap_password, smtp_user, smtp_pass) = match &cfg.auth {
        AuthMethod::Password { username, password } => {
            (password.clone(), username.clone(), password.clone())
        }
        AuthMethod::OAuth2 {
            access_token,
            refresh_token,
            token_url,
        } => {
            // OAuth2 自动刷新：检查缓存 token 有效性，过期则用 refresh_token 刷新
            let effective_token = if let Some(cached) = pool.oauth2.get_token(&cfg.email) {
                cached.access_token
            } else if !refresh_token.as_deref().unwrap_or("").is_empty()
                && !token_url.is_empty()
            {
                // 无有效缓存，尝试刷新
                match crate::protocol::auth::refresh_access_token(
                    token_url,
                    refresh_token.as_deref().unwrap_or(""),
                    None,
                )
                .await
                {
                    Ok((new_token, expires_in)) => {
                        pool.oauth2
                            .store_token(&cfg.email, &new_token, refresh_token.as_deref().unwrap_or(""), expires_in);
                        new_token
                    }
                    Err(_) => {
                        // 刷新失败，回退到配置中的 token（可能仍有效）
                        access_token.clone()
                    }
                }
            } else {
                access_token.clone()
            };
            (effective_token.clone(), cfg.email.clone(), effective_token)
        }
    };

    let imap_host = cfg.imap_host.clone();
    let imap_port = cfg.imap_port;
    let imap_email = cfg.email.clone();
    let smtp_host = cfg.smtp_host.clone();
    let smtp_port = cfg.smtp_port;

    // 并行启动 IMAP + SMTP 连接（各自在独立阻塞线程上执行）
    let imap_handle = tokio::task::spawn_blocking(move || {
        let mut imap = ImapSession::new(&imap_host, imap_port, &imap_email);
        imap.connect(&imap_password)?;
        Ok::<_, String>(imap)
    });

    let smtp_handle = tokio::task::spawn_blocking(move || {
        let mut smtp = SmtpSession::new(&smtp_host, smtp_port);
        smtp.connect(&smtp_user, &smtp_pass)?;
        Ok::<_, String>(smtp)
    });

    // 等待两个连接完成（Tokio 阻塞线程池执行，当前线程仅 await）
    let imap = imap_handle
        .await
        .map_err(|e| mlua::Error::external(format!("imap join: {e}")))?
        .map_err(mlua::Error::external)?;
    let smtp = smtp_handle
        .await
        .map_err(|e| mlua::Error::external(format!("smtp join: {e}")))?
        .map_err(mlua::Error::external)?;

    // 连接成功后缓存 OAuth2 token（供后续重连使用）
    if let AuthMethod::OAuth2 {
        access_token,
        refresh_token,
        ..
    } = &cfg.auth
    {
        let rt = refresh_token.as_deref().unwrap_or("");
        if !rt.is_empty() {
            pool.oauth2.store_token(&cfg.email, access_token, rt, 3600);
        }
    }

    // 原子写入池（锁粒度极小，仅 HashMap insert）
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
pub async fn fetch(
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

    // 取出 session（锁仅保护 HashMap 查找 + remove）
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let fetch_opts = crate::protocol::imap::types::FetchOptions { limit, offset };
    let folder_owned = folder.to_string();

    // 阻塞 fetch 在 spawn_blocking 线程执行
    let result = tokio::task::spawn_blocking(move || {
        let r = imap.fetch_messages(&folder_owned, &fetch_opts);
        (imap, r)
    })
    .await
    .map_err(|e| mlua::Error::external(format!("join: {e}")))?;

    let (imap, mails) = result;

    // 归还 session
    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.to_string(), imap);

    let mails = mails.map_err(mlua::Error::external)?;

    // 构建 Lua table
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
            let at = lua.create_table_with_capacity(0, 4)?;
            at.set("filename", a.filename.as_str())?;
            at.set("mime_type", a.mime_type.as_str())?;
            at.set("size", a.size)?;
            if let Some(ref cid) = a.content_id {
                at.set("content_id", cid.as_str())?;
            }
            if !a.content.is_empty() {
                let b64 = crate::encoding::base64_encode(&a.content);
                at.set("content", b64)?;
            }
            atts_tbl.set(j + 1, at)?;
        }
        row.set("attachments", atts_tbl)?;

        tbl.set(i + 1, row)?;
    }
    Ok(Value::Table(tbl))
}

/// send(sid, envelope) → message_id
pub async fn send(lua: &Lua, pool: &SessionPool, sid: &str, envelope: Table) -> LuaResult<Value> {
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

    // extract → spawn_blocking → restore（与 IMAP 操作相同的隔离模式）
    let smtp = pool
        .smtp_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let (smtp, result) = tokio::task::spawn_blocking(move || {
        let r = smtp.send(&from, &to, cc.as_deref(), &subject, &body);
        (smtp, r)
    })
    .await
    .map_err(|e| mlua::Error::external(format!("join: {e}")))?;

    pool.smtp_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.to_string(), smtp);

    let message_id = result.map_err(mlua::Error::external)?;
    Ok(Value::String(lua.create_string(&message_id)?))
}

/// search(sid, query) → [uid, ...]
pub async fn search(
    lua: &Lua,
    pool: &SessionPool,
    sid: &str,
    query: &str,
) -> LuaResult<Value> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let query_owned = query.to_string();

    let (imap, ids) = tokio::task::spawn_blocking(move || {
        let r = imap.search_ids(&query_owned);
        (imap, r)
    })
    .await
    .map_err(|e| mlua::Error::external(format!("join: {e}")))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.to_string(), imap);

    let ids = ids.map_err(mlua::Error::external)?;
    let tbl = lua.create_table_with_capacity(ids.len(), 0)?;
    for (i, id) in ids.iter().enumerate() {
        tbl.set(i + 1, id.as_str())?;
    }
    Ok(Value::Table(tbl))
}

/// set_flags(sid, ids, flags) → true
pub async fn set_flags(
    pool: &SessionPool,
    sid: &str,
    ids: &[String],
    flags: &[String],
) -> LuaResult<Value> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let ids_owned = ids.to_vec();
    let flags_owned = flags.to_vec();

    let (imap, result) = tokio::task::spawn_blocking(move || {
        let r = imap.set_flags(&ids_owned, &flags_owned);
        (imap, r)
    })
    .await
    .map_err(|e| mlua::Error::external(format!("join: {e}")))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.to_string(), imap);

    result.map_err(mlua::Error::external)?;
    Ok(Value::Boolean(true))
}

/// sync(sid, folder) → {total: int, new: int}
pub async fn sync(
    lua: &Lua,
    pool: &SessionPool,
    sid: &str,
    folder: &str,
) -> LuaResult<Value> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .remove(sid)
        .ok_or_else(|| mlua::Error::external("session not found"))?;

    let folder_owned = folder.to_string();

    let (imap, result) = tokio::task::spawn_blocking(move || {
        let r = (|| -> Result<(usize, usize), String> {
            imap.select(&folder_owned)?;
            let all_ids = imap.search_ids("ALL")?;
            let new_ids = imap.search_ids("UNSEEN")?;
            Ok((all_ids.len(), new_ids.len()))
        })();
        (imap, r)
    })
    .await
    .map_err(|e| mlua::Error::external(format!("join: {e}")))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| mlua::Error::external(format!("lock: {e}")))?
        .insert(sid.to_string(), imap);

    let (total, new) = result.map_err(mlua::Error::external)?;

    let tbl = lua.create_table_with_capacity(0, 2)?;
    tbl.set("total", total as i64)?;
    tbl.set("new", new as i64)?;
    Ok(Value::Table(tbl))
}
