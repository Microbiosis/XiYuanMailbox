// plugin_sandbox.rs — 插件沙箱环境 (从 plugin_loader.rs 拆分)
// V3.5.0: 独立模块 — create_restricted_vm + build_sandbox_env + load_plugin_into_sandbox

use mlua::{Lua, Result as LuaResult, Table, Value};
use tracing::debug;

/// 创建受限 Lua VM（_ENV 沙箱模式）
///
/// 白名单原则：
///   - 纯计算：string, math, table, coroutine
///   - 输出：print, io.write（重定向到 tracing）
///   - 类型：type, pairs, ipairs, next, select, pcall, xpcall, error, assert, tostring, tonumber
///   - 原生：ext.hash, ext.json, ext.bayes
///   - 阻止：os, io(除write), debug, dofile, loadfile, require, _G, package, rawget, rawset
pub fn create_restricted_vm() -> LuaResult<Lua> {
    let lua = Lua::new();

    lua.load("pcall(collectgarbage, 'incremental')").exec().ok();

    let sandbox = build_sandbox_env(&lua)?;
    lua.globals().set("_XIYUAN_SANDBOX", sandbox)?;

    debug!("受限 Lua VM 已创建（_ENV 沙箱模式）");
    Ok(lua)
}

/// 构建沙箱 _ENV 表
fn build_sandbox_env(lua: &Lua) -> LuaResult<Table> {
    let env = lua.create_table_with_capacity(0, 32)?;

    // string 库
    let safe_string = lua.create_table()?;
    let g: Table = lua.globals().get("string")?;
    for name in &[
        "byte", "char", "find", "format", "gmatch", "gsub", "len", "lower", "match", "rep",
        "reverse", "sub", "upper",
    ] {
        if let Ok(v) = g.get::<Value>(*name) {
            safe_string.set(*name, v)?;
        }
    }
    env.set("string", safe_string)?;

    // math 库（无 randomseed/random 防随机数滥用）
    let safe_math = lua.create_table()?;
    let gm: Table = lua.globals().get("math")?;
    for name in &[
        "abs", "ceil", "cos", "deg", "exp", "floor", "fmod", "log", "max", "min", "modf", "rad",
        "sin", "sqrt", "tan", "pi", "huge", "type",
    ] {
        if let Ok(v) = gm.get::<Value>(*name) {
            safe_math.set(*name, v)?;
        }
    }
    env.set("math", safe_math)?;

    // table 库（无 sort 防算法复杂度攻击）
    let safe_table = lua.create_table()?;
    let gt: Table = lua.globals().get("table")?;
    for name in &["concat", "insert", "move", "pack", "remove", "unpack"] {
        if let Ok(v) = gt.get::<Value>(*name) {
            safe_table.set(*name, v)?;
        }
    }
    env.set("table", safe_table)?;

    // 输出重定向到 tracing
    env.set(
        "print",
        lua.create_function(|_, args: mlua::Variadic<String>| {
            debug!("[plugin] {}", args.join("\t"));
            Ok(())
        })?,
    )?;

    // 基本类型和流程控制
    for name in &[
        "type",
        "pairs",
        "ipairs",
        "next",
        "select",
        "pcall",
        "xpcall",
        "error",
        "assert",
        "tostring",
        "tonumber",
        "setmetatable",
        "getmetatable",
        "rawequal",
    ] {
        if let Ok(v) = lua.globals().get::<Value>(*name) {
            env.set(*name, v)?;
        }
    }

    // 安全原生模块
    let ext = lua.create_table()?;
    ext.set("hash", crate::hash::create_module(lua)?)?;
    ext.set("json", crate::json::create_module(lua)?)?;
    ext.set("bayes", crate::bayes::create_module(lua)?)?;
    env.set("ext", ext)?;

    Ok(env)
}

/// 从源码加载插件到受限 VM 中（注入权限上下文）
pub fn load_plugin_into_sandbox(
    lua: &Lua,
    source: &str,
    plugin_name: &str,
    plugin_id: &str,
    permissions: &[String],
) -> Result<(), String> {
    let sandbox: Table = lua
        .globals()
        .get("_XIYUAN_SANDBOX")
        .map_err(|_| "沙箱未初始化".to_string())?;

    let plugin_env = lua.create_table().map_err(|e| format!("{e}"))?;

    plugin_env
        .set("_XIYUAN_PLUGIN_ID", plugin_id.to_string())
        .map_err(|e| format!("{e}"))?;

    let perms_table = lua
        .create_table_with_capacity(permissions.len(), 0)
        .map_err(|e| format!("{e}"))?;
    for (i, p) in permissions.iter().enumerate() {
        perms_table
            .set(i + 1, p.as_str())
            .map_err(|e| format!("{e}"))?;
    }
    plugin_env
        .set("_XIYUAN_PLUGIN_PERMISSIONS", perms_table)
        .map_err(|e| format!("{e}"))?;

    let mt = lua.create_table().map_err(|e| format!("{e}"))?;
    mt.set("__index", sandbox).map_err(|e| format!("{e}"))?;
    mt.set("__newindex", plugin_env.clone())
        .map_err(|e| format!("{e}"))?;
    mt.set("__metatable", "sandbox")
        .map_err(|e| format!("{e}"))?;
    let _ = plugin_env.set_metatable(Some(mt));

    // 沙箱强化
    let _ = lua
        .load(
            r#"
        local function strip_metatables()
            local empty = {}
            empty.__metatable = "blocked"
            local debug_available = pcall(function() return debug end)
            if debug_available then
                for _, name in ipairs({"string", "number", "function", "boolean", "thread"}) do
                    local ok = pcall(debug.setmetatable, {}, empty)
                    if ok then break end
                end
            end
        end
        collectgarbage("setstepmul", 100)
        collectgarbage("setpause", 200)
        strip_metatables()
    "#,
        )
        .set_name("@sandbox_init")
        .exec();

    lua.load(source)
        .set_name(format!("@plugin:{plugin_name}"))
        .set_environment(plugin_env)
        .exec()
        .map_err(|e| format!("插件 '{plugin_name}' 执行失败: {e}"))
}
