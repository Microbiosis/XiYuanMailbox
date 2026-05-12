// lua_host.rs — Lua 宿主单例（仅用于全局初始化）
//
// 仅 api_init_with_root 使用此单例——设置全局 DATA_ROOT 并触发 VmPool 预热。
// 所有业务 API 调用走 VmPool 瞬态 VM（api.rs → with_vm()）。
//
// 架构约束：
//   - LuaHost 单例仅初始化时访问一次，非 Sync 的 &Lua 不会暴露给多线程。
//   - VM 通过 crate::new_vm() 创建，确保 Lua 业务源码已嵌入 package.preloaded。

use mlua::Lua;
use tracing::{debug, error, info};

/// 全局单例 Lua 宿主
static LUA_HOST: std::sync::OnceLock<LuaHost> = std::sync::OnceLock::new();

pub struct LuaHost {
    lua: Lua,
}

impl LuaHost {
    /// 获取全局单例（仅 api_init_with_root 调用，单线程初始化阶段）
    pub fn global() -> &'static LuaHost {
        LUA_HOST.get_or_init(|| {
            // 使用统一 VM 创建路径（含 Lua 源码嵌入 + ext_mail 加载）
            let lua = crate::new_vm().expect("Failed to create LuaHost VM");

            // 注册 Lua 绘图 API
            crate::canvas_lua::register(&lua).expect("Failed to register canvas Lua API");

            // 启动应用入口（此时仅加载，实际初始化推迟到 api_init_with_root）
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

            // VM 预热池
            match crate::vm_pool::init(5) {
                Ok(()) => info!("VmPool 已预热: 5 个 VM"),
                Err(e) => error!("VmPool 预热失败: {e}"),
            }

            debug!("LuaHost 初始化完成");
            LuaHost { lua }
        })
    }

    /// 初始化应用实例（由 api_init_with_root 调用）
    pub fn init_app(&self, root_path: &str) -> anyhow::Result<()> {
        self.lua.globals().set("_XIYUAN_DATA_ROOT", root_path)?;
        self.lua
            .load(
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

    /// 获取底层 Lua VM 引用（仅初始化阶段使用）
    pub fn lua(&self) -> &Lua {
        &self.lua
    }

    /// 在 Lua VM 中执行脚本并返回字符串结果
    pub fn exec(&self, script: &str) -> anyhow::Result<String> {
        self.lua
            .load(script)
            .eval::<mlua::Value>()
            .map(|v| value_to_string(&v))
            .map_err(|e| {
                error!("Lua exec error: {e}");
                anyhow::anyhow!("{e}")
            })
    }

    /// 执行脚本并获取 JSON 反序列化的结果
    pub fn exec_json<T: serde::de::DeserializeOwned>(&self, script: &str) -> anyhow::Result<T> {
        let json_str = self.exec(script)?;
        Ok(serde_json::from_str(&json_str)?)
    }
}

/// 将 mlua::Value 转为字符串（供 vm_pool、api 等模块使用）
pub fn value_to_string_pub(v: &mlua::Value) -> String {
    value_to_string(v)
}

fn value_to_string(v: &mlua::Value) -> String {
    match v {
        mlua::Value::Nil => "nil".to_string(),
        mlua::Value::Boolean(b) => b.to_string(),
        mlua::Value::Integer(i) => i.to_string(),
        mlua::Value::Number(n) => n.to_string(),
        mlua::Value::String(s) => s.to_string_lossy().to_string(),
        mlua::Value::Table(_) => {
            serde_json::to_string(&mlua_value_to_json(v)).unwrap_or_else(|_| "{}".to_string())
        }
        _ => "null".to_string(),
    }
}

fn mlua_value_to_json(v: &mlua::Value) -> serde_json::Value {
    match v {
        mlua::Value::Nil => serde_json::Value::Null,
        mlua::Value::Boolean(b) => serde_json::Value::Bool(*b),
        mlua::Value::Integer(i) => serde_json::Value::Number((*i).into()),
        mlua::Value::Number(n) => serde_json::Number::from_f64(*n)
            .map(serde_json::Value::Number)
            .unwrap_or(serde_json::Value::Null),
        mlua::Value::String(s) => serde_json::Value::String(s.to_string_lossy().to_string()),
        mlua::Value::Table(t) => {
            let has_key_1: bool = t.contains_key(1).unwrap_or(false);
            if has_key_1 {
                let mut arr = Vec::new();
                for i in 1u32.. {
                    if let Ok(Some(v)) = t.get::<Option<mlua::Value>>(i) {
                        arr.push(mlua_value_to_json(&v));
                    } else {
                        break;
                    }
                }
                serde_json::Value::Array(arr)
            } else {
                let mut obj = serde_json::Map::new();
                let t_clone = t.clone();
                let pairs = t_clone.pairs::<mlua::Value, mlua::Value>();
                for pair in pairs {
                    let Ok((k, v)) = pair else {
                        continue;
                    };
                    let key = match &k {
                        mlua::Value::String(s) => s.to_string_lossy().to_string(),
                        mlua::Value::Integer(i) => i.to_string(),
                        _ => continue,
                    };
                    obj.insert(key, mlua_value_to_json(&v));
                }
                serde_json::Value::Object(obj)
            }
        }
        _ => serde_json::Value::Null,
    }
}
