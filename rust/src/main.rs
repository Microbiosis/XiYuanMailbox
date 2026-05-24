// main.rs — XiYuan Mailbox 独立二进制入口
//
// v5 架构（无向后兼容包袱）：
//   1. 瞬态 Lua VM：每次会话创建全新 VM，用完即弃，零状态泄漏
//   2. Write Actor redb：单写线程 + Arc<Database> MVCC 读事务
//   3. 所有 I/O 带超时：connect 30s, send/recv 60s
//   4. Panic 后自动清理 + 指数退避热重启
//   5. 双轨制插件：核心嵌入二进制 + 第三方文件系统动态加载

use clap::Parser;
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::Arc;
use std::time::Duration;
use tracing::{error, info, warn};
use tracing_subscriber::EnvFilter;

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

    #[arg(long)]
    gui: bool,
    #[arg(long)]
    tui: bool,
    #[arg(long)]
    cli: bool,
    #[arg(short, long)]
    debug: bool,
    #[arg(short, long)]
    verbose: bool,
    #[arg(long)]
    config: Option<String>,
    #[arg(long)]
    lua_path: Option<String>,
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

    // ── 破坏性变更: 旧 v3.4.0 SQLite 数据库重命名为 .bak ──
    let data_dir = std::path::Path::new("data");
    for (old_name, bak_suffix) in &[
        ("xiyuan.db", "xiyuan.db.v340.bak"),
        ("xiyuan_index.db", "xiyuan_index.db.v340.bak"),
    ] {
        let old = data_dir.join(old_name);
        let bak = data_dir.join(bak_suffix);
        match std::fs::rename(&old, &bak) {
            Ok(()) => info!("旧数据库已重命名: {} → {}", old.display(), bak.display()),
            Err(e) if e.kind() == std::io::ErrorKind::NotFound => { /* 文件不存在，跳过 */ }
            Err(e) => return Err(anyhow::anyhow!("无法重命名旧数据库 {old_name}: {e}")),
        }
    }

    // ── 双核存储引擎 (redb + Tantivy) ──
    let store = Arc::new(
        xiyuan_core::storage::Store::open(data_dir)
            .map_err(|e| anyhow::anyhow!("存储引擎初始化失败: {e}"))?,
    );
    // 注入全局句柄，使 api 直通轨 API 共享同一引擎
    let searcher_global = Arc::new(
        xiyuan_core::storage::Searcher::open(
            &data_dir.join("xiyuan_index"),
            store.redb().clone(),
            store.schema.clone(),
        )
        .map_err(|e| anyhow::anyhow!("搜索引擎初始化失败: {e}"))?,
    );
    xiyuan_core::api::api_storage_set_engine(store.clone(), searcher_global);

    // ── 事件总线 ──
    xiyuan_core::event_bus::init();
    info!("EventBus 已初始化");

    // ── 看门狗（60s 超时，避免长耗时 Rust 原生函数被误杀）──
    let watchdog = Arc::new(xiyuan_core::watchdog::Watchdog::new(Duration::from_secs(
        60,
    )));
    let _monitor = watchdog.start_monitoring();
    info!("Watchdog 已启动 (60s)");

    // ── 崩溃恢复循环 ──
    let mut restarts: u32 = 0;
    loop {
        let result = catch_unwind(AssertUnwindSafe(|| session(&args, &watchdog, &store)));
        match result {
            Ok(Ok(())) => {
                info!("会话正常结束");
                break;
            }
            Ok(Err(e)) => {
                error!("运行错误: {e}");
                break;
            }
            Err(payload) => {
                restarts += 1;
                let msg = panic_msg(&payload);
                error!("VM panic (#{restarts}/{MAX_RESTARTS}): {msg}");

                panic_cleanup(&watchdog);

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
    let _ = store.set_setting(
        "bayes_model",
        &xiyuan_core::bayes::global_classifier().serialize_model(),
    );
    let _ = store.set_setting(
        "vault_encrypted",
        &xiyuan_core::vault::global_vault().export_encrypted(),
    );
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
    store: &Arc<xiyuan_core::storage::Store>,
) -> anyhow::Result<()> {
    let mode = resolve_mode(args);

    // 创建全新 Lua VM（瞬态，零状态泄漏）
    let lua = xiyuan_core::new_vm().map_err(|e| anyhow::anyhow!("创建 Lua VM 失败: {e}"))?;

    // ── 注册 ext.db ──
    let searcher = Arc::new(
        xiyuan_core::storage::Searcher::open(
            &std::path::Path::new("data").join("xiyuan_index"),
            store.redb().clone(),
            store.schema.clone(),
        )
        .map_err(|e| anyhow::anyhow!("搜索引擎: {e}"))?,
    );
    xiyuan_core::storage::lua_api::register(&lua, store.clone(), searcher)
        .map_err(|e| anyhow::anyhow!("ext.db 注册失败: {e}"))?;
    info!("ext.db 已注册到 Lua VM");

    // 注入构建信息
    let g = lua.globals();
    g.set("_XIYUAN_BUILD_TYPE", "standalone")?;
    g.set("_XIYUAN_VERSION", env!("CARGO_PKG_VERSION"))?;
    g.set("_XIYUAN_RUNTIME", "Rust")?;

    // 开发模式：允许文件系统加载
    if let Some(ref p) = args.lua_path {
        let package: mlua::Table = g.get("package")?;
        let cur: String = package.get("path")?;
        package.set("path", format!("{p};{cur}"))?;
        info!("Lua 路径: {p}");
    }

    // 核心 Lua 模块已在 xiyuan_core::new_vm() 中自动嵌入

    // 注册事件总线 Lua 绑定（仅会话 VM，VmPool VM 不需要）
    xiyuan_core::event_lua::register(&lua).map_err(|e| anyhow::anyhow!("事件总线注册失败: {e}"))?;

    // ═══════════════════════════════════════════════════════
    // 从 settings 表恢复持久化状态
    // ═══════════════════════════════════════════════════════

    // 恢复贝叶斯模型（如果有历史训练数据）
    if let Some(json) = store.get_setting("bayes_model").ok().flatten() {
        if !json.is_empty() {
            match xiyuan_core::bayes::global_classifier().deserialize_model(&json) {
                Ok(()) => info!("贝叶斯模型已从数据库恢复"),
                Err(e) => warn!("贝叶斯模型恢复失败: {e}"),
            }
        }
    }

    // 恢复加密密钥库（需用户提供主密码才能解密，仅加载密文）
    if let Some(encrypted) = store.get_setting("vault_encrypted").ok().flatten() {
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
            if ok > 0 {
                info!("从 '{}' 加载 {ok} 个插件", dir.display());
            }
        }
    }

    // 注册看门狗心跳
    let wd = Arc::clone(watchdog);
    g.set(
        "xiyuan_heartbeat",
        lua.create_function(move |_, (): ()| {
            wd.heartbeat();
            Ok(())
        })?,
    )?;

    // 注册持久化保存函数（供 Lua 侧调用以保存 Bayes/Vault 状态）
    {
        let store_save = store.clone();
        g.set(
            "xiyuan_save_state",
            lua.create_function(move |_, (): ()| {
                let bayes_json = xiyuan_core::bayes::global_classifier().serialize_model();
                let vault_json = xiyuan_core::vault::global_vault().export_encrypted();
                let _ = store_save.set_setting("bayes_model", &bayes_json);
                let _ = store_save.set_setting("vault_encrypted", &vault_json);
                Ok(true)
            })?,
        )?;
    }

    watchdog.heartbeat();

    // 启动 Lua 入口
    g.set("_XIYUAN_MODE", mode)?;
    if let Some(cfg) = &args.config {
        g.set("_XIYUAN_CONFIG", cfg.as_str())?;
    }
    g.set("_XIYUAN_DEBUG", args.debug)?;

    let script = format!(
        r#"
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

fn panic_cleanup(watchdog: &xiyuan_core::watchdog::Watchdog) {
    warn!("执行 panic 清理…");
    watchdog.heartbeat();
    xiyuan_core::event_bus::publish(xiyuan_core::event_bus::Event::HealthPing);
    info!("  ✓ 看门狗 + 事件总线已验证");
}

// ═══════════════════════════════════════════════════════════
// 工具
// ═══════════════════════════════════════════════════════════

fn resolve_mode(args: &Args) -> &str {
    if args.gui {
        "gui"
    } else if args.cli {
        "cli"
    } else {
        &args.mode
    }
}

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
    if let Some(s) = payload.downcast_ref::<String>() {
        return s.clone();
    }
    if let Some(s) = payload.downcast_ref::<&str>() {
        return s.to_string();
    }
    "unknown panic".into()
}

fn print_banner(mode: &str, verbose: bool) {
    info!("====== XiYuan Mailbox v{} 'Pearl' ======", env!("CARGO_PKG_VERSION"));
    info!("  mode={mode}  runtime=Rust+Lua5.5  watchdog=60s  max_restarts={MAX_RESTARTS}");
    if verbose {
        info!("  build=standalone, plugins=dual-track");
    }
}
