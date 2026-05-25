// lua_host.rs — Lua 宿主单例（纯配置，操作借 VmPool 瞬态 VM）
//
// V3.5.2: init_app 已重写为纯 Rust 初始化，跳过 init.lua。
// 从 Rust config 模块读取账户配置，直接注入 ACTIVE_ACCOUNT 全局。
// 所有业务 API 调用走 VmPool 瞬态 VM（api/mod.rs → with_vm()）。

use tracing::{debug, error, info};

/// 全局单例 Lua 宿主（仅保存初始化状态，不持有 VM）
static LUA_HOST: std::sync::OnceLock<LuaHost> = std::sync::OnceLock::new();

pub struct LuaHost;

impl LuaHost {
    /// 获取全局单例（仅 api_init_with_root 调用，单线程初始化阶段）
    pub fn global() -> &'static LuaHost {
        LUA_HOST.get_or_init(|| {
            // 预热 VM 池（5 个 VM，含 Lua 源码嵌入 + ext_mail 加载）
            match crate::vm_pool::init(5) {
                Ok(()) => info!("VmPool 已预热: 5 个 VM"),
                Err(e) => error!("VmPool 预热失败: {e}"),
            }

            debug!("LuaHost 初始化完成（无独立 VM）");
            LuaHost
        })
    }

    /// 初始化应用实例（由 api_init_with_root 调用）
    ///
    /// V3.5.2: 纯 Rust 初始化，跳过 init.lua（已删除的 XiYuanLog/Config/EventBus 不再阻塞）。
    /// 从 Rust config 模块读取账户配置，直接注入 ACTIVE_ACCOUNT 全局。
    pub fn init_app(&self, root_path: &str) -> anyhow::Result<()> {
        // 注入 DATA_ROOT 到 VmPool 所有 VM
        let pool = crate::vm_pool::global();
        let guard = pool.acquire();
        let lua = guard.lua();
        lua.globals().set("_XIYUAN_DATA_ROOT", root_path)?;
        drop(guard); // 归还 VM

        // 从 Rust config 加载配置文件
        let config_path = format!("{}/config/default.toml", root_path);
        if let Err(e) = crate::config::config_load_file(&config_path) {
            tracing::warn!("配置加载失败 (使用默认值): {e}");
        }

        // 从配置读取账户信息，注入 ACTIVE_ACCOUNT
        let email = crate::config::config_get_string("accounts.email")
            .or_else(|| crate::config::config_get_string("account.email"))
            .unwrap_or_default();
        let provider = crate::config::config_get_string("accounts.provider")
            .or_else(|| crate::config::config_get_string("account.provider"))
            .unwrap_or_else(|| "unknown".to_string());
        let name = crate::config::config_get_string("accounts.display_name")
            .or_else(|| crate::config::config_get_string("account.name"))
            .unwrap_or_default();

        if !email.is_empty() {
            let acct_json = serde_json::json!({
                "email": email,
                "provider": provider,
                "name": name,
            });
            let json_str = acct_json.to_string();
            let _ = crate::api::ACTIVE_ACCOUNT.set(json_str.clone());
            // 同时注入到 VmPool 所有 VM 的 Lua 全局表
            let guard = pool.acquire();
            let lua = guard.lua();
            let _ = lua.globals().set("_XIYUAN_ACTIVE_ACCOUNT", json_str.as_str());
            info!("活跃账户已注入: {email} ({provider})");
        } else {
            info!("未配置账户（使用默认值）");
        }

        info!("应用初始化完成 (纯 Rust, 跳过 init.lua)");
        Ok(())
    }

    /// 在瞬态 VM 中执行脚本并返回字符串结果
    pub fn exec(&self, script: &str) -> anyhow::Result<String> {
        let pool = crate::vm_pool::global();
        let guard = pool.acquire();
        guard.exec(script)
    }

    /// 执行脚本并获取 JSON 反序列化的结果
    pub fn exec_json<T: serde::de::DeserializeOwned>(&self, script: &str) -> anyhow::Result<T> {
        let json_str = self.exec(script)?;
        Ok(serde_json::from_str(&json_str)?)
    }
}
