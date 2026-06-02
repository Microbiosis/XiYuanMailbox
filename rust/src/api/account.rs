// api/account.rs — 账户管理 API (Flutter → Rust)
//
// 保存/列出/删除/切换/测试连接 — 完整账户生命周期管理

use serde::{Deserialize, Serialize};

use super::ACTIVE_ACCOUNT;
use crate::storage::Account;

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct AccountListItem {
    pub id: String,
    pub email: String,
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth_type: String,
    pub is_active: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
pub struct ConnectionTestResult {
    pub imap_ok: bool,
    pub smtp_ok: bool,
    pub imap_message: String,
    pub smtp_message: String,
}

fn ensure_store() -> anyhow::Result<&'static std::sync::Arc<crate::storage::Store>> {
    super::storage::ensure_store()
}

/// 保存账户（写入 redb + Vault 密码加密 + TOML 配置 + 设置活跃账户）
pub fn api_account_save(
    name: String,
    email: String,
    password: String,
    imap_host: String,
    imap_port: u16,
    smtp_host: String,
    smtp_port: u16,
    auth_type: String,
) -> anyhow::Result<AccountListItem> {
    let store = ensure_store()?;

    // 生成账户 ID
    let id = format!(
        "acct-{}",
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap_or_default()
            .as_nanos()
    );

    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64;

    let account = Account {
        id: id.clone(),
        email: email.clone(),
        name: name.clone(),
        imap_host: imap_host.clone(),
        imap_port,
        smtp_host: smtp_host.clone(),
        smtp_port,
        auth_type: auth_type.clone(),
        created_at: now,
        updated_at: now,
    };

    // 写入 redb
    store
        .put_account(account)
        .map_err(|e| anyhow::anyhow!("{e}"))?;

    // 密码存入 Vault（加密存储）
    let vault = crate::vault::global_vault();
    if vault.is_initialized() {
        if let Err(e) = vault.store(&format!("account:{id}:password"), &password) {
            tracing::warn!("Vault 密码存储失败: {e}");
        }
    } else {
        tracing::warn!("Vault 未初始化，密码仅通过 TOML 存储（不加密）");
    }

    // 写入 TOML 配置（供协议层读取）
    let _ = crate::config::config_set_value("accounts.id", toml::Value::String(id.clone()));
    let _ = crate::config::config_set_value("accounts.email", toml::Value::String(email.clone()));
    let _ = crate::config::config_set_value("accounts.name", toml::Value::String(name.clone()));
    let _ =
        crate::config::config_set_value("accounts.username", toml::Value::String(email.clone()));
    let _ = crate::config::config_set_value("accounts.password", toml::Value::String(password));
    let _ = crate::config::config_set_value(
        "accounts.imap_host",
        toml::Value::String(imap_host.clone()),
    );
    let _ = crate::config::config_set_value(
        "accounts.imap_port",
        toml::Value::Integer(imap_port as i64),
    );
    let _ = crate::config::config_set_value(
        "accounts.smtp_host",
        toml::Value::String(smtp_host.clone()),
    );
    let _ = crate::config::config_set_value(
        "accounts.smtp_port",
        toml::Value::Integer(smtp_port as i64),
    );
    let _ = crate::config::config_set_value("accounts.use_tls", toml::Value::Boolean(true));
    let _ = crate::config::config_save_file(None);

    // 设置为活跃账户
    let account_json = serde_json::json!({
        "name": name,
        "email": email,
        "provider": detect_provider(&email),
    })
    .to_string();
    *ACTIVE_ACCOUNT.lock().unwrap() = Some(account_json);

    // 发布事件
    crate::event_bus::publish(crate::event_bus::Event::AccountStateChanged {
        account: id.clone(),
        connected: true,
    });

    Ok(AccountListItem {
        id,
        email,
        name,
        imap_host,
        imap_port,
        smtp_host,
        smtp_port,
        auth_type,
        is_active: true,
    })
}

/// 列出所有账户
pub fn api_account_list() -> anyhow::Result<Vec<AccountListItem>> {
    let store = ensure_store()?;
    let accounts = store.list_accounts().map_err(|e| anyhow::anyhow!("{e}"))?;

    let guard = ACTIVE_ACCOUNT.lock().unwrap();
    let active_email = guard
        .as_ref()
        .and_then(|json| {
            let v: serde_json::Value = serde_json::from_str(json).ok()?;
            v["email"].as_str().map(|s| s.to_string())
        })
        .unwrap_or_default();

    Ok(accounts
        .iter()
        .map(|a| AccountListItem {
            id: a.id.clone(),
            email: a.email.clone(),
            name: a.name.clone(),
            imap_host: a.imap_host.clone(),
            imap_port: a.imap_port,
            smtp_host: a.smtp_host.clone(),
            smtp_port: a.smtp_port,
            auth_type: a.auth_type.clone(),
            is_active: a.email == active_email,
        })
        .collect())
}

