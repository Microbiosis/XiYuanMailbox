// main.rs — XiYuan Mailbox 独立二进制入口
//
// v5 架构（无向后兼容包袱）：
//   1. Write Actor redb：单写线程 + Arc<Database> MVCC 读事务
//   2. 所有 I/O 带超时：connect 30s, send/recv 60s
//   3. Panic 后自动清理 + 指数退避热重启

use clap::Parser;
use std::panic::{AssertUnwindSafe, catch_unwind};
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
    #[arg(long, default_value = ".")]
    data_root: String,
}

// ═══════════════════════════════════════════════════════════
// 入口
// ═══════════════════════════════════════════════════════════

fn main() -> anyhow::Result<()> {
    let args = Args::parse();
    let mode = resolve_mode(&args);
    init_logging(args.debug, args.verbose);

    print_banner(mode, args.verbose);

    // ── 初始化数据根路径（CLI 模式默认 CWD，可通过 --data-root 覆盖） ──
    // Flutter 模式由 api_init_with_root 设置，此处仅在二进制模式生效
    let _ = xiyuan_core::paths::set_data_root(&args.data_root);

    // ── 环境预检 ──
    preflight().map_err(|e| anyhow::anyhow!("{e}"))?;

    // ── 破坏性变更: 旧 v3.4.0 SQLite 数据库重命名为 .bak ──
    let data_dir = xiyuan_core::paths::data_dir();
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
        xiyuan_core::storage::Store::open(&data_dir)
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
    xiyuan_core::api::storage::api_storage_set_engine(store.clone(), searcher_global);

    // ── 安全哨兵初始化 ──
    xiyuan_core::sentinel::init_sentinel(store.redb().clone());
    info!("Sentinel 已初始化");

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
// 会话
// ═══════════════════════════════════════════════════════════

fn session(
    args: &Args,
    watchdog: &Arc<xiyuan_core::watchdog::Watchdog>,
    store: &Arc<xiyuan_core::storage::Store>,
) -> anyhow::Result<()> {
    let mode = resolve_mode(args);

    // ═══════════════════════════════════════════════════════
    // 从 settings 表恢复持久化状态（纯 Rust）
    // ═══════════════════════════════════════════════════════

    // 恢复贝叶斯模型（如果有历史训练数据）
    if let Some(json) = store.get_setting("bayes_model").ok().flatten()
        && !json.is_empty()
    {
        match xiyuan_core::bayes::global_classifier().deserialize_model(&json) {
            Ok(()) => info!("贝叶斯模型已从数据库恢复"),
            Err(e) => warn!("贝叶斯模型恢复失败: {e}"),
        }
    }

    // 恢复加密密钥库（需用户提供主密码才能解密，仅加载密文）
    if let Some(encrypted) = store.get_setting("vault_encrypted").ok().flatten()
        && !encrypted.is_empty()
    {
        match xiyuan_core::vault::global_vault().import_encrypted(&encrypted) {
            Ok(()) => info!("密钥库密文已加载（待用户输入主密码解密）"),
            Err(e) => warn!("密钥库加载失败: {e}"),
        }
    }

    info!("纯 Rust 模式: mode={mode}");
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
    // 通过 paths 模块派生，禁止硬编码 "logs"/"data"/"config"
    let dirs: [(std::path::PathBuf, &str); 3] = [
        (xiyuan_core::paths::logs_dir(), "日志"),
        (xiyuan_core::paths::data_dir(), "数据"),
        (xiyuan_core::paths::config_dir(), "配置"),
    ];
    for (p, desc) in &dirs {
        if !p.exists() {
            xiyuan_core::platform::fs::secure_mkdir(p)
                .map_err(|e| format!("{desc}({}): {e}", p.display()))?;
        }
        let test = p.join(".rw_test");
        std::fs::write(&test, b"x").map_err(|e| format!("{desc}({}) 不可写: {e}", p.display()))?;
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
    info!(
        "====== XiYuan Mailbox v{} 'Pearl' ======",
        env!("CARGO_PKG_VERSION")
    );
    info!("  mode={mode}  runtime=Rust  watchdog=60s  max_restarts={MAX_RESTARTS}");
    if verbose {
        info!("  build=standalone, plugins=dual-track");
    }
}
