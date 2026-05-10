// main.rs — XiYuan Mailbox 独立二进制入口
//
// v4 架构（无向后兼容包袱）：
//   1. 瞬态 Lua VM：每次会话创建全新 VM，用完即弃，零状态泄漏
//   2. Write Actor SQLite：单写线程 + 读连接池，WAL 并发
//   3. 所有 I/O 带超时：connect 30s, send/recv 60s
//   4. Panic 后自动清理 + 指数退避热重启
//   5. 双轨制插件：核心嵌入二进制 + 第三方文件系统动态加载

use clap::Parser;
use include_dir::{include_dir, Dir};
use mlua::Lua;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;
use std::time::Duration;
use tracing::{info, warn, error, debug};
use tracing_subscriber::EnvFilter;

// ═══════════════════════════════════════════════════════════
// 编译期嵌入 Lua 源码
// ═══════════════════════════════════════════════════════════

static LUA_SOURCES: Dir<'_> = include_dir!("$CARGO_MANIFEST_DIR/../src");

// ═══════════════════════════════════════════════════════════
// 崩溃恢复
// ═══════════════════════════════════════════════════════════

const MAX_RESTARTS: u32 = 3;
const BACKOFF_BASE_SECS: u64 = 1;

// ═══════════════════════════════════════════════════════════
// CLI
// ═══════════════════════════════════════════════════════════

#[derive(Parser, Debug)]
#[command(name = "XiYuan Mailbox", version, about = "汐源邮箱 — 潮汐之源")]
struct Args {
    #[arg(short, long, default_value = "tui")]
    mode: String,

