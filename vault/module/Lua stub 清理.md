# Lua stub 清理

> **历史记录**（核对 2026-12-12）：本文档记录 V3.5.2 时期的状态，数字与结构不代表现状。
> **现状入口**：[rust/src/lib.rs](../../rust/src/lib.rs)（当前 Rust 宿主模块清单；Lua 运行时与全部 Lua 桥接文件已移除）

> 删除 26 个已被 Rust 替代的 Lua 桥接文件

## 清理结果

| 类别 | 数量 | 说明 |
|------|------|------|
| 已删除（无引用纯 stub） | 15 | 2 行 `return require("ext.xxx")` |
| 已删除（被 init.lua 引用） | 7 | init.lua 已更新为直接 require ext |
| 已删除（字段映射包装） | 2 | XiYuanBase64, XiYuanCryptoUtils |
| 已删除（空占位） | 2 | XiYuanBatchOp, XiYuanScheduler |
| 保留 | 6 | 4 个 init.lua 聚合器 + test + core/init |

## 清理前（31 个 .lua 文件）

```
src/xiyan/
├── core/     XiYuanConfig, XiYuanLog, XiYuanJSON, XiYuanPaths,
│             XiYuanStrings, XiYuanUtils, init.lua
├── crypto/   XiYuanBase64, XiYuanCryptoUtils, XiYuanTLS,
│             XiYuanOAuth, init.lua
├── io/       XiYuanMboxParser, XiYuanExporter, XiYuanImporter,
│             XiYuanEMLParser
├── search/   XiYuanSearchEngine, XiYuanSearchParser, XiYuanSearchIndex
├── service/  XiYuanFilter, XiYuanAccount, XiYuanBatchOp,
│             XiYuanScheduler, XiYuanQueue, XiYuanSync, init.lua
├── storage/  XiYuanMaildir, init.lua
├── template/ XiYuanTemplate, XiYuanTemplateEngine
├── test/     XiYuanTest.lua
└── init.lua
```

## 清理后（6 个 .lua 文件）

```
src/xiyan/
├── core/     init.lua          ← Paths/Utils 聚合逻辑
├── crypto/   init.lua          ← Base64/CryptoUtils/OAuth/TLS 聚合
├── service/  init.lua          ← Filter/Account/Queue/Sync 聚合
├── storage/  init.lua          ← Maildir/Cache 聚合
├── test/     XiYuanTest.lua    ← 测试框架
└── init.lua                    ← 顶层聚合器
```

## 为什么安全

- `lib.rs` 中的 inline Lua 已在 package.preloaded 注册所有旧模块名映射
- stub 文件只是 `require("ext.xxx")` 的透传，零业务逻辑
- 4 个 init.lua 聚合器已更新为直接 require ext

## 关联

- [[Lua 绑定模型]] — register / create_module 模式
- [[三层架构]] — Lua 层精简
