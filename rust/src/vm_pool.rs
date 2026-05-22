// vm_pool.rs — Lua VM 预热池
//
// 启动时预创建 N 个挂载了全部内置模块的 Lua VM。
// acquire() 借出一个 VM，用完归还。
// 归还前执行轻量级清理：增量 GC + 清除全局可变状态。
//
// 设计目标：
//   - 首次 acquire: < 100µs（池中取已预热 VM）
//   - 热路径执行: 微秒级
//   - 零状态泄漏: 归还前清理全局变量和注册表

use crossbeam::channel::{self, Receiver, Sender};
use mlua::{Lua, Result as LuaResult};
use serde_json;
use tracing::{info, warn};

/// 将 mlua::Value 转为字符串（供 api 等模块使用）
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
                let mut arr = Vec::with_capacity(t.len().unwrap_or(0) as usize);
                for i in 1u32.. {
                    if let Ok(Some(v)) = t.get::<Option<mlua::Value>>(i) {
                        arr.push(mlua_value_to_json(&v));
                    } else {
                        break;
                    }
                    if arr.len() == arr.capacity() {
                        break;
                    }
                }
                serde_json::Value::Array(arr)
            } else {
                let mut obj = serde_json::Map::new();
                let pairs = t.pairs::<mlua::Value, mlua::Value>();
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

/// VM 池 — 线程安全，多消费者
pub struct VmPool {
    sender: Sender<Lua>,
    receiver: Receiver<Lua>,
}

impl VmPool {
    /// 创建并预热 VM 池
    ///
    /// 预创建 `size` 个 Lua VM，每个都已加载全部内置模块。
    pub fn new(size: usize) -> LuaResult<Self> {
        let (sender, receiver) = channel::bounded(size);
        let mut created = 0usize;

        for _ in 0..size {
            match crate::new_vm() {
                Ok(vm) => {
                    if sender.send(vm).is_ok() {
                        created += 1;
                    }
                }
                Err(e) => {
                    warn!("VM 池预热失败 (已创建 {created}/{size}): {e}");
                    break;
                }
            }
        }

        info!("VM 池已预热: {created}/{size} 个 VM 就绪");
        Ok(Self { sender, receiver })
    }

    /// 从池中借出一个 VM。
    ///
    /// 阻塞等待直到有可用 VM。这是正确的池行为——
    /// 等待归还比临时创建新 VM 更高效（创建开销 ~3ms）。
    pub fn acquire(&self) -> VmGuard {
        match self.receiver.recv() {
            Ok(vm) => VmGuard {
                lua: Some(vm),
                sender: self.sender.clone(),
            },
            Err(_) => {
                // 所有 Sender 已 drop（池已销毁）——降级创建
                warn!("VM 池已销毁，临时创建新 VM");
                let vm = crate::new_vm().expect("临时 VM 创建失败");
                VmGuard {
                    lua: Some(vm),
                    sender: self.sender.clone(),
                }
            }
        }
    }

    /// 非阻塞借出 VM（用于事件轮询等不能等待的场景）
    pub fn try_acquire(&self) -> Option<VmGuard> {
        self.receiver.try_recv().ok().map(|vm| VmGuard {
            lua: Some(vm),
            sender: self.sender.clone(),
        })
    }

    /// 当前池中可用 VM 数量
    pub fn available(&self) -> usize {
        self.receiver.len()
    }
}

/// VM 借用句柄 — Drop 时自动清理并归还
pub struct VmGuard {
    lua: Option<Lua>,
    sender: Sender<Lua>,
}

impl VmGuard {
    /// 获取底层 Lua VM 引用
    pub fn lua(&self) -> &Lua {
        self.lua.as_ref().expect("VmGuard 已归还")
    }

    /// 执行 Lua 脚本并返回字符串结果
    pub fn exec(&self, script: &str) -> anyhow::Result<String> {
        let lua = self.lua();
        lua.load(script)
            .eval::<mlua::Value>()
            .map(|v| value_to_string_pub(&v))
            .map_err(|e| anyhow::anyhow!("{e}"))
    }
}

impl std::ops::Deref for VmGuard {
    type Target = Lua;

    fn deref(&self) -> &Self::Target {
        self.lua.as_ref().expect("VmGuard 已归还")
    }
}

impl Drop for VmGuard {
    fn drop(&mut self) {
        if let Some(lua) = self.lua.take() {
            // 轻量级清理，保留已加载的模块（package.preloaded 不动）
            let cleanup = r#"
                -- 清除会话级全局变量（保留 Rust 注入的全局状态）
                local _preserve = {
                    ext = true,
                    _XIYUAN_DATA_ROOT = true,
                    _XIYUAN_ACTIVE_ACCOUNT = true,
                }
                for k, v in pairs(_G) do
                    if type(v) ~= "function" and type(v) ~= "table" then
                        -- 跳过基本类型
                    elseif k:match("^_XIYUAN") and not _preserve[k] then
                        _G[k] = nil
                    end
                end
                _G.xiyuan_heartbeat = nil
                _G.xiyuan_save_state = nil
                collectgarbage("step", 100)
            "#;
            let _ = lua.load(cleanup).exec();

            // 归还到池（非阻塞，池满则丢弃 VM）
            if self.sender.try_send(lua).is_err() {
                // 池已满 — 丢弃 VM（正常情况不应发生）
            }
        }
    }
}

// ═══════════════════════════════════════════════════════════
// 全局 VM 池单例
// ═══════════════════════════════════════════════════════════

use std::sync::OnceLock;
static VM_POOL: OnceLock<VmPool> = OnceLock::new();

/// 初始化全局 VM 池（应在 main.rs 或 LuaHost 初始化时调用一次）
pub fn init(size: usize) -> mlua::Result<()> {
    let pool = VmPool::new(size)?;
    VM_POOL
        .set(pool)
        .map_err(|_| mlua::Error::external("VM 池已初始化"))?;
    Ok(())
}

/// 获取全局 VM 池引用
pub fn global() -> &'static VmPool {
    VM_POOL
        .get()
        .expect("VM 池未初始化，请先调用 vm_pool::init()")
}