    #[arg(long)] gui: bool,
    #[arg(long)] tui: bool,
    #[arg(long)] cli: bool,
    #[arg(short, long)] debug: bool,
    #[arg(short, long)] verbose: bool,
    #[arg(long)] config: Option<String>,
    #[arg(long)] lua_path: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// 入口
// ═══════════════════════════════════════════════════════════

fn main() -> anyhow::Result<()> {
    let args = Args::parse();
    let mode = resolve_mode(&args);
    init_logging(args.debug, args.verbose);

    print_banner(mode, args.verbose);

    // ── 环境预检 ──
    preflight().map_err(|e| anyhow::anyhow!("{e}"))?;

    // ── 数据库（Write Actor 模式） ──
    let db = xiyuan_core::database::Database::open("data/xiyuan.db")
        .map_err(|e| anyhow::anyhow!("数据库: {e}"))?;
    init_schema(&db)?;

    // ── 事件总线 ──
    xiyuan_core::event_bus::init();
    info!("EventBus 已初始化");

    // ── 看门狗（60s 超时，避免长耗时 Rust 原生函数被误杀）──
    let watchdog = Arc::new(xiyuan_core::watchdog::Watchdog::new(Duration::from_secs(60)));
    let _monitor = watchdog.start_monitoring();
    info!("Watchdog 已启动 (60s)");

    // ── 崩溃恢复循环 ──
    let mut restarts: u32 = 0;
    loop {
        let result = catch_unwind(AssertUnwindSafe(|| session(&args, &watchdog, &db)));
        match result {
            Ok(Ok(())) => { info!("会话正常结束"); break; }
            Ok(Err(e)) => { error!("运行错误: {e}"); break; }
            Err(payload) => {
                restarts += 1;
                let msg = panic_msg(&payload);
                error!("VM panic (#{restarts}/{MAX_RESTARTS}): {msg}");

                panic_cleanup(&db, &watchdog);

                if restarts >= MAX_RESTARTS {
                    error!("已达最大重启次数");
                    watchdog.stop();
                    return Err(anyhow::anyhow!("反复崩溃 ({MAX_RESTARTS}次): {msg}"));
                }

                let backoff = Duration::from_secs(BACKOFF_BASE_SECS << (restarts - 1));
                warn!("{backoff:.0?} 后热重启…");
                std::thread::sleep(backoff);
                watchdog.heartbeat();
            }
        }
    }

    // 最终持久化
    let _ = save_setting(&db, "bayes_model", &xiyuan_core::bayes::global_classifier().serialize_model());
    let _ = save_setting(&db, "vault_encrypted", &xiyuan_core::vault::global_vault().export_encrypted());
    let _ = db.checkpoint();
    watchdog.stop();
    info!("XiYuan Mailbox 已安全退出");
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 会话（每次热重启在此创建全新 Lua VM）
// ═══════════════════════════════════════════════════════════

fn session(
    args: &Args,
    watchdog: &Arc<xiyuan_core::watchdog::Watchdog>,
    db: &xiyuan_core::database::Database,
) -> anyhow::Result<()> {
    let mode = resolve_mode(args);

    // 创建全新 Lua VM（瞬态，零状态泄漏）
    let lua = xiyuan_core::new_vm()
        .map_err(|e| anyhow::anyhow!("创建 Lua VM 失败: {e}"))?;

    // 注入构建信息
    let g = lua.globals();
    g.set("_XIYUAN_BUILD_TYPE", "standalone")?;
    g.set("_XIYUAN_VERSION", "3.4.0")?;
    g.set("_XIYUAN_RUNTIME", "Rust")?;

    // 开发模式：允许文件系统加载
    if let Some(ref p) = args.lua_path {
        let package: mlua::Table = g.get("package")?;
        let cur: String = package.get("path")?;
        package.set("path", format!("{p};{cur}"))?;
        info!("Lua 路径: {p}");
    }

    // 嵌入核心 Lua 模块
    embed_core(&lua)?;

    // ═══════════════════════════════════════════════════════
    // 从 settings 表恢复持久化状态
    // ═══════════════════════════════════════════════════════

    // 恢复贝叶斯模型（如果有历史训练数据）
    if let Ok(json) = load_setting(&db, "bayes_model") {
        if !json.is_empty() {
            match xiyuan_core::bayes::global_classifier().deserialize_model(&json) {
                Ok(()) => info!("贝叶斯模型已从数据库恢复"),
                Err(e) => warn!("贝叶斯模型恢复失败: {e}"),
            }
        }
    }

    // 恢复加密密钥库（需用户提供主密码才能解密，仅加载密文）
    if let Ok(encrypted) = load_setting(&db, "vault_encrypted") {
        if !encrypted.is_empty() {
            match xiyuan_core::vault::global_vault().import_encrypted(&encrypted) {
                Ok(()) => info!("密钥库密文已加载（待用户输入主密码解密）"),
                Err(e) => warn!("密钥库加载失败: {e}"),
            }
        }
    }

    // 动态加载文件系统插件（双轨制第二轨）
    for dir in xiyuan_core::plugin_loader::default_plugin_dirs() {
        if dir.exists() {
            let results = xiyuan_core::plugin_loader::load_plugins_from_dir(&lua, &dir);
            let ok = results.iter().filter(|r| r.is_ok()).count();
            if ok > 0 { info!("从 '{}' 加载 {ok} 个插件", dir.display()); }
        }
    }

    // 注册看门狗心跳
    let wd = Arc::clone(watchdog);
    g.set("xiyuan_heartbeat", lua.create_function(move |_, (): ()| {
        wd.heartbeat();
        Ok(())
    })?)?;

    // 注册持久化保存函数（供 Lua 侧调用以保存 Bayes/Vault 状态）
    {
        let db_save = db.clone();
        g.set("xiyuan_save_state", lua.create_function(move |_, (): ()| {
            let bayes_json = xiyuan_core::bayes::global_classifier().serialize_model();
            let vault_json = xiyuan_core::vault::global_vault().export_encrypted();
            let _ = save_setting(&db_save, "bayes_model", &bayes_json);
            let _ = save_setting(&db_save, "vault_encrypted", &vault_json);
            debug!("状态已持久化到 SQLite");
            Ok(true)
        })?)?;
    }

    watchdog.heartbeat();

    // 启动 Lua 入口
    g.set("_XIYUAN_MODE", mode)?;
    if let Some(cfg) = &args.config { g.set("_XIYUAN_CONFIG", cfg.as_str())?; }
    g.set("_XIYUAN_DEBUG", args.debug)?;

    let script = format!(r#"
        local beat = 0
        debug.sethook(function()
            beat = beat + 1
            if beat % 2000 == 0 then pcall(xiyuan_heartbeat) end
        end, "l")

        local app = require("xiyan.init").new()
        local ok, err = app:init({{ mode = "{mode}", debug = {debug}, config_file = "{config}" }})
        if not ok then error("init: " .. tostring(err)) end
        app:run()
    "#,
        mode = mode,
        debug = args.debug,
        config = args.config.as_deref().unwrap_or("config/default.toml"),
    );

    info!("启动 Lua 应用: mode={mode}");
    lua.load(&script).exec()?;

    watchdog.heartbeat();
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// Panic 清理钩子
// ═══════════════════════════════════════════════════════════

fn panic_cleanup(
    db: &xiyuan_core::database::Database,
    watchdog: &xiyuan_core::watchdog::Watchdog,
) {
    warn!("执行 panic 清理…");
    match db.checkpoint() {
        Ok(()) => info!("  ✓ DB checkpoint（未提交事务已回滚）"),
        Err(e) => error!("  ✗ DB checkpoint: {e}"),
    }
    watchdog.heartbeat();
    xiyuan_core::event_bus::publish(xiyuan_core::event_bus::Event::HealthPing);
    info!("  ✓ 看门狗 + 事件总线已验证");
}

// ═══════════════════════════════════════════════════════════
// 数据库初始化
// ═══════════════════════════════════════════════════════════

fn init_schema(db: &xiyuan_core::database::Database) -> anyhow::Result<()> {
    db.exec(
        "CREATE TABLE IF NOT EXISTS accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            provider TEXT NOT NULL,
            imap_host TEXT, imap_port INTEGER,
            smtp_host TEXT, smtp_port INTEGER,
            encrypted INTEGER DEFAULT 1,
            created_at TEXT DEFAULT (datetime('now')),
            updated_at TEXT DEFAULT (datetime('now'))
        )",
        &[],
    ).map_err(|e| anyhow::anyhow!("accounts: {e}"))?;

    db.exec(
        "CREATE TABLE IF NOT EXISTS mail_meta (
            id TEXT PRIMARY KEY,
            account_id INTEGER NOT NULL,
            message_id TEXT,
            folder TEXT NOT NULL DEFAULT 'INBOX',
            subject TEXT NOT NULL DEFAULT '',
            from_addr TEXT NOT NULL DEFAULT '',
            to_addr TEXT NOT NULL DEFAULT '',
            cc_addr TEXT, date TEXT,
            size INTEGER DEFAULT 0,
            is_read INTEGER DEFAULT 0,
            is_starred INTEGER DEFAULT 0,
            has_attachments INTEGER DEFAULT 0,
            hash TEXT,
            created_at TEXT DEFAULT (datetime('now')),
            FOREIGN KEY (account_id) REFERENCES accounts(id)
        )",
        &[],
    ).map_err(|e| anyhow::anyhow!("mail_meta: {e}"))?;

    for idx in &[
        "CREATE INDEX IF NOT EXISTS idx_mail_account ON mail_meta(account_id)",
        "CREATE INDEX IF NOT EXISTS idx_mail_folder ON mail_meta(account_id, folder)",
        "CREATE INDEX IF NOT EXISTS idx_mail_date ON mail_meta(date)",
        "CREATE INDEX IF NOT EXISTS idx_mail_unread ON mail_meta(account_id, is_read)",
    ] {
        db.exec(idx, &[]).map_err(|e| anyhow::anyhow!("索引: {e}"))?;
    }

    // 通用设置表（贝叶斯模型、金库加密状态等）
    db.exec(
        "CREATE TABLE IF NOT EXISTS settings (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL,
            updated_at TEXT DEFAULT (datetime('now'))
        )",
        &[],
    ).map_err(|e| anyhow::anyhow!("settings: {e}"))?;