/// 删除账户
pub fn api_account_delete(id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store
        .delete_account(id.clone())
        .map_err(|e| anyhow::anyhow!("{e}"))?;

    // 删除 Vault 中的密码
    let vault = crate::vault::global_vault();
    vault.delete(&format!("account:{id}:password"));

    // 发布事件
    crate::event_bus::publish(crate::event_bus::Event::AccountStateChanged {
        account: id,
        connected: false,
    });

    Ok(true)
}

/// 测试 IMAP/SMTP 连接
pub fn api_account_test_connection(id: String) -> anyhow::Result<ConnectionTestResult> {
    let store = ensure_store()?;
    let account = store
        .get_account(&id)
        .map_err(|e| anyhow::anyhow!("{e}"))?
        .ok_or_else(|| anyhow::anyhow!("账户不存在: {id}"))?;

    // 从 Vault 或 TOML 获取密码
    let password = get_account_password(&id)?;

    // 测试 IMAP
    let (imap_ok, imap_message) = {
        let mut session = crate::protocol::imap::ImapSession::new(
            &account.imap_host,
            account.imap_port,
            &account.email,
        );
        match session.connect(&password) {
            Ok(()) => (true, "IMAP 连接成功".to_string()),
            Err(e) => (false, format!("IMAP 连接失败: {e}")),
        }
    };

    // 测试 SMTP
    let (smtp_ok, smtp_message) = {
        let mut session =
            crate::protocol::smtp::SmtpSession::new(&account.smtp_host, account.smtp_port);
        match session.connect(&account.email, &password) {
            Ok(()) => (true, "SMTP 连接成功".to_string()),
            Err(e) => (false, format!("SMTP 连接失败: {e}")),
        }
    };

    Ok(ConnectionTestResult {
        imap_ok,
        smtp_ok,
        imap_message,
        smtp_message,
    })
}

/// 切换活跃账户
pub fn api_account_set_active(id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    let account = store
        .get_account(&id)
        .map_err(|e| anyhow::anyhow!("{e}"))?
        .ok_or_else(|| anyhow::anyhow!("账户不存在: {id}"))?;

    let account_json = serde_json::json!({
        "name": account.name,
        "email": account.email,
        "provider": detect_provider(&account.email),
    })
    .to_string();
    *ACTIVE_ACCOUNT.lock().unwrap() = Some(account_json);

    // 同步更新 TOML
    let _ = crate::config::config_set_value("accounts.id", toml::Value::String(account.id.clone()));
    let _ = crate::config::config_set_value(
        "accounts.email",
        toml::Value::String(account.email.clone()),
    );
    let _ = crate::config::config_set_value(
        "accounts.imap_host",
        toml::Value::String(account.imap_host.clone()),
    );
    let _ = crate::config::config_set_value(
        "accounts.imap_port",
        toml::Value::Integer(account.imap_port as i64),
    );
    let _ = crate::config::config_set_value(
        "accounts.smtp_host",
        toml::Value::String(account.smtp_host.clone()),
    );
    let _ = crate::config::config_set_value(
        "accounts.smtp_port",
        toml::Value::Integer(account.smtp_port as i64),
    );
    let _ = crate::config::config_save_file(None);

    crate::event_bus::publish(crate::event_bus::Event::AccountStateChanged {
        account: id,
        connected: true,
    });

    Ok(true)
}

/// 从 Vault 或 TOML 获取账户密码
fn get_account_password(id: &str) -> anyhow::Result<String> {
    let vault = crate::vault::global_vault();
    if vault.is_initialized() {
        match vault.get(&format!("account:{id}:password")) {
            Ok(pw) => return Ok(pw),
            Err(e) => tracing::warn!("Vault 读取密码失败: {e}，回退到 TOML"),
        }
    }
    // 回退：从 TOML 配置读取
    crate::config::config_get_string("accounts.password")
        .ok_or_else(|| anyhow::anyhow!("未找到账户密码"))
}

/// 根据邮箱域名检测提供商
fn detect_provider(email: &str) -> String {
    let domain = email.split('@').nth(1).unwrap_or("").to_lowercase();
    if domain.contains("gmail") {
        "gmail".to_string()
    } else if domain.contains("outlook") || domain.contains("hotmail") {
        "outlook".to_string()
    } else if domain.contains("qq") {
        "qq".to_string()
    } else if domain.contains("163") || domain.contains("126") {
        "163".to_string()
    } else {
        "custom".to_string()
    }
}
