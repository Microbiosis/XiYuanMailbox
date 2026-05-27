# plugin_loader

> Lua 插件加载器 + 安全沙箱

## 文件

- `plugin_loader.rs` (636 行) — 插件发现、加载、执行
- `plugin_sandbox.rs` (175 行) — 沙箱限制

## 安全模型

- 禁止 `os.execute` / `io.popen` — 无法执行系统命令
- 禁止 require 原生模块 — 无法直接操作网络/数据库
- 只能通过 `xiyan.plugin.api` 接口与宿主交互
- 独立 VM，无法访问其他 VM 的状态

## 加载流程

```
发现 .lua 文件
  → 读取源码
  → manifest::parse() 提取清单
  → 域名校验 (verify_domain_id)
  → 风险评分 (risk_assessment)
  → 语法检查 (Lua::load)
  → 创建沙箱 VM
  → 注入 plugin.api 上下文
  → 执行插件代码
```

## 关联

- [[manifest]] — 插件清单解析
- [[plugin_sandbox]] — 沙箱 VM 创建 + 插件加载
- [[feed]] — 插件订阅源安装
- [[PluginStoreService]] — Flutter 插件商店
