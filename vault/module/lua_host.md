> **状态**: 已废弃 (V3.5.2)。该模块已随 Lua 移除而删除，本文档保留作为历史参考。

# lua_host

> Lua 宿主单例（纯配置，操作借 VmPool 瞬态 VM）

## 文件

`lua_host.rs` (78 行)

## 核心结构

```rust
pub struct LuaHost;  // unit struct，仅保存初始化状态，不持有 VM
```

## V3.5.2 变更

init_app 已重写为纯 Rust 初始化，跳过 init.lua：
1. 从 Rust config 模块读取账户配置
2. 直接注入 `_XIYUAN_ACTIVE_ACCOUNT` 到 VmPool 所有 VM
3. 所有业务 API 调用走 VmPool 瞬态 VM（api/mod.rs → with_vm()）

## 方法

| 方法 | 功能 |
|------|------|
| global() | 获取全局单例（预热 VmPool 5 个 VM） |
| init_app(root_path) | 纯 Rust 初始化：加载配置 → 注入账户 |

## 全局状态

`OnceLock<LuaHost>` — 全局单例

## 关联

- [[vm_pool]] — VM 预热池
- [[config]] — 配置加载
- [[api]] — 调用入口
