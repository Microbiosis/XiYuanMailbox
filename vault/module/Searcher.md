# Searcher

> tantivy 全文搜索引擎

> 最后核对：2026-12-12（依据：rust/src/storage/search.rs）

## 文件

`storage/search.rs` (517 行)（相对 `rust/src/`）

## 核心结构

```rust
pub struct Searcher {
    reader: IndexReader,
    redb: Arc<Database>,
    schema: Arc<MailSchema>,
    query_parser: QueryParser,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| new(index, redb, schema) | 低阶构造 — 接受已构建的 IndexReader（可测试缝） |
| open(index_path, redb, schema) | 便捷工厂 — 从索引目录打开 |
| search(q: &SearchQuery) | 全文搜索 → SearchResult（`mails` / `highlights` / `total` / `facets`） |

## 搜索语法

`parse_query_string(input)` 解析 IMAP 风格查询串，支持：

| 前缀 | 含义 |
|------|------|
| from: / to: / subject: / body: | 字段查询，如 `from:alice subject:重要` |
| is:read / is:unread / is:starred | 状态过滤 |
| has:attachment / has:attachments | 附件过滤 |
| after:YYYY-MM-DD / before:YYYY-MM-DD | 日期范围 |
| folder: / tag: | 文件夹 / 标签 |
| 剩余文本 | 全文搜索（subject / from / to / cc / body） |

## 关联

- [[storage]] — 父模块
- [[Store]] — 写入数据
