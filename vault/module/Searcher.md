# Searcher

> tantivy 全文搜索引擎

## 文件

`storage/search.rs` (687 行)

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
| open(path, schema) | 打开索引 |
| search(query) | 全文搜索 → SearchResult |

## 搜索语法

支持字段查询：`from:alice subject:重要`

## 关联

- [[storage]] — 父模块
- [[Store]] — 写入数据
