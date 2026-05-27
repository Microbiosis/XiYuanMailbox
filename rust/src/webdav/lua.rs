// Lua 绑定：ext.webdav.*

use mlua::{Lua, Result as LuaResult, Table};
use std::path::Path;
use std::sync::OnceLock;
use std::time::Duration;
use tracing::info;

use super::client::WebDavClient;

static WEBDAV_CLIENT: OnceLock<tokio::sync::Mutex<Option<WebDavClient>>> = OnceLock::new();

const IO_TIMEOUT: Duration = Duration::from_secs(60);
const SYNC_TIMEOUT: Duration = Duration::from_secs(300);

fn get_client() -> Option<&'static tokio::sync::Mutex<Option<WebDavClient>>> {
    WEBDAV_CLIENT.get()
}

pub fn create_module(lua: &Lua) -> LuaResult<Table> {
    let m = lua.create_table_with_capacity(0, 6)?;

    // webdav.connect(url, username, password) → true/false
    m.set(
        "connect",
        lua.create_function(move |_, (url, user, pass): (String, String, String)| {
            let client = WebDavClient::new(&url, &user, &pass).map_err(mlua::Error::external)?;

            let cell = WEBDAV_CLIENT.get_or_init(|| tokio::sync::Mutex::new(None));
            let rt = tokio::runtime::Handle::current();
            rt.block_on(tokio::time::timeout(IO_TIMEOUT, async { *cell.lock().await = Some(client) }))
                .map_err(|_| mlua::Error::external("WebDAV 连接超时"))?;

            info!("WebDAV 已连接: {url}");
            Ok(true)
        })?,
    )?;

    // webdav.put(remote_path, content) → true
    m.set(
        "put",
        lua.create_function(move |_, (path, data): (String, mlua::String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let bytes = data.as_bytes().to_vec();
            rt.block_on(tokio::time::timeout(IO_TIMEOUT, async {
                let guard = cell.lock().await;
                match guard.as_ref() {
                    Some(c) => c.put(&path, &bytes).await,
                    None => Err("未连接".into()),
                }
            }))
            .map_err(|_| mlua::Error::external("WebDAV PUT 超时"))?
            .map_err(mlua::Error::external)?;
            Ok(true)
        })?,
    )?;

    // webdav.get(remote_path) → content
    m.set(
        "get",
        lua.create_function(move |lua, path: String| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let data = rt
                .block_on(tokio::time::timeout(IO_TIMEOUT, async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.get(&path).await,
                        None => Err("未连接".into()),
                    }
                }))
                .map_err(|_| mlua::Error::external("WebDAV GET 超时"))?
                .map_err(mlua::Error::external)?;
            lua.create_string(&data).map(mlua::Value::String)
        })?,
    )?;

    // webdav.list(remote_dir) → { {name, is_dir, size}, ... }
    m.set(
        "list",
        lua.create_function(move |lua, path: String| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let entries = rt
                .block_on(tokio::time::timeout(IO_TIMEOUT, async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.list(&path).await,
                        None => Err("未连接".into()),
                    }
                }))
                .map_err(|_| mlua::Error::external("WebDAV LIST 超时"))?
                .map_err(mlua::Error::external)?;

            let t = lua.create_table_with_capacity(entries.len(), 0)?;
            for (i, e) in entries.iter().enumerate() {
                let row = lua.create_table()?;
                row.set("name", e.name.as_str())?;
                row.set("is_dir", e.is_directory)?;
                row.set("size", e.size)?;
                t.set(i as i32 + 1, row)?;
            }
            Ok(t)
        })?,
    )?;

    // webdav.sync_push(local_dir, remote_dir) → synced_count
    m.set(
        "sync_push",
        lua.create_function(move |_, (local, remote): (String, String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let n = rt
                .block_on(tokio::time::timeout(SYNC_TIMEOUT, async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.sync_dir_push(Path::new(&local), &remote).await,
                        None => Err("未连接".into()),
                    }
                }))
                .map_err(|_| mlua::Error::external("WebDAV sync_push 超时"))?
                .map_err(mlua::Error::external)?;
            Ok(n as i64)
        })?,
    )?;

    // webdav.sync_pull(remote_dir, local_dir) → synced_count
    m.set(
        "sync_pull",
        lua.create_function(move |_, (remote, local): (String, String)| {
            let cell = get_client().ok_or(mlua::Error::external("未连接"))?;
            let rt = tokio::runtime::Handle::current();
            let n = rt
                .block_on(tokio::time::timeout(SYNC_TIMEOUT, async {
                    let guard = cell.lock().await;
                    match guard.as_ref() {
                        Some(c) => c.sync_dir_pull(&remote, Path::new(&local)).await,
                        None => Err("未连接".into()),
                    }
                }))
                .map_err(|_| mlua::Error::external("WebDAV sync_pull 超时"))?
                .map_err(mlua::Error::external)?;
            Ok(n as i64)
        })?,
    )?;

    Ok(m)
}
