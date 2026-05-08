// main.rs — XiYuan Mailbox 独立二进制入口
//
// V3.4.0 "Coral" — Rust 宿主机：
//   1. 环境预检下沉到 Rust（L6 基础层职责）
//   2. SQLite WAL 模式初始化
//   3. Watchdog 心跳监控 Lua VM
//   4. catch_unwind + 崩溃热重启（最多 3 次，指数退避）
//   5. 编译期将全部 Lua 源码嵌入 .exe 数据段

use clap::Parser;
use include_dir::{include_dir, Dir};
use mlua::{Lua, Result as LuaResult};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;
use std::time::Duration;
use tracing::{info, warn, error, debug};
use tracing_subscriber::EnvFilter;

// ═══════════════════════════════════════════════════════════
// 编译期嵌入整个 src/ 目录到二进制数据段
// ═══════════════════════════════════════════════════════════

static LUA_SOURCES: Dir = include_dir!("$CARGO_MANIFEST_DIR/../src");

// ═══════════════════════════════════════════════════════════
// 崩溃恢复配置
// ═══════════════════════════════════════════════════════════

/// 最大热重启次数
const MAX_RESTARTS: u32 = 3;

/// 基础退避时间（秒）
const BACKOFF_BASE_SECS: u64 = 1;

// ═══════════════════════════════════════════════════════════
// CLI 参数
// ═══════════════════════════════════════════════════════════

#[derive(Parser, Debug)]
#[command(name = "XiYuan Mailbox", version = "3.4.0", about = "汐源邮箱 — 潮汐之源，Rust 宿主机")]
struct Args {
    /// 运行模式
    #[arg(short, long, default_value = "tui")]
    mode: String,

    /// GUI 图形界面
    #[arg(long)]
    gui: bool,

    /// TUI 终端界面
    #[arg(long)]
    tui: bool,

    /// CLI 命令行模式
    #[arg(long)]
    cli: bool,

    /// 调试模式
    #[arg(short, long)]
    debug: bool,

    /// 详细输出
    #[arg(short, long)]
    verbose: bool,

    /// 配置文件路径
    #[arg(long)]
    config: Option<String>,

    /// Lua 脚本目录（开发模式，覆盖嵌入的源码）
    #[arg(long)]
    lua_path: Option<String>,
}

// ═══════════════════════════════════════════════════════════
// 启动序列
// ═══════════════════════════════════════════════════════════

