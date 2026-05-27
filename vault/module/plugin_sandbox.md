# plugin_sandbox

> 插件沙箱环境（_ENV 沙箱模式）

## 文件

`plugin_sandbox.rs` (175 行)

## API

| 函数 | 功能 |
|------|------|
| create_restricted_vm() | 创建受限 Lua VM |
| load_plugin_into_sandbox(lua, source, name, id, perms) | 加载插件到沙箱 |

## 白名单原则

### 允许
- **纯计算**：string, math, table, coroutine
- **输出**：print（重定向到 tracing）
- **类型**：type, pairs, ipairs, next, select, pcall, xpcall, error, assert, tostring, tonumber
- **原生模块**：ext.hash, ext.json, ext.bayes

### 阻止
- os, io (除 write), debug, dofile, loadfile, require, _G, package, rawget, rawset
- math.randomseed/math.random（防随机数滥用）
- table.sort（防算法复杂度攻击）

## 沙箱强化

- `__metatable` 设为 "sandbox"（防元表逃逸）
- `collectgarbage("setstepmul", 100)` 限制 GC
- `strip_metatables()` 清除类型元表
- 每个插件有独立 `_XIYUAN_PLUGIN_ID` 和 `_XIYUAN_PLUGIN_PERMISSIONS`

## 关联

- [[plugin_loader]] — 调用 create_restricted_vm + load_plugin_into_sandbox
- [[manifest]] — 权限列表来源
