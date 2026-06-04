// protocol/pool.rs — 会话池管理
// 纯 Rust 异步会话池。
//
// 所有阻塞协议 I/O 通过 spawn_blocking 隔离到 Tokio 阻塞线程池，
// 避免恶劣网速下饿死异步宿主线程导致 UI 假死。
use crate::protocol::account::{AccountConfig, AuthMethod};
use crate::protocol::auth::OAuth2Store;
use crate::protocol::imap::ImapSession;
use crate::protocol::smtp::SmtpSession;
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

/// connect(config) → session_id
/// IMAP + SMTP 双会话并行连接，阻塞 I/O 隔离到 spawn_blocking
pub async fn connect(pool: &SessionPool, config: AccountConfig) -> Result<String, String> {
    let cfg = config;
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
                cached.access_token.clone()
            } else if !refresh_token.as_deref().unwrap_or("").is_empty() && !token_url.is_empty() {
                // 无有效缓存，尝试刷新
                match crate::protocol::auth::refresh_access_token(
                    token_url,
                    refresh_token.as_deref().unwrap_or(""),
                    None,
                )
                .await
                {
                    Ok((new_token, expires_in)) => {
                        pool.oauth2.store_token(
                            &cfg.email,
                            &new_token,
                            refresh_token.as_deref().unwrap_or(""),
                            expires_in,
                        );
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

    // 等待两个连接完成
    let imap = imap_handle
        .await
        .map_err(|e| format!("imap join: {e}"))?
        .map_err(|e| format!("imap connect: {e}"))?;
    let smtp = smtp_handle
        .await
        .map_err(|e| format!("smtp join: {e}"))?
        .map_err(|e| format!("smtp connect: {e}"))?;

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
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.clone(), imap);
    pool.smtp_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.clone(), smtp);
    pool.configs
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.clone(), cfg);

    Ok(sid)
}

/// disconnect(sid) → Ok(())
pub fn disconnect(pool: &SessionPool, sid: &str) -> Result<(), String> {
    pool.imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid);
    pool.smtp_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid);
    pool.configs
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid);
    Ok(())
}

/// fetch 结果
pub struct FetchResult {
    pub id: String,
    pub from: String,
    pub to: String,
    pub cc: Option<String>,
    pub subject: String,
    pub body: Option<String>,
    pub date: Option<String>,
    pub flags: Vec<String>,
    pub attachments: Vec<FetchAttachment>,
}

/// fetch 附件
pub struct FetchAttachment {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: Option<String>,
    pub content: Vec<u8>,
}

/// fetch 选项
pub struct FetchOpts {
    pub limit: u32,
    pub offset: u32,
}

impl Default for FetchOpts {
    fn default() -> Self {
        Self {
            limit: 50,
            offset: 0,
        }
    }
}

/// fetch(sid, folder, opts?) → Vec<FetchResult>
pub async fn fetch(
    pool: &SessionPool,
    sid: &str,
    folder: &str,
    opts: Option<FetchOpts>,
) -> Result<Vec<FetchResult>, String> {
    let opts = opts.unwrap_or_default();

    // 取出 session（锁仅保护 HashMap 查找 + remove）
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid)
        .ok_or_else(|| "session not found".to_string())?;

    let fetch_opts = crate::protocol::imap::types::FetchOptions {
        limit: opts.limit,
        offset: opts.offset,
    };
    let folder_owned = folder.to_string();

    // 阻塞 fetch 在 spawn_blocking 线程执行
    let result = tokio::task::spawn_blocking(move || {
        let r = imap.fetch_messages(&folder_owned, &fetch_opts);
        (imap, r)
    })
    .await
    .map_err(|e| format!("join: {e}"))?;

    let (imap, mails) = result;

    // 归还 session
    pool.imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.to_string(), imap);

    let mails = mails.map_err(|e| format!("fetch: {e}"))?;

    // 构建结果
    let results: Vec<FetchResult> = mails
        .iter()
        .map(|mail| FetchResult {
            id: mail.id.clone(),
            from: mail.from.clone(),
            to: mail.to.clone(),
            cc: mail.cc.clone(),
            subject: mail.subject.clone(),
            body: mail.body.clone(),
            date: mail.date.clone(),
            flags: mail.flags.clone(),
            attachments: mail
                .attachments
                .iter()
                .map(|a| FetchAttachment {
                    filename: a.filename.clone(),
                    mime_type: a.mime_type.clone(),
                    size: a.size,
                    content_id: a.content_id.clone(),
                    content: a.content.clone(),
                })
                .collect(),
        })
        .collect();

    Ok(results)
}

/// send(sid, from, to, cc?, subject, body) → message_id
pub async fn send(
    pool: &SessionPool,
    sid: &str,
    from: &str,
    to: &[String],
    cc: Option<&[String]>,
    subject: &str,
    body: &str,
) -> Result<String, String> {
    let smtp = pool
        .smtp_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid)
        .ok_or_else(|| "session not found".to_string())?;

    let from_owned = from.to_string();
    let to_owned = to.to_vec();
    let cc_owned = cc.map(|c| c.to_vec());
    let subject_owned = subject.to_string();
    let body_owned = body.to_string();

    let (smtp, result) = tokio::task::spawn_blocking(move || {
        let r = smtp.send(
            &from_owned,
            &to_owned,
            cc_owned.as_deref(),
            &subject_owned,
            &body_owned,
        );
        (smtp, r)
    })
    .await
    .map_err(|e| format!("join: {e}"))?;

    pool.smtp_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.to_string(), smtp);

    let message_id = result.map_err(|e| format!("send: {e}"))?;
    Ok(message_id)
}

/// search(sid, query) → Vec<String>
pub async fn search(pool: &SessionPool, sid: &str, query: &str) -> Result<Vec<String>, String> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid)
        .ok_or_else(|| "session not found".to_string())?;

    let query_owned = query.to_string();

    let (imap, ids) = tokio::task::spawn_blocking(move || {
        let r = imap.search_ids(&query_owned);
        (imap, r)
    })
    .await
    .map_err(|e| format!("join: {e}"))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.to_string(), imap);

    let ids = ids.map_err(|e| format!("search: {e}"))?;
    Ok(ids)
}

/// set_flags(sid, ids, flags) → Ok(())
pub async fn set_flags(
    pool: &SessionPool,
    sid: &str,
    ids: &[String],
    flags: &[String],
) -> Result<(), String> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid)
        .ok_or_else(|| "session not found".to_string())?;

    let ids_owned = ids.to_vec();
    let flags_owned = flags.to_vec();

    let (imap, result) = tokio::task::spawn_blocking(move || {
        let r = imap.set_flags(&ids_owned, &flags_owned);
        (imap, r)
    })
    .await
    .map_err(|e| format!("join: {e}"))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.to_string(), imap);

    result.map_err(|e| format!("set_flags: {e}"))?;
    Ok(())
}

/// sync(sid, folder) → (total, new)
pub async fn sync(pool: &SessionPool, sid: &str, folder: &str) -> Result<(usize, usize), String> {
    let mut imap = pool
        .imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .remove(sid)
        .ok_or_else(|| "session not found".to_string())?;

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
    .map_err(|e| format!("join: {e}"))?;

    pool.imap_sessions
        .lock()
        .map_err(|e| format!("lock: {e}"))?
        .insert(sid.to_string(), imap);

    let (total, new) = result.map_err(|e| format!("sync: {e}"))?;
    Ok((total, new))
}
