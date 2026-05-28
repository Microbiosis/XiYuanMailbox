# plugin_loader

> WASM 插件加载器 + 安全沙箱（Lua 已移除，迁移至 wasmtime）

## 文件

- `plugin_loader.rs` (636 行) — 插件发现、加载、执行
- `plugin_sandbox.rs` (175 行) — 沙箱限制

## 安全模型

- WASI 沙箱隔离，无法执行系统命令
- 文件系统访问受限，无网络访问
- 只能通过宿主注入的接口与 Rust 交互
- 独立实例，无法访问其他实例的状态

## 加载流程

```
发现 .wasm 文件
  → 读取二进制
  → manifest::parse() 提取清单
  → 域名校验 (verify_domain_id)
  → 风险评分 (risk_assessment)
  → WASM 模块校验
  → 创建 Wasmtime 引擎 + 沙箱
  → 注入宿主函数上下文
  → 实例化并执行
```

## 关联

- [[manifest]] — 插件清单解析
- [[plugin_sandbox]] — 沙箱创建 + 插件加载
- [[wasm]] — Wasmtime 运行时
- [[feed]] — 插件订阅源安装
- [[PluginStoreService]] — Flutter 插件商店
