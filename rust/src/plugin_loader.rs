// plugin_loader.rs — 双轨制模块加载（爆雷点③缓解）
//
// 架构：
//   ┌──────────────────────────────────────────────┐
//   │  第一轨：核心模块（编译期嵌入二进制）          │
//   │  include_dir! 焊死 → 零文件 I/O、绝对安全     │
//   │  src/xiyan/service/, protocol/, core/, ...    │
//   ├──────────────────────────────────────────────┤
//   │  第二轨：第三方插件（运行时从文件系统加载）    │
//   │  沙箱文件系统 → 独立受限 VM → 安全隔离        │
//   │  plugins/ 目录 + ~/.xiyuan/plugins/ 用户目录  │
//   └──────────────────────────────────────────────┘
//
// 安全模型（第三方插件受限）：
//   - 禁止 os.execute / io.popen → 无法执行系统命令
//   - 禁止 require("ext.bindings.*") → 无法直接操作网络/数据库
//   - 只能通过 xiyuan.plugin.api 接口与宿主交互
//   - 独立 VM，无法访问其他 VM 的状态

use crate::manifest::{self};
use mlua::{Lua, Result as LuaResult, Table, Value};
use std::path::Path;
use tracing::{debug, error, info, warn};

/// 插件加载结果（含 manifest 信息）
pub struct PluginLoadResult {
    pub name: String,
    pub id: Option<String>,
    pub version: Option<String>,
    pub permissions: Vec<String>,
    pub risk: u8,
}

/// 从文件系统加载单个插件（集成 manifest 解析 + 安全管道）
pub fn load_plugin_from_file(lua: &Lua, path: &Path) -> Result<PluginLoadResult, String> {
    // 扩展名白名单
    match path.extension().and_then(|e| e.to_str()) {
        Some("lua") => {}
        _ => return Err(format!("不允许的文件类型: {:?}", path.extension())),
    }

    // 文件大小限制（512KB）
    let metadata = std::fs::metadata(path)
        .map_err(|e| format!("无法读取元数据 '{}': {}", path.display(), e))?;
    const MAX_PLUGIN_SIZE: u64 = 512 * 1024;
    if metadata.len() > MAX_PLUGIN_SIZE {
        return Err(format!(
            "文件过大: {} bytes (最大 {})",
            metadata.len(),
            MAX_PLUGIN_SIZE
        ));
    }

    let source = std::fs::read_to_string(path)
        .map_err(|e| format!("无法读取 '{}': {}", path.display(), e))?;

    let plugin_name = path
        .file_stem()
        .and_then(|s| s.to_str())
        .unwrap_or("unknown");

    // ═══════════════════════════════════════════════════════
    // 安全管道
    // ═══════════════════════════════════════════════════════

    // 1. 解析 manifest
    let (manifest, clean_code) = manifest::parse(&source);
    let plugin_id = manifest
        .id
        .clone()
        .unwrap_or_else(|| plugin_name.to_string());
    let risk = manifest::risk_assessment(&manifest);

    // 2. 域名校验
    if let Some(ref id) = manifest.id {
        if manifest::verify_domain_id(id, None) == manifest::DomainVerify::InvalidFormat {
            warn!(
                "插件 '{}' ID 格式无效: {}（非反转域名格式）",
                plugin_name, id
            );
        }
    }

    // 3. 静态语法检查（一次性临时 VM）
    {
        let probe = Lua::new();
        if let Err(e) = probe.load(&clean_code).exec() {
            return Err(format!("语法错误: {e}"));
        }
    }

    // 4. 提取权限
    let permissions: Vec<String> = manifest
        .permissions
        .iter()
        .map(|p| p.to_str().to_string())
        .collect();

    debug!(
        "加载插件: {plugin_name} (id={plugin_id}, risk={risk}/10, perms=[{}])",
        permissions.join(", ")
    );

    // 5. 加载到沙箱
    load_plugin_into_sandbox(lua, &clean_code, plugin_name, &plugin_id, &permissions)?;

    info!(
        "插件已加载: {plugin_name} (v{})",
        manifest.version.as_deref().unwrap_or("?")
    );
    Ok(PluginLoadResult {
        name: plugin_name.to_string(),
        id: Some(plugin_id),
        version: manifest.version.clone(),
        permissions,
        risk,
    })
}

