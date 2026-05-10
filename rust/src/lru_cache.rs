// lru_cache.rs — 邮件解析结果内存缓存
//
// 基于 LRU 淘汰策略，缓存最近阅读的 N 封邮件的解析后文本。
// 避免每次点击邮件都从 Maildir 读文件、过 MIME 解析器。
//
// 线程安全：Mutex<LruCache>，多线程 Flutter/Lua 并发访问。

use lru::LruCache;
use std::num::NonZeroUsize;
use std::sync::Mutex;
use std::time::Instant;

/// 缓存的邮件数据
#[derive(Debug, Clone)]
pub struct CachedMail {
    /// 邮件主题
    pub subject: String,
    /// 发件人
    pub from: String,
    /// 纯文本正文（已解析 MIME）
    pub body_text: String,
    /// HTML 正文（如果存在）
    pub body_html: Option<String>,
    /// 标签列表
    pub tags: Vec<String>,
    /// 是否有附件
    pub has_attachments: bool,
    /// 邮件大小（字节）
    pub size: u64,
    /// 缓存写入时间
    pub cached_at: Instant,
}

/// 线程安全的邮件 LRU 缓存
pub struct MailCache {
    inner: Mutex<LruCache<String, CachedMail>>,
    /// 缓存命中次数
    hits: Mutex<u64>,
    /// 缓存未命中次数
    misses: Mutex<u64>,
}

impl MailCache {
    /// 创建指定容量的缓存（默认 50）
    pub fn new(capacity: usize) -> Self {
        let cap = NonZeroUsize::new(capacity.max(1)).unwrap();
        Self {
            inner: Mutex::new(LruCache::new(cap)),
            hits: Mutex::new(0),
            misses: Mutex::new(0),
        }
    }

    /// 获取缓存的邮件
    pub fn get(&self, mail_id: &str) -> Option<CachedMail> {
        let mut cache = self.inner.lock().ok()?;
        let result = cache.get(mail_id).cloned();
        if result.is_some() {
            if let Ok(mut hits) = self.hits.lock() {
                *hits += 1;
            }
        } else if let Ok(mut misses) = self.misses.lock() {
            *misses += 1;
        }
        result
    }

    /// 存入缓存
    pub fn put(&self, mail_id: String, mail: CachedMail) {
        if let Ok(mut cache) = self.inner.lock() {
            cache.put(mail_id, mail);
        }
    }

    /// 使指定邮件缓存失效（邮件内容变更时调用）
    pub fn invalidate(&self, mail_id: &str) {
        if let Ok(mut cache) = self.inner.lock() {
            cache.pop(mail_id);
        }
    }

    /// 清空全部缓存
    pub fn clear(&self) {
        if let Ok(mut cache) = self.inner.lock() {
            cache.clear();
        }
        if let Ok(mut hits) = self.hits.lock() {
            *hits = 0;
        }
        if let Ok(mut misses) = self.misses.lock() {
            *misses = 0;
        }
    }

    /// 当前缓存条目数
    pub fn len(&self) -> usize {
        self.inner.lock().map(|c| c.len()).unwrap_or(0)
    }

    /// 缓存是否为空
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// 缓存命中率 (0.0 ~ 1.0)
    pub fn hit_rate(&self) -> f64 {
        let hits = self.hits.lock().map(|g| *g).unwrap_or(0) as f64;
        let misses = self.misses.lock().map(|g| *g).unwrap_or(0) as f64;
        let total = hits + misses;
        if total == 0.0 {
            0.0
        } else {
            hits / total
        }
    }

    /// 获取统计信息
    pub fn stats(&self) -> CacheStats {
        CacheStats {
            size: self.len(),
            capacity: self.inner.lock().map(|c| c.cap().get()).unwrap_or(0),
            hits: self.hits.lock().map(|g| *g).unwrap_or(0),
            misses: self.misses.lock().map(|g| *g).unwrap_or(0),
            hit_rate: self.hit_rate(),
        }
    }
}

/// 缓存统计信息
#[derive(Debug, Clone)]
pub struct CacheStats {
    pub size: usize,
    pub capacity: usize,
    pub hits: u64,
    pub misses: u64,
    pub hit_rate: f64,
}

impl Default for MailCache {
    fn default() -> Self {
        Self::new(50)
    }
}

// ═══════════════════════════════════════════════════════════
// 全局缓存单例
// ═══════════════════════════════════════════════════════════

use std::sync::OnceLock;

static GLOBAL_MAIL_CACHE: OnceLock<MailCache> = OnceLock::new();

/// 获取全局邮件缓存实例
pub fn global_cache() -> &'static MailCache {
    GLOBAL_MAIL_CACHE.get_or_init(|| MailCache::new(50))
}

// ═══════════════════════════════════════════════════════════
// 测试
// ═══════════════════════════════════════════════════════════

#[cfg(test)]
mod tests {
    use super::*;

    fn make_mail(id: &str, subject: &str) -> CachedMail {
        CachedMail {
            subject: subject.to_string(),
            from: "test@example.com".to_string(),
            body_text: format!("Body of {}", id),
            body_html: None,
            tags: vec![],
            has_attachments: false,
            size: 1024,
            cached_at: Instant::now(),
        }
    }

    #[test]
    fn test_put_and_get() {
        let cache = MailCache::new(10);
        cache.put("m1".to_string(), make_mail("m1", "Hello"));

        let mail = cache.get("m1").unwrap();
        assert_eq!(mail.subject, "Hello");
        assert_eq!(mail.body_text, "Body of m1");
    }

    #[test]
    fn test_miss_returns_none() {
        let cache = MailCache::new(10);
        assert!(cache.get("nonexistent").is_none());
    }

    #[test]
    fn test_invalidate() {
        let cache = MailCache::new(10);
        cache.put("m1".to_string(), make_mail("m1", "Hello"));
        assert_eq!(cache.len(), 1);

        cache.invalidate("m1");
        assert_eq!(cache.len(), 0);
        assert!(cache.get("m1").is_none());
    }

    #[test]
    fn test_lru_eviction() {
        // 容量 3，插入 5 个，最早 2 个应被淘汰
        let cache = MailCache::new(3);
        for i in 0..5 {
            cache.put(format!("m{}", i), make_mail(&format!("m{}", i), "test"));
        }
        assert_eq!(cache.len(), 3);
        assert!(cache.get("m0").is_none());
        assert!(cache.get("m1").is_none());
        assert!(cache.get("m2").is_some());
        assert!(cache.get("m3").is_some());
        assert!(cache.get("m4").is_some());
    }

    #[test]
    fn test_stats() {
        let cache = MailCache::new(10);
        cache.put("m1".to_string(), make_mail("m1", "Hello"));

        // 命中 2 次
        cache.get("m1");
        cache.get("m1");
        // 未命中 2 次
        cache.get("missing1");
        cache.get("missing2");

        let stats = cache.stats();
        assert_eq!(stats.size, 1);
        assert_eq!(stats.hits, 2);
        assert_eq!(stats.misses, 2);
        assert!((stats.hit_rate - 0.5).abs() < 0.01);
    }
}
