// lua_api.rs — mlua 绑定 ext.db
//
// 三个垫片契约:
//   1. mail_to_lua_table() 字段名与旧 XiYuanDB 查询一致
//   2. transaction_batch() 打包为原子写入
//   3. Facet 路径由 search.rs 处理

use mlua::{Lua, Table, Error as LuaError, FromLua};
use std::sync::Arc;

use crate::storage::store::Store;
use crate::storage::search::Searcher;
use crate::storage::types::{Mail, Attachment, SearchQuery, SortBy, MailPatch};

fn lua_table_to_vec<T: FromLua>(tbl: &Table) -> mlua::Result<Vec<T>> {
    let mut v = Vec::new();
    for i in 1..=tbl.len().unwrap_or(0) {
        if let Ok(val) = tbl.get::<T>(i) { v.push(val); }
    }
    Ok(v)
}

pub fn register(lua: &Lua, store: Arc<Store>, searcher: Arc<Searcher>) -> mlua::Result<()> {
    let db = lua.create_table()?;

    {
        let s = store.clone();
        db.set("put_mail", lua.create_function(move |_, mail_table: Table| {
            let mail = mail_from_lua_table(&mail_table)?;
            s.put_mail(mail).map_err(|e| LuaError::external(e.to_string()))
        })?)?;
    }

    {
        let s = store.clone();
        db.set("put_mail_batch", lua.create_function(move |_, mails_table: Table| {
            let mails = batch_from_lua_table(&mails_table)?;
            s.put_mail_batch(mails).map_err(|e| LuaError::external(e.to_string()))
        })?)?;
    }

    {
        let s = store.clone();
        db.set("patch_mail_meta", lua.create_function(move |_, (id, patch): (String, Table)| {
            let is_read: Option<bool> = patch.get("is_read").ok();
            let is_starred: Option<bool> = patch.get("is_starred").ok();
            let imap_flags: Option<String> = patch.get("imap_flags").ok();
            let folder: Option<String> = patch.get("folder").ok();
            let tags: Option<Vec<String>> = {
                let t: Option<Table> = patch.get("tags").ok();
                t.map(|tbl| lua_table_to_vec(&tbl).unwrap_or_default())
            };
            s.patch_mail_meta(MailPatch { id, is_read, is_starred, imap_flags, folder, tags })
                .map_err(|e| LuaError::external(e.to_string()))
        })?)?;
    }

    {
        let s = store.clone();
        db.set("delete_mail", lua.create_function(move |_, id: String| {
            s.delete_mail(id).map_err(|e| LuaError::external(e.to_string()))
        })?)?;
    }

    {
        let se = searcher.clone();
        db.set("search", lua.create_function(move |lua, query_table: Table| {
            let query = search_query_from_lua(&query_table)?;
            let result = se.search(&query)
                .map_err(|e| LuaError::external(e.to_string()))?;
            search_result_to_lua(lua, &result)
        })?)?;
    }

    {
        let s = store.clone();
        db.set("transaction_batch", lua.create_function(move |_, cmds: Table| {
            let mut mails = Vec::new();
            for i in 1..=cmds.len().unwrap_or(0) {
                let cmd: Table = cmds.get(i)?;
                let cmd_type: String = cmd.get("cmd")?;
                match cmd_type.as_str() {
                    "put_mail" => {
                        let data: Table = cmd.get("data")?;
                        mails.push(mail_from_lua_table(&data)?);
                    }
                    other => return Err(LuaError::external(format!("未知事务命令: {other}"))),
                }
            }
            s.put_mail_batch(mails).map_err(|e| LuaError::external(e.to_string()))
        })?)?;
    }

    let ext: Table = lua.globals().get("ext")?;
    ext.set("db", db)?;
    Ok(())
}

// ── 契约一: 结果集对齐 ──
// 字段名必须与旧 XiYuanDB 返回完全一致: from_field, subject_field 等

pub fn mail_to_lua_table(lua: &Lua, mail: &Mail) -> mlua::Result<Table> {
    let t = lua.create_table()?;

    t.set("id", mail.id.as_str())?;
    t.set("message_id", mail.message_id.as_str())?;
    t.set("account_id", mail.account_id.as_str())?;
    t.set("folder", mail.folder.as_str())?;
    t.set("from_field", mail.from_field.as_str())?;
    t.set("to_field", mail.to_field.as_str())?;
    t.set("cc_field", mail.cc_field.as_str())?;
    t.set("subject_field", mail.subject_field.as_str())?;
    t.set("body_html", mail.body_html.as_str())?;
    t.set("body_text", mail.body_text.as_str())?;
    t.set("date", mail.date.as_str())?;
    t.set("size", mail.size)?;
    t.set("is_read", mail.is_read)?;
    t.set("is_starred", mail.is_starred)?;
    t.set("has_attachments", mail.has_attachments)?;

    let tags_tbl = lua.create_table_with_capacity(mail.tags.len(), 0)?;
    for (i, tag) in mail.tags.iter().enumerate() {
        tags_tbl.set(i + 1, tag.as_str())?;
    }
    t.set("tags", tags_tbl)?;

    t.set("uid", mail.uid)?;
    t.set("uid_validity", mail.uid_validity)?;
    t.set("imap_flags", mail.imap_flags.as_str())?;

    let att_tbl = lua.create_table_with_capacity(mail.attachments.len(), 0)?;
    for (i, att) in mail.attachments.iter().enumerate() {
        let row = lua.create_table()?;
        row.set("filename", att.filename.as_str())?;
        row.set("mime_type", att.mime_type.as_str())?;
        row.set("size", att.size)?;
        row.set("content_id", att.content_id.as_str())?;
        att_tbl.set(i + 1, row)?;
    }
    t.set("attachments", att_tbl)?;

    Ok(t)
}