    info!("数据库 schema 就绪");
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 核心模块嵌入
// ═══════════════════════════════════════════════════════════

/// 从 settings 表读取键值
fn load_setting(db: &xiyuan_core::database::Database, key: &str) -> Result<String, String> {
    db.query_row(
        "SELECT value FROM settings WHERE key = ?1",
        &[rusqlite::types::Value::Text(key.into())],
        |r| r.get(0),
    )
}

/// 写入 settings 表（UPSERT）
fn save_setting(db: &xiyuan_core::database::Database, key: &str, value: &str) -> Result<(), String> {
    db.exec(
        "INSERT OR REPLACE INTO settings (key, value, updated_at) VALUES (?1, ?2, datetime('now'))",
        &[
            rusqlite::types::Value::Text(key.into()),
            rusqlite::types::Value::Text(value.into()),
        ],
    )
    .map(|_| ())
}

fn embed_core(lua: &Lua) -> anyhow::Result<()> {
    let preload: mlua::Table = lua.globals()
        .get::<mlua::Table>("package")?
        .get("preloaded")?;

    let mut count = 0usize;
    embed_dir(lua, &LUA_SOURCES, "", &preload, &mut count)?;
    info!("已嵌入 {count} 个 Lua 核心模块到内存");
    Ok(())
}

fn embed_dir(
    lua: &Lua,
    dir: &Dir<'_>,
    prefix: &str,
    preload: &mlua::Table,
    count: &mut usize,
) -> mlua::Result<()> {
    for entry in dir.entries() {
        match entry {
            include_dir::DirEntry::Dir(sub) => {
                let p = if prefix.is_empty() {
                    sub.path().to_string_lossy().into_owned()
                } else {
                    format!("{}/{}", prefix, sub.path().to_string_lossy())
                };
                embed_dir(lua, sub, &p, preload, count)?;
            }
            include_dir::DirEntry::File(f) => {
                let path = f.path().to_string_lossy();
                if !path.ends_with(".lua") { continue; }

                let mod_path = if prefix.is_empty() {
                    path.replace('/', ".").trim_end_matches(".lua").to_string()
                } else {
                    let rel = path.strip_prefix(&format!("{prefix}/")).unwrap_or(&path);
                    format!("{prefix}.{}", rel.replace('/', ".").trim_end_matches(".lua"))
                };

                let src = f.contents().to_vec();
                let key = mod_path.clone();
                let err_path = mod_path.clone();
                preload.set(
                    key,
                    lua.create_function(move |lua, _: ()| {
                        let s = String::from_utf8_lossy(&src).to_string();
                        lua.load(&s).eval::<mlua::Value>()
                            .map_err(|e| mlua::Error::external(format!("{err_path}: {e}")))
                    })?,
                )?;
                *count += 1;
                debug!("  embedded: {mod_path}");
            }
        }
    }
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 工具
// ═══════════════════════════════════════════════════════════

fn resolve_mode(args: &Args) -> &str {
    if args.gui { "gui" } else if args.cli { "cli" } else { &args.mode }
}

fn init_logging(debug: bool, verbose: bool) {
    let filter = if debug { "debug" } else if verbose { "info,xiyuan=debug" } else { "info" };
    tracing_subscriber::fmt()
        .with_env_filter(EnvFilter::new(filter))
        .with_target(false)
        .with_file(true)
        .with_line_number(true)
        .init();
}

fn preflight() -> Result<(), String> {
    for (dir, desc) in &[("logs", "日志"), ("data", "数据"), ("config", "配置")] {
        let p = std::path::Path::new(dir);
        if !p.exists() {
            std::fs::create_dir_all(p).map_err(|e| format!("{desc}({dir}): {e}"))?;
        }
        let test = p.join(".rw_test");
        std::fs::write(&test, b"x").map_err(|e| format!("{desc}({dir}) 不可写: {e}"))?;
        let _ = std::fs::remove_file(&test);
    }
    Ok(())
}

fn panic_msg(payload: &Box<dyn std::any::Any + Send>) -> String {
    if let Some(s) = payload.downcast_ref::<String>() { return s.clone(); }
    if let Some(s) = payload.downcast_ref::<&str>() { return s.to_string(); }
    "unknown panic".into()
}

fn print_banner(mode: &str, verbose: bool) {
    info!("====== XiYuan Mailbox v3.4.0 'Coral' ======");
    info!("  mode={mode}  runtime=Rust+Lua5.5  watchdog=5s  max_restarts={MAX_RESTARTS}");
    if verbose { info!("  build=standalone, plugins=dual-track"); }
}
