# plugin_loader

> 最后核对：2026-12-12（依据：`rust/src/plugin_loader.rs`、`rust/src/api/plugin_install.rs`、`rust/src/api/plugin_lifecycle.rs`）

> 插件加载辅助（Lua 源审查 + 插件目录发现）

## 文件

- `rust/src/plugin_loader.rs` (156 行) — Lua 源审查 + 默认插件目录

> 需复核：原笔记列出的 `rust/src/plugin_sandbox.rs` 在仓库中不存在；WASM 插件的实际加载在 `rust/src/api/plugin_install.rs`，运行时隔离在 `rust/src/wasm/runtime.rs`。

## Rust API

```
inspect_plugin_source(source)  → Result<PluginLoadResult, String>   // 解析清单 + 域名校验 + 风险评分
default_plugin_dirs()           → Vec<PathBuf>                        // 数据根 plugins/ + 用户级目录
```

核心结构：`PluginLoadResult { name, id, version, permissions, risk }`

## 安全模型（Lua 源审查）

- 只解析不执行：返回 manifest 信息供 Flutter 展示权限弹窗，用户确认后才安装
- 域名校验：`manifest::verify_domain_id` 拦截插件 ID 与下载地址域名不匹配
- 风险评分：`manifest::risk_assessment`（0–10），ID 非法且风险过高时直接拒绝

## 加载流程（实际）

```
api_plugin_install_from_* (目录 / zip / URL / TOML)
  → 解析 plugin.toml（rust/src/wasm/manifest.rs）
  → validate_plugin_id
  → 校验 .wasm 文件存在
  → 复制到 plugins/<id>/
  → WasmRuntime::load_plugin（rust/src/wasm/runtime.rs）
```

## 关联

- [[manifest]] — Lua 侧插件清单解析（`rust/src/manifest.rs`）
- [[plugin_sandbox]] — 历史文档：描述已不存在的 `plugin_sandbox.rs`
- [[wasm]] — Wasmtime 运行时（实际的加载与隔离实现）
- [[feed]] — 插件订阅源安装
- [[PluginStoreService]] — Flutter 插件商店