fn main() -> anyhow::Result<()> {
    let args = Args::parse();

    // 解析模式（--gui 优先于 -m gui）
    let mode = resolve_mode(&args);

    // 初始化日志
    init_logging(args.debug, args.verbose);

    // 打印启动横幅
    print_banner(mode, args.verbose);

    // ═══════════════════════════════════════════════════════
    // 阶段 0：环境预检（Rust 侧，L6 基础层职责）
    // ═══════════════════════════════════════════════════════
    if let Err(e) = preflight_check() {
        error!("环境预检失败: {}", e);
        return Err(anyhow::anyhow!("环境预检失败: {}", e));
    }

    // ═══════════════════════════════════════════════════════
    // 阶段 1：初始化数据库（WAL 模式 SQLite）
    // ═══════════════════════════════════════════════════════
    let _db = init_database()?;

    // ═══════════════════════════════════════════════════════
    // 阶段 1.5：初始化事件总线
    // ═══════════════════════════════════════════════════════
    xiyuan_core::event_bus::init();
    info!("EventBus 已初始化");

    // ═══════════════════════════════════════════════════════
    // 阶段 2：创建看门狗并启动监控线程
    // ═══════════════════════════════════════════════════════
    let watchdog = Arc::new(xiyuan_core::watchdog::Watchdog::new(
        Duration::from_secs(5),
    ));
    let _monitor_thread = watchdog.start_monitoring();
    info!("Watchdog 已启动 (超时: 5s)");

    // ═══════════════════════════════════════════════════════
    // 阶段 3：崩溃恢复循环 — Lua VM 热重启
    // ═══════════════════════════════════════════════════════
    let mut restart_count: u32 = 0;

    loop {
        // 构建并启动 Lua VM
        let result = catch_unwind(AssertUnwindSafe(|| {
            run_lua_session(&args, &watchdog)
        }));

        match result {
            // 正常完成
            Ok(Ok(())) => {
                info!("Lua 会话正常结束");
                break;
            }

            // Lua 返回错误（非 panic）
            Ok(Err(e)) => {
                error!("Lua 运行错误: {}", e);
                // 非 panic 错误不触发热重启
                break;
            }

            // Lua VM panic — 触发热重启
            Err(panic_payload) => {
                restart_count += 1;
                let msg = panic_message(&panic_payload);
                error!(
                    "Lua VM panic (第 {}/{} 次): {}",
                    restart_count, MAX_RESTARTS, msg
                );

                if restart_count >= MAX_RESTARTS {
                    error!(
                        "已达最大热重启次数 ({})，应用退出",
                        MAX_RESTARTS
                    );
                    watchdog.stop();
                    return Err(anyhow::anyhow!(
                        "Lua VM 反复崩溃 ({} 次)，已达最大重启限制。\n最后 panic: {}",
                        MAX_RESTARTS, msg
                    ));
                }

                // 指数退避: 1s, 2s, 4s
                let backoff = Duration::from_secs(BACKOFF_BASE_SECS << (restart_count - 1));
                warn!(
                    "{} 秒后热重启 Lua VM (退避策略: ×{})...",
                    backoff.as_secs(),
                    1 << (restart_count - 1)
                );
                std::thread::sleep(backoff);

                // 重置看门狗状态
                watchdog.heartbeat();
                info!("Watchdog 已重置，准备热重启");
            }
        }
    }

    // ═══════════════════════════════════════════════════════
    // 阶段 4：清理
    // ═══════════════════════════════════════════════════════
    watchdog.stop();
    info!("XiYuan Mailbox 已安全退出");
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// Lua 会话（在 catch_unwind 中执行）
// ═══════════════════════════════════════════════════════════

fn run_lua_session(args: &Args, watchdog: &Arc<xiyuan_core::watchdog::Watchdog>) -> anyhow::Result<()> {
    // 创建 Lua VM（bundled 模式内嵌 Lua 5.5，无需系统安装 Lua）
    let lua = build_lua_vm(args)?;

    // 加载全部 Lua 模块到 package.preload
    embed_lua_modules(&lua, args)?;

    // 注册 Rust 原生模块（socket/hash/json/tls）
    xiyuan_core::register_modules(&lua)?;

    // 注册看门狗心跳函数到 Lua 全局
    register_watchdog_heartbeat(&lua, Arc::clone(watchdog))?;

    // 执行前心跳
    watchdog.heartbeat();

    // 进入 Lua 主逻辑
    run_lua_entry(&lua, resolve_mode(args), args.config.as_deref(), args.debug)?;

    // 正常退出前心跳
    watchdog.heartbeat();

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 环境预检
// ═══════════════════════════════════════════════════════════

fn preflight_check() -> Result<(), String> {
    use std::path::Path;

    // 必要目录列表
    let required_dirs = [
        ("logs", "日志目录"),
        ("data", "数据目录"),
        ("config", "配置目录"),
    ];

    for (dir, desc) in &required_dirs {
        let path = Path::new(dir);
        if !path.exists() {
            std::fs::create_dir_all(path).map_err(|e| {
                format!("无法创建{} '{}': {}", desc, dir, e)
            })?;
            info!("已创建{}: {}", desc, dir);
        }

        // Windows: 检查目录可写性
        let test_file = path.join(".xiyuan_write_test");
        std::fs::write(&test_file, b"test").map_err(|e| {
            format!("{} '{}' 不可写: {}", desc, dir, e)
        })?;
        let _ = std::fs::remove_file(&test_file);
    }

    debug!("环境预检通过: 所有必要目录就绪且可写");
    Ok(())
}

/// 初始化全局数据库（WAL 模式）
fn init_database() -> anyhow::Result<xiyuan_core::database::Database> {
    let db = xiyuan_core::database::Database::open("data/xiyuan.db")
        .map_err(|e| anyhow::anyhow!("数据库初始化失败: {}", e))?;

    // 创建核心表（如果不存在）
    db.execute(
        "CREATE TABLE IF NOT EXISTS accounts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            email TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            provider TEXT NOT NULL,
            imap_host TEXT,
            imap_port INTEGER,
            smtp_host TEXT,
            smtp_port INTEGER,
            encrypted INTEGER DEFAULT 1,
            created_at TEXT DEFAULT (datetime('now')),
            updated_at TEXT DEFAULT (datetime('now'))
        )",
        &[],
    ).map_err(|e| anyhow::anyhow!("创建 accounts 表失败: {}", e))?;

    db.execute(
        "CREATE TABLE IF NOT EXISTS mail_meta (
            id TEXT PRIMARY KEY,
            account_id INTEGER NOT NULL,
            message_id TEXT,
            folder TEXT NOT NULL DEFAULT 'INBOX',
            subject TEXT NOT NULL DEFAULT '',
            from_addr TEXT NOT NULL DEFAULT '',
            to_addr TEXT NOT NULL DEFAULT '',
            cc_addr TEXT,
            date TEXT,
            size INTEGER DEFAULT 0,
            is_read INTEGER DEFAULT 0,
            is_starred INTEGER DEFAULT 0,
            has_attachments INTEGER DEFAULT 0,
            hash TEXT,
            created_at TEXT DEFAULT (datetime('now')),
            FOREIGN KEY (account_id) REFERENCES accounts(id)
        )",
        &[],
    ).map_err(|e| anyhow::anyhow!("创建 mail_meta 表失败: {}", e))?;

    // 创建索引
    for idx_sql in &[
        "CREATE INDEX IF NOT EXISTS idx_mail_account ON mail_meta(account_id)",
        "CREATE INDEX IF NOT EXISTS idx_mail_folder ON mail_meta(account_id, folder)",
        "CREATE INDEX IF NOT EXISTS idx_mail_date ON mail_meta(date)",
        "CREATE INDEX IF NOT EXISTS idx_mail_unread ON mail_meta(account_id, is_read)",
    ] {
        db.execute(idx_sql, &[])
            .map_err(|e| anyhow::anyhow!("创建索引失败: {}", e))?;
    }

    info!("数据库初始化完成: data/xiyuan.db");

    Ok(db)
}