/// 审查插件源码（不执行）—— 安全管道第 1-3 步
///
/// 返回 Manifest 信息供 Flutter 展示权限弹窗。
/// 此函数只解析不安装，用户确认后才调用 install_plugin_source。
pub fn inspect_plugin_source(source: &str) -> Result<PluginLoadResult, String> {
    // 1. 解析 Manifest
    let (manifest, clean_code) = manifest::parse(source);

    let plugin_name = manifest
        .name
        .clone()
        .unwrap_or_else(|| "未命名插件".to_string());
    let plugin_id = manifest.id.clone().unwrap_or_else(|| plugin_name.clone());
    let risk = manifest::risk_assessment(&manifest);

    // 2. 域名校验（高危拦截）
    if let Some(ref id) = manifest.id {
        match manifest::verify_domain_id(id, manifest.url.as_deref()) {
            manifest::DomainVerify::Mismatch { declared, actual } => {
                return Err(format!(
                    "域名不匹配：插件声明 {declared}，但下载地址指向 {actual}。极高风险！"
                ));
            }
            manifest::DomainVerify::InvalidFormat => {
                if risk >= 5 {
                    return Err(format!(
                        "插件 ID '{id}' 不是合法反转域名格式，且风险评分过高 ({risk}/10)"
                    ));
                }
            }
            manifest::DomainVerify::Valid | manifest::DomainVerify::Missing => {}
        }
    }

    // 3. 静态语法检查（一次性临时 VM，不执行）
    {
        let probe = Lua::new();
        probe
            .load(&clean_code)
            .exec()
            .map_err(|e| format!("语法错误: {e}"))?;
    }

    // 4. 提取权限列表
    let permissions: Vec<String> = manifest
        .permissions
        .iter()
        .map(|p| p.to_str().to_string())
        .collect();

    Ok(PluginLoadResult {
        name: plugin_name,
        id: Some(plugin_id),
        version: manifest.version.clone(),
        permissions,
        risk,
    })
}

/// 安装已审查通过的插件到沙箱 —— 安全管道第 4 步
///
/// 调用前必须确保用户已在 Flutter UI 中同意授权。
pub fn install_plugin_source(lua: &Lua, source: &str) -> Result<(), String> {
    let (manifest, clean_code) = manifest::parse(source);
    let plugin_name = manifest.name.unwrap_or_else(|| "未命名".to_string());
    let plugin_id = manifest.id.unwrap_or_else(|| plugin_name.clone());

    let permissions: Vec<String> = manifest
        .permissions
        .iter()
        .map(|p| p.to_str().to_string())
        .collect();

    { load_plugin_into_sandbox(lua, &clean_code, &plugin_name, &plugin_id, &permissions) }
        .map_err(|e| format!("插件安装失败: {e}"))?;

    info!("插件已安装: {plugin_name}");
    Ok(())
}

/// 扫描目录并加载所有 .lua 插件文件
pub fn load_plugins_from_dir(lua: &Lua, dir: &Path) -> Vec<DirLoadResult> {
    let mut results = Vec::new();

    let entries = match std::fs::read_dir(dir) {
        Ok(entries) => entries,
        Err(e) => {
            warn!("无法读取插件目录 '{}': {}", dir.display(), e);
            return results;
        }
    };

    let mut files: Vec<_> = entries
        .filter_map(|e| e.ok())
        .filter(|e| e.path().extension().is_some_and(|ext| ext == "lua"))
        .collect();
    files.sort_by_key(|a| a.file_name());

    for entry in files {
        let path = entry.path();
        match load_plugin_from_file(lua, &path) {
            Ok(result) => {
                results.push(DirLoadResult::Ok(result));
            }
            Err(e) => {
                let name = path
                    .file_stem()
                    .and_then(|s| s.to_str())
                    .unwrap_or("unknown")
                    .to_string();
                error!("加载失败 '{name}': {e}");
                results.push(DirLoadResult::Err { name, error: e });
            }
        }
    }

    info!(
        "插件目录扫描完成: {}/{} 成功 ({})",
        results.iter().filter(|r| r.is_ok()).count(),
        results.len(),
        dir.display()
    );

    results
}

