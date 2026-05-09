// lua_host.rs — Lua 5.5 沙箱线程
//
// Lua 运行在独立线程中，通过 channel 接收命令、返回结果。
// Lua 被隔离在沙箱内：它不知道 Flutter 的存在，不访问 UI 句柄。

use anyhow;
use mlua::Lua;
use std::sync::OnceLock;
use tracing::{debug, error, info};

/// 全局单例 Lua 宿主
static LUA_HOST: OnceLock<LuaHost> = OnceLock::new();

/// Lua 沙箱线程
pub struct LuaHost {
    lua: Lua,
    /// channel 发送端（预留双向通信）
    #[allow(dead_code)]
    sender: crossbeam::channel::Sender<String>,
}

impl LuaHost {
    /// 获取全局单例（初始化时调用一次）
    pub fn global() -> &'static LuaHost {
        LUA_HOST.get_or_init(|| {
            let lua = Lua::new();

            // 注册 Rust 原生模块
            crate::register_modules(&lua)
                .expect("Failed to register Rust modules in Lua VM");

            // 注册 Lua 绘图 API（painter.* 方法集）
            crate::canvas_lua::register(&lua)
                .expect("Failed to register canvas Lua API");

            // 初始化 GC
            lua.load(r#"
                pcall(collectgarbage, "param", "mode", "incremental")
                pcall(collectgarbage, "param", "stepmul", 300)
                pcall(collectgarbage, "param", "pause", 110)
                pcall(collectgarbage, "collect")
            "#).exec().ok();

            // 加载核心 Lua 模块
            // （独立二进制模式下，模块通过 include_dir 嵌入并注入 package.preloaded）
            lua.load(r#"
                local ok = pcall(require, "xiyan.init")
                if not ok then
                    -- 轻量模式：只加载核心，不启动完整 App
                    print("[LuaHost] 轻量模式：核心模块已加载")
                end
            "#).exec().ok();

            // 加载 ext_mail.lua 适配层 — 用 Lua 实现覆盖 Rust 占位函数
            // api.rs 调用的 ext.mail_list / ext.mail_get 等从此由 Lua 侧提供服务
            match lua.load(include_str!("ext_mail.lua")).exec() {
                Ok(_) => debug!("ext_mail.lua 适配层已加载，ext.mail_* 函数已注册"),
                Err(e) => debug!("ext_mail.lua 加载失败（将使用 Rust 占位）: {}", e),
            }

            let (tx, _rx) = crossbeam::channel::unbounded();

            // VM 预热池 — 5 个预挂载 VM，微秒级借用/归还
            match crate::vm_pool::init(5) {
                Ok(()) => info!("VM 预热池已就绪: 5 个 VM"),
                Err(e) => error!("VM 预热池初始化失败: {e}"),
            }

            debug!("LuaHost 沙箱线程已启动");

            LuaHost { lua, sender: tx }
        })
    }

    /// 获取底层 Lua VM 引用
    pub fn lua(&self) -> &Lua {
        &self.lua
    }

    /// 在 Lua VM 中执行脚本并返回字符串结果
    pub fn exec(&self, script: &str) -> anyhow::Result<String> {
        self.lua
            .load(script)
            .eval::<mlua::Value>()
            .map(|v| value_to_string_pub(&v))
            .map_err(|e| {
                error!("Lua exec error: {}", e);
                anyhow::anyhow!("{}", e)
            })
    }

    /// 执行脚本并获取 JSON 反序列化的结果
    pub fn exec_json<T: serde::de::DeserializeOwned>(&self, script: &str) -> anyhow::Result<T> {
        let json_str = self.exec(script)?;
        Ok(serde_json::from_str(&json_str)?)
    }
}

/// 将 mlua::Value 转为字符串（供 vm_pool 等模块使用）
pub fn value_to_string_pub(v: &mlua::Value) -> String {
    match v {
        mlua::Value::Nil => "nil".to_string(),
        mlua::Value::Boolean(b) => b.to_string(),
        mlua::Value::Integer(i) => i.to_string(),
        mlua::Value::Number(n) => n.to_string(),
        mlua::Value::String(s) => s.to_string_lossy().to_string(),
        mlua::Value::Table(_) => {
            // 简化的表序列化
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
        mlua::Value::Number(n) => {
            serde_json::Number::from_f64(*n)
                .map(serde_json::Value::Number)
                .unwrap_or(serde_json::Value::Null)
        }
        mlua::Value::String(s) => {
            serde_json::Value::String(s.to_string_lossy().to_string())
        }
        mlua::Value::Table(t) => {
            // 检测数组 vs 对象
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
                    let Ok((k, v)) = pair else { continue; };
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
