# lru_cache

> 邮件解析结果 LRU 内存缓存

## 文件

`lru_cache.rs` (239 行)

## 核心结构

```rust
pub struct CachedMail {
    pub subject: String,
    pub from: String,
    pub body_text: String,
    pub body_html: Option<String>,
    pub tags: Vec<String>,
    pub has_attachments: bool,
    pub size: u64,
    pub cached_at: Instant,
}

pub struct MailCache {
    inner: Mutex<LruCache<String, CachedMail>>,
    hits: Mutex<u64>,
    misses: Mutex<u64>,
}
```

## 方法

| 方法 | 功能 |
|------|------|
| new(capacity) | 创建缓存（默认 50） |
| get(mail_id) | 获取缓存（命中/未命中计数） |
| put(id, mail) | 存入缓存 |
| invalidate(id) | 使指定邮件缓存失效 |
| clear() | 清空全部缓存 |
| len() / is_empty() | 当前条目数 |
| hit_rate() | 命中率 (0.0~1.0) |
| stats() | 返回 CacheStats |

## 全局状态

`OnceLock<MailCache>` — 全局缓存单例（容量 50）

## 设计模式

[[全局状态模式]]

## 关联

- [[mail]] — 缓存数据来源
- [[storage]] — 替代每次 redb 查询
