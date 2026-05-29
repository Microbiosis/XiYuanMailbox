// api/contact.rs — 联系人管理 API (Flutter → Rust)
//
// 从内存假数据升级为 redb 持久化存储

use crate::storage::{Contact, Store};
use std::sync::Arc;

use super::ContactInfo;

fn ensure_store() -> anyhow::Result<&'static Arc<Store>> {
    super::storage::ensure_store()
}

fn contact_to_info(c: &Contact) -> ContactInfo {
    ContactInfo {
        id: c.id.clone(),
        name: c.name.clone(),
        email: c.email.clone(),
        phone: c.phone.clone(),
        group_name: c.group_name.clone(),
        avatar_url: c.avatar_url.clone(),
    }
}

/// 获取联系人列表（redb 持久化）
pub fn api_contact_fetch_all() -> anyhow::Result<Vec<ContactInfo>> {
    let store = ensure_store()?;
    let contacts = store
        .get_contacts()
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(contacts.iter().map(contact_to_info).collect())
}

/// 添加联系人（写入 redb）
pub fn api_contact_add(
    name: String,
    email: String,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<ContactInfo> {
    let store = ensure_store()?;
    let id = format!(
        "contact-{}",
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap_or_default()
            .as_nanos()
    );
    let contact = Contact {
        id,
        name,
        email,
        phone,
        group_name,
        avatar_url: None,
    };
    store
        .put_contact(&contact)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(contact_to_info(&contact))
}

/// 更新联系人（redb 持久化）
pub fn api_contact_update(
    id: String,
    name: Option<String>,
    email: Option<String>,
    phone: Option<String>,
    group_name: Option<String>,
) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    let contacts = store
        .get_contacts()
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    let existing = contacts
        .iter()
        .find(|c| c.id == id)
        .ok_or_else(|| anyhow::anyhow!("联系人不存在: {id}"))?;

    let mut updated = existing.clone();
    if let Some(n) = name {
        updated.name = n;
    }
    if let Some(e) = email {
        updated.email = e;
    }
    if let Some(p) = phone {
        updated.phone = Some(p);
    }
    if let Some(g) = group_name {
        updated.group_name = Some(g);
    }

    store
        .put_contact(&updated)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}

/// 删除联系人（redb 持久化）
pub fn api_contact_delete(id: String) -> anyhow::Result<bool> {
    let store = ensure_store()?;
    store
        .delete_contact(&id)
        .map_err(|e| anyhow::anyhow!("{e}"))?;
    Ok(true)
}
