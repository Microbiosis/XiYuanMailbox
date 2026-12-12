# storage

> 最后核对：2026-12-12（依据：`rust/src/storage/` 全部源文件、`rust/src/api/storage.rs`、`rust/src/storage/schema.rs`）

> redb 嵌入式数据库 + tantivy 全文搜索引擎

## 文件

- `rust/src/storage/mod.rs` — 模块导出 (10 行)
- `rust/src/storage/store.rs` — [[Store]] Write Actor (682 行)
- `rust/src/storage/search.rs` — [[Searcher]] tantivy 检索 (517 行)
- `rust/src/storage/schema.rs` — MailSchema 字段定义 + redb 表定义 (201 行)
- `rust/src/storage/types.rs` — Mail, Account, Contact, SearchResult 等 (191 行)

> 需复核：原笔记列出的 `rust/src/storage/bridge_api.rs` 在仓库中不存在；桥接层实际是 `rust/src/api/storage.rs` (234 行)。

## Rust API

通过 flutter_rust_bridge 暴露（`rust/src/api/storage.rs`）：

```
api_storage_init()        → bool
api_storage_search(query) → SearchResult
```

`rust/src/api/storage.rs` 中另有 7 个标 `frb(ignore)` 的内部函数（`api_storage_set_engine` / `api_storage_toggle_read` / `api_storage_toggle_star` / `api_storage_delete` / `api_storage_fetch_mail` / `api_storage_fetch_inbox` / `api_storage_search_query`），不在 Dart 侧生成绑定。

> 需复核：原笔记列出的 `add_search` / `get_search_history` / `save_search` / `get_saved_searches` / `get_search_suggestions` / `transaction_batch` 在仓库内不存在（全库检索无这些函数）。

## redb 表（9 张）

`mails`、`accounts`、`contacts`、`_meta`、`offline_ops`、`rules`、`settings`、`sentinel_activities`、`sentinel_policies`

> 需复核：原笔记写作 `meta` / `offline`；实际表名是 `_meta` 与 `offline_ops`（见 `rust/src/storage/schema.rs` 的 `TABLE_*` 常量）。

## Write Actor 模式

```
Flutter 调用 → put_mail(mail)
  → cmd_tx.send(WriteCmd::PutMail { .. })
  → WriteActor 串行执行写操作
  → redb 事务提交
```

`Store { cmd_tx: mpsc::Sender<WriteCmd>, redb: Arc<Database>, schema: Arc<MailSchema> }`；写命令见 `WriteCmd` 枚举，其中 `PatchMailMetaRedbOnly` 只更新 redb 元数据、不触发 Tantivy 索引更新。

## 设计模式

Write Actor（mpsc channel 串行化）+ MVCC 读（redb 事务）

## 关联

- [[Store]] — 写操作
- [[Searcher]] — 读操作
- [[MailMessage]] — 邮件数据模型（`rust/src/mail/types.rs`）；存储层自身的模型是 `Mail` / `Account` / `Contact`（`rust/src/storage/types.rs`）
