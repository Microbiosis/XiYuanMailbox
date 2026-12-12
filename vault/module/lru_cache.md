# lru_cache

> 最后核对：2026-12-12（依据：`rust/src/lru_cache.rs`）

> 邮件解析结果 LRU 内存缓存

## 文件

`rust/src/lru_cache.rs` (235 行)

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
| new(capacity) | 创建缓存（容量下限 1） |
| get(mail_id) | 获取缓存（命中/未命中计数） |
| put(id, mail) | 存入缓存 |
| invalidate(id) | 使指定邮件缓存失效 |
| clear() | 清空全部缓存（并重置计数） |
| len() / is_empty() | 当前条目数 |
| hit_rate() | 命中率 (0.0~1.0) |
| stats() | 返回 CacheStats（size / capacity / hits / misses / hit_rate） |

## 全局状态

`LazyLock<MailCache>` — 全局缓存单例（`global_cache()`，容量 50）

## 设计模式

[[全局状态模式]]

## 关联

- [[mail]] — 缓存的解析结果来源（`MailMessage` / `MailPart`）
- [[storage]] — 设计意图是替代每次 redb 查询

> 需复核：`global_cache()` 在当前仓库内没有任何调用方（全库检索 `global_cache` / `MailCache` 仅命中本文件），缓存尚未接入实际读取路径。
