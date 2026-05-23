// lua_api.rs — mlua 绑定 ext.db
//
// 三个垫片契约:
//   1. Mail::to_lua_table() 字段名与旧 XiYuanDB 查询一致 (定义在 types.rs)
//   2. transaction_batch() 打包为原子写入
//   3. Facet 路径由 search.rs 处理

use mlua::{Error as LuaError, Lua, Table};
use std::sync::Arc;

use crate::storage::search::Searcher;
use crate::storage::store::Store;
use crate::storage::types::{Mail, MailPatch, SearchQuery, SortBy};

pub fn register(lua: &Lua, store: Arc<Store>, searcher: Arc<Searcher>) -> mlua::Result<()> {
    let db = lua.create_table()?;

    {
        let s = store.clone();
        db.set(
            "put_mail",
            lua.create_function(move |_, mail_table: Table| {
                let mail = Mail::from_lua_table(&mail_table)?;
                s.put_mail(mail)
                    .map_err(|e| LuaError::external(e.to_string()))
            })?,
        )?;
    }

    {
        let s = store.clone();
        db.set(
            "put_mail_batch",
            lua.create_function(move |_lua, mails_table: Table| {
                let mut mails = Vec::new();
                for i in 1..=mails_table.len().unwrap_or(0) {
                    mails.push(Mail::from_lua_table(&mails_table.get::<Table>(i)?)?);
                }
                s.put_mail_batch(mails)
                    .map_err(|e| LuaError::external(e.to_string()))
            })?,
        )?;
    }

    {
        let s = store.clone();
        db.set(
            "patch_mail_meta",
            lua.create_function(move |_, (id, patch): (String, Table)| {
                let is_read: Option<bool> = patch.get("is_read").ok();
                let is_starred: Option<bool> = patch.get("is_starred").ok();
                let imap_flags: Option<String> = patch.get("imap_flags").ok();
                let folder: Option<String> = patch.get("folder").ok();
                let tags: Option<Vec<String>> = patch
                    .get::<Option<Table>>("tags")
                    .ok()
                    .flatten()
                    .map(|tbl| {
                        crate::storage::types::lua_table_to_vec::<String>(&tbl).unwrap_or_default()
                    });
                s.patch_mail_meta(MailPatch {
                    id,
                    is_read,
                    is_starred,
                    imap_flags,
                    folder,
                    tags,
                })
                .map_err(|e| LuaError::external(e.to_string()))
            })?,
        )?;
    }

    {
        let s = store.clone();
        db.set(
            "delete_mail",
            lua.create_function(move |_, id: String| {
                s.delete_mail(id)
                    .map_err(|e| LuaError::external(e.to_string()))
            })?,
        )?;
    }

    {
        let se = searcher.clone();
        db.set(
            "search",
            lua.create_function(move |lua, query_table: Table| {
                let query = search_query_from_lua(&query_table)?;
                let result = se
                    .search(&query)
                    .map_err(|e| LuaError::external(e.to_string()))?;
                search_result_to_lua(lua, &result)
            })?,
        )?;
    }

    {
        let s = store.clone();
        db.set(
            "transaction_batch",
            lua.create_function(move |_, cmds: Table| {
                let mut mails = Vec::new();
                for i in 1..=cmds.len().unwrap_or(0) {
                    let cmd: Table = cmds.get(i)?;
                    let cmd_type: String = cmd.get("cmd")?;
                    match cmd_type.as_str() {
                        "put_mail" => {
                            let data: Table = cmd.get("data")?;
                            mails.push(Mail::from_lua_table(&data)?);
                        }
                        other => return Err(LuaError::external(format!("未知事务命令: {other}"))),
                    }
                }
                s.put_mail_batch(mails)
                    .map_err(|e| LuaError::external(e.to_string()))
            })?,
        )?;
    }

    // 搜索历史函数
    crate::storage::search::register_search_functions(lua, &db)?;

    let ext: Table = lua.globals().get("ext")?;
    ext.set("db", db)?;
    Ok(())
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
        tags: t
            .get::<Option<Table>>("tags")
            .ok()
            .flatten()
            .map(|tbl| crate::storage::types::lua_table_to_vec::<String>(&tbl).unwrap_or_default()),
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
        mails_tbl.set(i + 1, mail.to_lua_table(lua)?)?;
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