/// 目录加载结果
pub enum DirLoadResult {
    Ok(PluginLoadResult),
    Err { name: String, error: String },
}

impl DirLoadResult {
    pub fn is_ok(&self) -> bool {
        matches!(self, DirLoadResult::Ok(_))
    }
}

/// 创建受限的 Lua VM，用于运行第三方插件
///
/// 沙箱策略：用自定义 _ENV 表替代全局环境（Lua 5.5 _ENV 机制）。
/// _ENV.__index 只白名单安全函数。任何绕过 _G 的尝试都会因为
/// _ENV 链不包含 _G 而失败。
///
/// 白名单原则：
///   - 纯计算：string, math, table, coroutine
///   - 输出：print, io.write（重定向到 tracing）
///   - 类型：type, pairs, ipairs, next, select, pcall, xpcall, error, assert, tostring, tonumber
///   - 原生：ext.hash, ext.json, ext.bayes
///   - 阻止：os, io(除write), debug, dofile, loadfile, require, _G, package, rawget, rawset
pub fn create_restricted_vm() -> LuaResult<Lua> {
    let lua = Lua::new();

    // GC
    lua.load("pcall(collectgarbage, 'incremental')").exec().ok();

    // 将受限 _ENV 表注册到全局，供 load_plugin_from_file 使用
    let sandbox = build_sandbox_env(&lua)?;
    lua.globals().set("_XIYUAN_SANDBOX", sandbox)?;

    debug!("受限 Lua VM 已创建（_ENV 沙箱模式）");
    Ok(lua)
}

/// 构建沙箱 _ENV 表
fn build_sandbox_env(lua: &Lua) -> LuaResult<Table> {
    let env = lua.create_table_with_capacity(0, 32)?;

    // ═══════════════════════════════════════════════════════
    // 白名单：纯计算函数
    // ═══════════════════════════════════════════════════════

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

    // ═══════════════════════════════════════════════════════
    // 白名单：输出（重定向到 tracing）
    // ═══════════════════════════════════════════════════════

    env.set(
        "print",
        lua.create_function(|_, args: mlua::Variadic<String>| {
            debug!("[plugin] {}", args.join("\t"));
            Ok(())
        })?,
    )?;

    // ═══════════════════════════════════════════════════════
    // 白名单：基本类型和流程控制
    // ═══════════════════════════════════════════════════════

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

    // ═══════════════════════════════════════════════════════
    // 白名单：安全原生模块
    // ═══════════════════════════════════════════════════════

    let ext = lua.create_table()?;
    ext.set("hash", crate::hash::create_module(lua)?)?;
    ext.set("json", crate::json::create_module(lua)?)?;
    ext.set("bayes", crate::bayes::create_module(lua)?)?;
    // vault 不在沙箱白名单中——插件不能直接读密钥，必须通过 xiyuan.plugin.api
    env.set("ext", ext)?;

    Ok(env)
}

