// lua_host.rs — Lua 宿主单例（纯配置，操作借 VmPool 瞬态 VM）
//
// 仅 api_init_with_root 使用此单例——设置全局 DATA_ROOT 并触发 VmPool 预热。
// 所有业务 API 调用走 VmPool 瞬态 VM（api/mod.rs → with_vm()）。
//
// V3.4.1: 不再持有独立 VM。init、exec 等操作从 VmPool 借 VM，用完归还。
// 这消除了之前 LuaHost VM + VmPool VM ×5 的冗余。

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
    /// 从 VmPool 借 VM 执行初始化，用完归还。
    pub fn init_app(&self, root_path: &str) -> anyhow::Result<()> {
        let pool = crate::vm_pool::global();
        let guard = pool.acquire();
        let lua = guard.lua();

        lua.globals().set("_XIYUAN_DATA_ROOT", root_path)?;

        // 加载核心模块入口
        lua.load(
            r#"
            local ok, init = pcall(require, "xiyan.init")
            if ok then
                _XIYUAN_INIT = init
            else
                print("[LuaHost] 核心加载失败: " .. tostring(init))
            end
        "#,
        )
        .exec()
        .ok();

        lua.load(
            r#"
            if _XIYUAN_INIT then
                local app = _XIYUAN_INIT.new()
                local ok, err = app:init({
                    mode = "cli",
                    debug = true,
                    config_file = _XIYUAN_DATA_ROOT .. "/config/default.toml"
                })
                if ok then
                    print("[LuaHost] 应用已初始化: " .. _XIYUAN_DATA_ROOT)
                else
                    print("[LuaHost] 应用初始化失败: " .. tostring(err))
                end
            end
        "#,
        )
        .exec()?;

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