// ═══════════════════════════════════════════════════════════
// 看门狗心跳注册
// ═══════════════════════════════════════════════════════════

/// 将看门狗心跳函数注入 Lua 全局作用域
/// Lua 侧可通过 xiyuan_heartbeat() 向 Rust 报告存活
fn register_watchdog_heartbeat(
    lua: &Lua,
    wd: Arc<xiyuan_core::watchdog::Watchdog>,
) -> LuaResult<()> {
    lua.globals().set(
        "xiyuan_heartbeat",
        lua.create_function(move |_, (): ()| {
            wd.heartbeat();
            Ok(())
        })?,
    )?;

    debug!("看门狗心跳函数已注册: xiyuan_heartbeat()");
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 日志初始化
// ═══════════════════════════════════════════════════════════

fn init_logging(debug: bool, verbose: bool) {
    let filter = if debug {
        "debug"
    } else if verbose {
        "info,xiyuan=debug"
    } else {
        "info"
    };

    tracing_subscriber::fmt()
        .with_env_filter(EnvFilter::new(filter))
        .with_target(false)
        .with_file(true)
        .with_line_number(true)
        .init();
}

// ═══════════════════════════════════════════════════════════
// Lua VM 构建
// ═══════════════════════════════════════════════════════════

fn build_lua_vm(args: &Args) -> anyhow::Result<Lua> {
    let lua = Lua::new();

    // 注入构建信息
    let globals = lua.globals();
    globals.set("_XIYUAN_BUILD_TYPE", "standalone")?;
    globals.set("_XIYUAN_VERSION", "3.4.0")?;
    globals.set("_XIYUAN_RUNTIME", "Rust")?;

    // 开发模式：允许从文件系统加载 Lua（用于热重载）
    if let Some(ref path) = args.lua_path {
        let package: mlua::Table = globals.get("package")?;
        let current_path: String = package.get("path")?;
        package.set("path", format!("{};{}", path, current_path))?;
        info!("开发模式，Lua 路径: {}", path);
    }

    // GC 初始化（增量模式，降低 pause 时间）
    let _: mlua::Value = lua.load(r#"
        local ok = pcall(collectgarbage, "param", "mode", "incremental")
        pcall(collectgarbage, "param", "stepmul", 300)
        pcall(collectgarbage, "param", "pause", 110)
    "#).eval()?;

    debug!("Lua VM 初始化完成 (增量 GC 模式)");
    Ok(lua)
}

// ═══════════════════════════════════════════════════════════
// 内嵌 Lua 模块加载 — 从二进制数据段直接注入 package.preload
// ═══════════════════════════════════════════════════════════

fn embed_lua_modules(lua: &Lua, args: &Args) -> anyhow::Result<()> {
    let preload: mlua::Table = lua.globals()
        .get::<mlua::Table>("package")?
        .get("preloaded")?;

    let mut count = 0;
    embed_dir(lua, &LUA_SOURCES, "", &preload, &mut count)?;

    info!("已嵌入 {} 个 Lua 模块到 package.preloaded", count);
    debug!("模块将从内存加载，零文件 I/O");
    Ok(())
}

fn embed_dir(
    lua: &Lua,
    dir: &Dir,
    prefix: &str,
    preload: &mlua::Table,
    count: &mut usize,
) -> LuaResult<()> {
    for entry in dir.entries() {
        match entry {
            include_dir::DirEntry::Dir(subdir) => {
                let name = subdir.path().to_string_lossy();
                let new_prefix = if prefix.is_empty() {
                    name.into_owned()
                } else {
                    format!("{}/{}", prefix, name)
                };
                embed_dir(lua, subdir, &new_prefix, preload, count)?;
            }
            include_dir::DirEntry::File(file) => {
                let path = file.path().to_string_lossy();
                if !path.ends_with(".lua") { continue; }

                let module_path = if prefix.is_empty() {
                    path.replace('/', ".").trim_end_matches(".lua").to_string()
                } else {
                    let rel = path.strip_prefix(&format!("{}/", prefix))
                        .unwrap_or(&path);
                    format!("{}.{}", prefix, rel.replace('/', ".").trim_end_matches(".lua"))
                };

                let source = String::from_utf8_lossy(file.contents());
                let source_owned = source.to_string();

                let lua_ref = lua;
                let mod_name = module_path.clone();
                preload.set(
                    module_path.clone(),
                    lua_ref.create_function(move |lua, _: ()| {
                        lua.load(&source_owned).eval::<mlua::Value>()
                            .map_err(|e| {
                                mlua::Error::external(format!(
                                    "module '{}' load error: {}", mod_name, e
                                ))
                            })
                    })?,
                )?;

                *count += 1;
                debug!("  embedded: {}", module_path);
            }
        }
    }
    Ok(())
}

// ═══════════════════════════════════════════════════════════
// Lua 入口执行
// ═══════════════════════════════════════════════════════════

fn run_lua_entry(
    lua: &Lua,
    mode: &str,
    config: Option<&str>,
    debug: bool,
) -> anyhow::Result<()> {
    // 注入启动参数到 Lua 全局
    let globals = lua.globals();
    globals.set("_XIYUAN_MODE", mode)?;
    if let Some(cfg) = config {
        globals.set("_XIYUAN_CONFIG", cfg)?;
    }
    globals.set("_XIYUAN_DEBUG", debug)?;

    // 执行 Lua 入口（注入 Lua 侧周期性心跳调用）
    // debug.sethook 每 2000 条指令触发一次 xiyuan_heartbeat() → Rust Watchdog
    let script = format!(r#"
        -- 周期心跳：每 ~2000 条 Lua 指令向 Rust 看门狗报告存活
        local heartbeat_counter = 0
        debug.sethook(function()
            heartbeat_counter = heartbeat_counter + 1
            if heartbeat_counter % 2000 == 0 then
                pcall(xiyuan_heartbeat)
            end
        end, "l")

        local mode = "{mode}"
        local debug_mode = _XIYUAN_DEBUG
        local config_file = _XIYUAN_CONFIG

        local XiYuanApp = require("xiyan.init")
        local app = XiYuanApp.new({{ gc = nil }})

        local ok, err = app:init({{
            mode = mode,
            debug = debug_mode,
            config_file = config_file,
        }})
        if not ok then error("初始化失败: " .. tostring(err)) end

        app:run()
    "#, mode = mode);

    info!("启动 Lua 应用: mode={}", mode);

    lua.load(&script).exec()?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 工具函数
// ═══════════════════════════════════════════════════════════

fn resolve_mode(args: &Args) -> &str {
    if args.gui { "gui" } else if args.cli { "cli" } else { &args.mode }
}

/// 从 panic payload 中提取可读消息
fn panic_message(payload: &Box<dyn std::any::Any + Send>) -> String {
    if let Some(s) = payload.downcast_ref::<String>() {
        s.clone()
    } else if let Some(s) = payload.downcast_ref::<&str>() {
        s.to_string()
    } else {
        "Unknown panic (type_id may differ)".to_string()
    }
}

fn print_banner(mode: &str, verbose: bool) {
    info!("========================================");
    info!("  XiYuan Mailbox V3.4.0");
    info!("  代号: \"Coral\" (珊瑚)");
    info!("  运行时: Rust 宿主机 + Lua 5.5 逻辑层");
    info!("========================================");
    info!("  模式: {}", mode);
    if verbose {
        info!("  构建: standalone (Lua 5.5 vendored)");
    }
    info!("  看门狗: 已启用 (5s 超时)");
    info!("  热重启: 最多 {} 次", MAX_RESTARTS);
}
