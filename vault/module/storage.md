# storage

> redb 嵌入式数据库 + tantivy 全文搜索引擎

## 文件

- `mod.rs` — 模块导出
- `store.rs` — [[Store]] Write Actor
- `search.rs` — [[Searcher]] tantivy 检索
- `schema.rs` — MailSchema 字段定义
- `types.rs` — Mail, Account, SearchResult 等
- `lua_api.rs` — register(lua, store, searcher) 注册 ext.db.*

## Lua API

```lua
ext.db.put_mail(mail)              → true
ext.db.put_mail_batch(mails)       → int
ext.db.patch_mail_meta(id, patch)  → true
ext.db.delete_mail(id)             → true
ext.db.search(query)               → SearchResult { mails, total, highlights }
ext.db.transaction_batch(ops)      → true
ext.db.get_mail(id)                → Mail
ext.db.list_mails(folder?, opts?)  → [Mail]
ext.db.count_mails(folder?)        → int
ext.db.add_search(query)           → true      -- 记录搜索历史
ext.db.get_search_history()        → [string]  -- 搜索历史列表
ext.db.save_search(name, query)    → true      -- 保存搜索
ext.db.get_saved_searches()        → [{name, query}]  -- 已保存搜索
ext.db.get_search_suggestions(q)   → [string]  -- 搜索建议
```

## Write Actor 模式

```
Lua 调用 → put_mail(mail)
  → cmd_tx.send(PutMail(mail))
  → Store actor 串行执行写操作
  → redb 事务提交
```

## 设计模式

Write Actor（mpsc channel 串行化）+ MVCC 读（redb 事务）

## 关联

- [[Store]] — 写操作
- [[Searcher]] — 读操作
- [[MailMessage]] — 数据模型来源