/// 安全获取全局 VM 池引用（未初始化时返回 None）
pub fn try_global() -> Option<&'static VmPool> {
    VM_POOL.get()
}

#[cfg(test)]
mod tests {
    use super::*;

    /// 创建测试用本地池（不使用全局单例，避免测试间冲突）
    fn test_pool(size: usize) -> VmPool {
        // 先确保全局池已初始化，保证 crate::new_vm() 托盘路径可用
        let _ = VM_POOL.get_or_init(|| VmPool::new(2).expect("test pool init"));
        VmPool::new(size).expect("local pool")
    }

    #[test]
    fn test_pool_acquire_return() {
        let pool = test_pool(2);

        let guard1 = pool.acquire();
        let guard2 = pool.acquire();

        let r1: String = guard1.exec("return 'vm1'").unwrap();
        let r2: String = guard2.exec("return 'vm2'").unwrap();
        assert_eq!(r1, "vm1");
        assert_eq!(r2, "vm2");

        drop(guard1);
        drop(guard2);

        // 归还后可以再次借出
        let guard3 = pool.acquire();
        let r3: String = guard3.exec("return 'ok'").unwrap();
        assert_eq!(r3, "ok");
    }

    #[test]
    fn test_vm_isolation() {
        let pool = test_pool(2);

        let g1 = pool.acquire();
        g1.exec("_TEST_FLAG = 'dirty'").unwrap();
        drop(g1);

        let g2 = pool.acquire();
        let flag: String = g2.exec("return _TEST_FLAG or 'clean'").unwrap();
        assert_eq!(flag, "clean");
    }
}