fn mail_from_lua_table(t: &Table) -> mlua::Result<Mail> {
    let tags = {
        let tbl: Option<Table> = t.get("tags").ok();
        tbl.map(|tbl| lua_table_to_vec(&tbl).unwrap_or_default()).unwrap_or_default()
    };

    let attachments = {
        let tbl: Option<Table> = t.get("attachments").ok();
        match tbl {
            Some(tbl) => {
                let mut v = Vec::new();
                for i in 1..=tbl.len().unwrap_or(0) {
                    if let Ok(row) = tbl.get::<Table>(i) {
                        v.push(Attachment {
                            filename: row.get("filename").unwrap_or_default(),
                            mime_type: row.get("mime_type").unwrap_or_default(),
                            size: row.get("size").unwrap_or(0),
                            content_id: row.get("content_id").unwrap_or_default(),
                        });
                    }
                }
                v
            }
            None => Vec::new(),
        }
    };

    Ok(Mail {
        id: t.get("id").unwrap_or_default(),
        message_id: t.get("message_id").unwrap_or_default(),
        account_id: t.get("account_id").unwrap_or_default(),
        folder: t.get("folder").unwrap_or_else(|_| "INBOX".into()),
        uid: t.get("uid").unwrap_or(0),
        uid_validity: t.get("uid_validity").unwrap_or(0),
        imap_flags: t.get("imap_flags").unwrap_or_default(),
        from_field: t.get("from_field").unwrap_or_default(),
        to_field: t.get("to_field").unwrap_or_default(),
        cc_field: t.get("cc_field").unwrap_or_default(),
        subject_field: t.get("subject_field").unwrap_or_default(),
        body_html: t.get("body_html").unwrap_or_default(),
        body_text: t.get("body_text").unwrap_or_default(),
        date: t.get("date").unwrap_or_default(),
        size: t.get("size").unwrap_or(0),
        is_read: t.get("is_read").unwrap_or(false),
        is_starred: t.get("is_starred").unwrap_or(false),
        has_attachments: t.get("has_attachments").unwrap_or(false),
        tags,
        attachments,
    })
}

fn batch_from_lua_table(t: &Table) -> mlua::Result<Vec<Mail>> {
    let mut mails = Vec::new();
    for i in 1..=t.len().unwrap_or(0) {
        mails.push(mail_from_lua_table(&t.get::<Table>(i)?)?);
    }
    Ok(mails)
}

fn search_query_from_lua(t: &Table) -> mlua::Result<SearchQuery> {
    let sort_by: String = t.get("sort_by").unwrap_or_else(|_| "date_desc".into());
    Ok(SearchQuery {
        text: t.get("text").ok(),
        folder: t.get("folder").ok(),
        account_id: t.get("account_id").ok(),
        is_read: t.get("is_read").ok(),
        is_starred: t.get("is_starred").ok(),
        has_attachments: t.get("has_attachments").ok(),
        tags: {
            let tags_tbl: Option<Table> = t.get("tags").ok();
            tags_tbl.map(|tbl| lua_table_to_vec(&tbl).unwrap_or_default())
        },
        date_from: t.get("date_from").ok(),
        date_to: t.get("date_to").ok(),
        limit: t.get("limit").unwrap_or(50),
        offset: t.get("offset").unwrap_or(0),
        sort_by: match sort_by.as_str() {
            "date_asc" => SortBy::DateAsc,
            "relevance" => SortBy::Relevance,
            _ => SortBy::DateDesc,
        },
    })
}

fn search_result_to_lua(lua: &Lua, r: &crate::storage::types::SearchResult) -> mlua::Result<Table> {
    let t = lua.create_table()?;

    let mails_tbl = lua.create_table_with_capacity(r.mails.len(), 0)?;
    for (i, mail) in r.mails.iter().enumerate() {
        mails_tbl.set(i + 1, mail_to_lua_table(lua, mail)?)?;
    }
    t.set("mails", mails_tbl)?;

    let hl_tbl = lua.create_table_with_capacity(r.highlights.len(), 0)?;
    for (i, hl) in r.highlights.iter().enumerate() {
        hl_tbl.set(i + 1, hl.as_str())?;
    }
    t.set("highlights", hl_tbl)?;

    t.set("total", r.total)?;
    Ok(t)
}