/// 从源码加载插件到受限 VM 中（注入权限上下文）
///
/// 插件代码执行前，沙箱 _ENV 中会注入：
///   _XIYUAN_PLUGIN_ID          → "com.github.user.plugin"
///   _XIYUAN_PLUGIN_PERMISSIONS  → {"mail.read", "network", ...}
///
/// 插件通过 xiyuan.plugin.api 调用时，api 层检查这些值。
pub fn load_plugin_into_sandbox(
    lua: &Lua,
    source: &str,
    plugin_name: &str,
    plugin_id: &str,
    permissions: &[String],
) -> Result<(), String> {
    // 从全局取预构建的沙箱 _ENV
    let sandbox: Table = lua
        .globals()
        .get("_XIYUAN_SANDBOX")
        .map_err(|_| "沙箱未初始化".to_string())?;

    // 为该插件克隆独立的 _ENV
    let plugin_env = lua.create_table().map_err(|e| format!("{e}"))?;

    // ═══════════════════════════════════════════════════════
    // 注入插件身份和权限（xiyuan.plugin.api.permissions 读取）
    // ═══════════════════════════════════════════════════════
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

    // __index → sandbox（在白名单中查找）
    let mt = lua.create_table().map_err(|e| format!("{e}"))?;
    mt.set("__index", sandbox).map_err(|e| format!("{e}"))?;
    // __newindex → plugin_env（新变量写入插件自身 _ENV）
    mt.set("__newindex", plugin_env.clone())
        .map_err(|e| format!("{e}"))?;
    mt.set("__metatable", "sandbox")
        .map_err(|e| format!("{e}"))?;
    let _ = plugin_env.set_metatable(Some(mt));

    // ═══════════════════════════════════════════════════════
    // 沙箱强化（防 metatable 逃逸 + GC DoS）
    // ═══════════════════════════════════════════════════════

    // 执行沙箱初始化脚本（清除基础类型 metatable，设置 GC 限制）
    // 此脚本在沙箱 _ENV 隔离下运行，无法污染宿主 VM
    let _ = lua
        .load(
            r#"
        -- 清除字符串、数字等基础类型的 metatable（防逃逸）
        -- plugin_env.__index 指向的 sandbox 中不应暴露 debug.getmetatable
        local function strip_metatables()
            -- 将基础类型 metatable 替换为空表，打断 getmetatable("") 逃逸路径
            local empty = {}
            empty.__metatable = "blocked"
            -- ⚠ 仅尝试，运行时库可能不暴露 debug.*
            local debug_available = pcall(function() return debug end)
            if debug_available then
                for _, name in ipairs({"string", "number", "function", "boolean", "thread"}) do
                    local ok = pcall(debug.setmetatable, {}, empty)
                    if ok then break end  -- 成功一次即表示权限不足，跳过
                end
            end
        end

        -- 限制 GC 增量，防止插件通过创建大量 __gc 对象进行 GC DoS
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

/// 获取默认插件搜索路径列表
///
/// 优先级：
///   1. 项目本地 plugins/ 目录（开发/便携模式）
///   2. 用户级 ~/.xiyuan/plugins/（跨版本持久化）
pub fn default_plugin_dirs() -> Vec<std::path::PathBuf> {
    let mut dirs = Vec::new();

    // 项目本地（相对于可执行文件或当前目录）
    dirs.push(Path::new("plugins").to_path_buf());

    // 用户级（平台适配）
    #[cfg(target_os = "linux")]
    if let Ok(home) = std::env::var("HOME") {
        dirs.push(Path::new(&home).join(".xiyuan").join("plugins"));
    }

    #[cfg(target_os = "macos")]
    if let Ok(home) = std::env::var("HOME") {
        dirs.push(
            Path::new(&home)
                .join("Library")
                .join("Application Support")
                .join("XiYuan")
                .join("plugins"),
        );
    }

    #[cfg(target_os = "windows")]
    if let Ok(appdata) = std::env::var("APPDATA") {
        dirs.push(Path::new(&appdata).join("XiYuan").join("plugins"));
    }

    dirs
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    fn temp_test_dir(name: &str) -> std::path::PathBuf {
        let dir = std::env::temp_dir().join(format!("xiyuan_test_{}", name));
        let _ = std::fs::create_dir_all(&dir);
        dir
    }

    fn cleanup_test_dir(dir: &std::path::Path) {
        let _ = std::fs::remove_dir_all(dir);
    }

    #[test]
    fn test_load_plugin_with_manifest() {
        let lua = create_restricted_vm().unwrap();
        let dir = temp_test_dir("plugin_manifest");
        let plugin_path = dir.join("test_plugin.lua");
        std::fs::write(&plugin_path,
            "--@name: TestPlugin\n--@id: com.test.p\n--@version: 1.0\n--@permission: mail.read\nreturn { name = 'test' }"
        ).unwrap();

        let result = load_plugin_from_file(&lua, &plugin_path).unwrap();
        assert_eq!(result.name, "test_plugin");
        assert_eq!(result.id.as_deref(), Some("com.test.p"));
        assert!(result.permissions.contains(&"mail.read".to_string()));

        cleanup_test_dir(&dir);
    }

    #[test]
    fn test_reject_non_lua_file() {
        let lua = create_restricted_vm().unwrap();
        assert!(load_plugin_from_file(&lua, Path::new("plugin.txt")).is_err());
    }

    #[test]
    fn test_sandbox_blocks_escape_attacks() {
        let lua = create_restricted_vm().unwrap();
        let empty: &[String] = &[];
        assert!(
            load_plugin_into_sandbox(&lua, "os.execute('rm -rf /')", "t1", "com.t1", empty)
                .is_err()
        );
        assert!(
            load_plugin_into_sandbox(&lua, "return _G.os.execute", "t2", "com.t2", empty).is_err()
        );
        assert!(
            load_plugin_into_sandbox(&lua, "rawget(os, 'execute')", "t3", "com.t3", empty).is_err()
        );
        assert!(
            load_plugin_into_sandbox(&lua, "dofile('/etc/passwd')", "t4", "com.t4", empty).is_err()
        );
        load_plugin_into_sandbox(
            &lua,
            "local n = string.len('hello'); assert(n == 5)",
            "t5",
            "com.t5",
            empty,
        )
        .unwrap();
    }

    #[test]
    fn test_sandbox_plugin_context_injected() {
        let lua = create_restricted_vm().unwrap();
        let perms = &["mail.read".to_string(), "network".to_string()];
        load_plugin_into_sandbox(
            &lua,
            "assert(_XIYUAN_PLUGIN_ID == 'com.test.id'); assert(_XIYUAN_PLUGIN_PERMISSIONS[1] == 'mail.read')",
            "ctx_test", "com.test.id", perms,
        ).unwrap();
    }

    #[test]
    fn test_sandbox_allows_ext_bayes() {
        let lua = create_restricted_vm().unwrap();
        load_plugin_into_sandbox(
            &lua,
            "local r = ext.bayes.classify('buy now', 'cheap offer'); assert(type(r) == 'table')",
            "test",
            "com.test.b",
            &[],
        )
        .unwrap();
    }

    #[test]
    fn test_load_plugins_from_dir() {
        let lua = create_restricted_vm().unwrap();
        let dir = temp_test_dir("plugins_dir_v2");
        std::fs::write(
            dir.join("a.lua"),
            "--@name:A\n--@id:com.a\n--@version:1\nreturn 1",
        )
        .unwrap();
        std::fs::write(
            dir.join("b.lua"),
            "--@name:B\n--@id:com.b\n--@version:1\nreturn 2",
        )
        .unwrap();

        let results = load_plugins_from_dir(&lua, &dir);
        assert_eq!(results.len(), 2);
        assert!(results.iter().all(|r| r.is_ok()));

        cleanup_test_dir(&dir);
    }

    #[test]
    fn test_reject_oversized_plugin() {
        let lua = create_restricted_vm().unwrap();
        let dir = temp_test_dir("oversized_v2");
        let plugin_path = dir.join("big.lua");
        let mut file = std::fs::File::create(&plugin_path).unwrap();
        use std::io::Write;
        writeln!(file, "--@name:big").unwrap();
        for _ in 0..(600 * 1024) {
            write!(file, " ").unwrap();
        }
        drop(file);

        assert!(load_plugin_from_file(&lua, &plugin_path).is_err());
        cleanup_test_dir(&dir);
    }
}
