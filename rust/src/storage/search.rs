// search.rs — Tantivy 统一查询引擎

use redb::{Database, ReadableDatabase}; // redb 4.x: begin_read() 是 trait 方法, 须显式导入
use std::path::Path;
use std::sync::Arc;
use tantivy::{
    collector::TopDocs, // tantivy 0.26: TopDocs 不再 impl Collector, 需 terminal 方法 (见 L70)
    query::{BooleanQuery, Occur, QueryParser, TermQuery},
    schema::OwnedValue, // tantivy 0.26: CompactDocValue → OwnedValue 通过 From trait (见 L82)
    snippet::SnippetGenerator, // tantivy 0.22: 导出从根模块移至子模块
    Index,
    IndexReader,
    ReloadPolicy,
};

use crate::storage::schema::{MailSchema, TABLE_MAILS};
use crate::storage::store::StoreError;
use crate::storage::types::{FacetCounts, Mail, SearchQuery, SearchResult, SortBy};

pub struct Searcher {
    reader: IndexReader,
    redb: Arc<Database>,
    schema: Arc<MailSchema>,
    query_parser: QueryParser,
}

impl Searcher {
    /// 低阶构造 — 接受已构建的 IndexReader（可测试缝）
    pub fn new(
        index: &Index,
        redb: Arc<Database>,
        schema: Arc<MailSchema>,
    ) -> Result<Self, StoreError> {
        let reader = index
            .reader_builder()
            .reload_policy(ReloadPolicy::OnCommitWithDelay)
            .try_into()
            .map_err(|e| StoreError::Tantivy(e.to_string()))?;

        let search_fields = vec![
            schema.f_subject,
            schema.f_from,
            schema.f_to,
            schema.f_cc,
            schema.f_body,
        ];
        let query_parser = QueryParser::for_index(index, search_fields);

        Ok(Searcher {
            reader,
            redb,
            schema,
            query_parser,
        })
    }

    /// 便捷工厂 — 从索引目录打开
    pub fn open(
        index_path: &Path,
        redb: Arc<Database>,
        schema: Arc<MailSchema>,
    ) -> Result<Self, StoreError> {
        let index =
            Index::open_in_dir(index_path).map_err(|e| StoreError::Tantivy(e.to_string()))?;
        Self::new(&index, redb, schema)
    }

    pub fn search(&self, q: &SearchQuery) -> Result<SearchResult, StoreError> {
        let searcher = self.reader.searcher();
        let query = self.build_query(q)?;

        // tantivy 0.26: TopDocs 不再是 Collector, order_by_score() 是终端方法返回 impl Collector
        // Source: https://docs.rs/tantivy/0.26.0/tantivy/collector/struct.TopDocs.html
        let collector = TopDocs::with_limit(q.limit)
            .and_offset(q.offset)
            .order_by_score();
        let top_docs = searcher
            .search(&query, &collector)
            .map_err(|e| StoreError::Tantivy(e.to_string()))?;

        // 提取 mail_id → redb 回表
        let mail_ids: Vec<String> = top_docs
            .iter()
            .filter_map(|(_score, doc_addr)| {
                let doc: tantivy::TantivyDocument = searcher.doc(*doc_addr).ok()?;
                let val = doc.get_first(self.schema.f_id)?;
                // tantivy 0.26: get_first() 返回 CompactDocValue, 通过 From trait 转为 OwnedValue
                // Source: https://docs.rs/tantivy/0.26.0/tantivy/schema/document/struct.CompactDocValue.html
                let owned: OwnedValue = val.into();
                match owned {
                    OwnedValue::Str(s) => Some(s.to_string()),
                    _ => None,
                }
            })
            .collect();

        let mails = self.batch_get_from_redb(&mail_ids)?;

        let highlights = q
            .text
            .as_ref()
            .and_then(|_| {
                if top_docs.is_empty() {
                    return None;
                }
                let sg = SnippetGenerator::create(&searcher, &query, self.schema.f_body).ok()?;
                let doc = searcher
                    .doc::<tantivy::TantivyDocument>(top_docs[0].1)
                    .ok()?;
                Some(vec![sg.snippet_from_doc(&doc).to_html()])
            })
            .unwrap_or_default();

        Ok(SearchResult {
            mails,
            highlights,
            total: top_docs.len(),
            facets: FacetCounts::default(),
        })
    }

    fn build_query(&self, q: &SearchQuery) -> Result<Box<dyn tantivy::query::Query>, StoreError> {
        let mut clauses: Vec<(Occur, Box<dyn tantivy::query::Query>)> = Vec::new();

        if let Some(ref text) = q.text
            && !text.is_empty() {
                let parsed = self
                    .query_parser
                    .parse_query(text)
                    .map_err(|e| StoreError::Tantivy(e.to_string()))?;
                clauses.push((Occur::Must, parsed));
            }

        macro_rules! filter {
            ($field:expr, $val:expr, $t:ident) => {
                if let Some(v) = $val {
                    let term = tantivy::Term::from_field_bool($field, v);
                    clauses.push((
                        Occur::Must,
                        Box::new(TermQuery::new(
                            term,
                            tantivy::schema::IndexRecordOption::Basic,
                        )),
                    ));
                }
            };
            ($field:expr, $val:expr, text, $opt:expr) => {
                if let Some(ref v) = $val {
                    let term = tantivy::Term::from_field_text($field, v);
                    clauses.push((Occur::Must, Box::new(TermQuery::new(term, $opt))));
                }
            };
        }

        filter!(
            self.schema.f_folder,
            q.folder,
            text,
            tantivy::schema::IndexRecordOption::WithFreqs
        );
        filter!(
            self.schema.f_account_id,
            q.account_id,
            text,
            tantivy::schema::IndexRecordOption::Basic
        );
        filter!(self.schema.f_is_read, q.is_read, bool);
        filter!(self.schema.f_is_starred, q.is_starred, bool);
        filter!(self.schema.f_has_attachments, q.has_attachments, bool);

        if let Some(ref tags) = q.tags
            && !tags.is_empty() {
                let tag_clauses: Vec<_> = tags
                    .iter()
                    .map(|tag| {
                        let term = tantivy::Term::from_field_text(self.schema.f_tags, tag);
                        (
                            Occur::Should,
                            Box::new(TermQuery::new(
                                term,
                                tantivy::schema::IndexRecordOption::Basic,
                            )) as Box<dyn tantivy::query::Query>,
                        )
                    })
                    .collect();
                clauses.push((Occur::Must, Box::new(BooleanQuery::new(tag_clauses))));
            }

        if q.date_from.is_some() || q.date_to.is_some() {
            let from = q.date_from.unwrap_or(0);
            let to = q.date_to.unwrap_or(i64::MAX);
            use std::ops::Bound;
            // tantivy 0.24: FastFieldRangeQuery 替代 RangeQuery::new_i64 (快字段范围查询)
            // tantivy 0.26: Term 构造用 from_field_i64 替代已移除的 Term::from(i64)
            // Source: https://github.com/quickwit-oss/tantivy/blob/main/CHANGELOG.md
            let date_query = tantivy::query::FastFieldRangeQuery::new(
                Bound::Included(tantivy::Term::from_field_i64(self.schema.f_date, from)),
                Bound::Included(tantivy::Term::from_field_i64(self.schema.f_date, to)),
            );
            clauses.push((Occur::Must, Box::new(date_query)));
        }

        if clauses.is_empty() {
            clauses.push((Occur::Must, Box::new(tantivy::query::AllQuery)));
        }

        Ok(Box::new(BooleanQuery::new(clauses)))
    }

    fn batch_get_from_redb(&self, ids: &[String]) -> Result<Vec<Mail>, StoreError> {
        let mut mails = Vec::with_capacity(ids.len());
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_MAILS)?;

        for id in ids {
            if let Ok(Some(blob)) = table.get(id.as_str())
                && let Ok((mail, _)) =
                    bincode::serde::decode_from_slice(blob.value(), bincode::config::standard())
                {
                    mails.push(mail);
                }
        }
        Ok(mails)
    }
}

// ═══════════════════════════════════════
// 搜索历史与已保存搜索
// ═══════════════════════════════════════

use mlua::{Lua, Result as LuaResult, Table, Value};

/// 搜索历史管理器（内存存储，后续可持久化到 redb）
struct SearchHistory {
    /// 按时间排序的搜索条目: {query, timestamp, count}
    entries: Vec<SearchEntry>,
    /// 已保存的搜索: {name, query}
    saved: Vec<SavedSearch>,
    max_history: usize,
}

#[derive(Clone)]
struct SearchEntry {
    query: String,
    timestamp: i64,
    count: u32,
}

#[derive(Clone)]
struct SavedSearch {
    name: String,
    query: String,
}

use std::sync::OnceLock;
use std::sync::RwLock;

static SEARCH_HISTORY: OnceLock<RwLock<SearchHistory>> = OnceLock::new();

fn get_history() -> &'static RwLock<SearchHistory> {
    SEARCH_HISTORY.get_or_init(|| {
        RwLock::new(SearchHistory {
            entries: Vec::new(),
            saved: Vec::new(),
            max_history: 100,
        })
    })
}

/// ext.storage.add_search(query) — 记录搜索历史（自动去重）
fn add_search(_lua: &Lua, query: String) -> LuaResult<Value> {
    let hist = get_history();
    let mut h = hist.write().unwrap();
    let now = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .unwrap_or_default()
        .as_secs() as i64;
    // 去重：已存在的条目移到最前并更新计数
    if let Some(pos) = h.entries.iter().position(|e| e.query == query) {
        let mut entry = h.entries.remove(pos);
        entry.timestamp = now;
        entry.count += 1;
        h.entries.insert(0, entry);
    } else {
        h.entries.insert(0, SearchEntry { query, timestamp: now, count: 1 });
        let max = h.max_history;
        if h.entries.len() > max {
            h.entries.truncate(max);
        }
    }
    Ok(Value::Boolean(true))
}

/// ext.storage.get_search_history(limit?) → [{query, timestamp, count}, ...]
fn get_search_history(lua: &Lua, limit: Option<u32>) -> LuaResult<Value> {
    let hist = get_history();
    let h = hist.read().unwrap();
    let limit = limit.unwrap_or(20) as usize;
    let tbl = lua.create_table()?;
    for (i, entry) in h.entries.iter().take(limit).enumerate() {
        let e = lua.create_table()?;
        e.set("query", entry.query.as_str())?;
        e.set("timestamp", entry.timestamp)?;
        e.set("count", entry.count)?;
        tbl.set(i + 1, e)?;
    }
    Ok(Value::Table(tbl))
}

/// ext.storage.save_search(name, query) — 保存搜索
fn save_search(_lua: &Lua, (name, query): (String, String)) -> LuaResult<Value> {
    let hist = get_history();
    let mut h = hist.write().unwrap();
    h.saved.push(SavedSearch { name, query });
    Ok(Value::Boolean(true))
}

/// ext.storage.get_saved_searches() → [{name, query}, ...]
fn get_saved_searches(lua: &Lua, _: ()) -> LuaResult<Value> {
    let hist = get_history();
    let h = hist.read().unwrap();
    let tbl = lua.create_table()?;
    for (i, ss) in h.saved.iter().enumerate() {
        let e = lua.create_table()?;
        e.set("name", ss.name.as_str())?;
        e.set("query", ss.query.as_str())?;
        tbl.set(i + 1, e)?;
    }
    Ok(Value::Table(tbl))
}

/// ext.storage.get_search_suggestions(prefix, limit?) → ["suggestion1", ...]
fn get_search_suggestions(lua: &Lua, (prefix, limit): (String, Option<u32>)) -> LuaResult<Value> {
    let hist = get_history();
    let h = hist.read().unwrap();
    let limit = limit.unwrap_or(5) as usize;
    let prefix_lower = prefix.to_lowercase();
    let tbl = lua.create_table()?;
    let mut count = 0usize;
    for entry in &h.entries {
        if entry.query.to_lowercase().starts_with(&prefix_lower) {
            count += 1;
            tbl.set(count, entry.query.as_str())?;
            if count >= limit {
                break;
            }
        }
    }
    Ok(Value::Table(tbl))
}

pub(crate) fn register_search_functions(lua: &Lua, storage: &Table) -> LuaResult<()> {
    storage.set("add_search", lua.create_function(add_search)?)?;
    storage.set("get_search_history", lua.create_function(get_search_history)?)?;
    storage.set("save_search", lua.create_function(save_search)?)?;
    storage.set("get_saved_searches", lua.create_function(get_saved_searches)?)?;
    storage.set("get_search_suggestions", lua.create_function(get_search_suggestions)?)?;
    storage.set("parse_query", lua.create_function(lua_parse_query)?)?;
    Ok(())
}

// ═══════════════════════════════════════
// IMAP 风格查询字符串解析
// ═══════════════════════════════════════

/// 解析 IMAP 风格查询字符串为 SearchQuery
///
/// 支持语法:
///   from:xxx  to:xxx  subject:xxx  body:xxx
///   is:read  is:unread  is:starred
///   has:attachment  has:attachments
///   after:YYYY-MM-DD  before:YYYY-MM-DD
///   folder:xxx  tag:xxx
///   剩余文本作为全文搜索
pub fn parse_query_string(input: &str) -> SearchQuery {
    let mut q = SearchQuery {
        text: None,
        folder: None,
        account_id: None,
        is_read: None,
        is_starred: None,
        has_attachments: None,
        tags: None,
        date_from: None,
        date_to: None,
        limit: 50,
        offset: 0,
        sort_by: SortBy::DateDesc,
    };

    if input.is_empty() {
        return q;
    }

    let mut remaining = input.to_string();

    // 布尔操作符
    type BoolOp = (&'static str, fn(&mut SearchQuery));
    let bool_ops: &[BoolOp] = &[
        ("is:read", |q| q.is_read = Some(true)),
        ("is:unread", |q| q.is_read = Some(false)),
        ("is:starred", |q| q.is_starred = Some(true)),
        ("has:attachment", |q| q.has_attachments = Some(true)),
        ("has:attachments", |q| q.has_attachments = Some(true)),
    ];

    for &(pattern, setter) in bool_ops {
        if remaining.contains(pattern) {
            setter(&mut q);
            remaining = remaining.replace(pattern, "");
        }
    }

    // Extract value operators
    macro_rules! extract_val {
        ($prefix:expr, $setter:expr) => {
            while let Some(pos) = remaining.find($prefix) {
                let after = &remaining[pos + $prefix.len()..];
                let val = if let Some(stripped) = after.strip_prefix('"') {
                    stripped.find('"').map(|end| stripped[..end].to_string())
                } else {
                    after.split_whitespace().next().map(|s| s.to_string())
                };
                if let Some(v) = val {
                    let is_quoted = after.starts_with('"');
                    let full_len = $prefix.len() + if is_quoted { v.len() + 2 } else { v.len() };
                    remaining.replace_range(pos..pos + full_len, "");
                    $setter(&mut q, v);
                } else {
                    break;
                }
            }
        };
    }

    extract_val!("from:", |q: &mut SearchQuery, v: String| {
        q.text = Some(match q.text.take() {
            Some(existing) => format!("{existing} from:{v}"),
            None => format!("from:{v}"),
        });
    });
    extract_val!("to:", |q: &mut SearchQuery, v: String| {
        q.text = Some(match q.text.take() {
            Some(existing) => format!("{existing} to:{v}"),
            None => format!("to:{v}"),
        });
    });
    extract_val!("subject:", |q: &mut SearchQuery, v: String| {
        q.text = Some(match q.text.take() {
            Some(existing) => format!("{existing} subject:{v}"),
            None => format!("subject:{v}"),
        });
    });
    extract_val!("body:", |q: &mut SearchQuery, v: String| {
        q.text = Some(match q.text.take() {
            Some(existing) => format!("{existing} {v}"),
            None => v,
        });
    });
    extract_val!("after:", |q: &mut SearchQuery, v: String| {
        if let Some(ts) = parse_date(&v) {
            q.date_from = Some(ts);
        }
    });
    extract_val!("before:", |q: &mut SearchQuery, v: String| {
        if let Some(ts) = parse_date(&v) {
            q.date_to = Some(ts);
        }
    });
    extract_val!("folder:", |q: &mut SearchQuery, v: String| {
        q.folder = Some(v);
    });
    extract_val!("tag:", |q: &mut SearchQuery, v: String| {
        q.tags.get_or_insert_with(Vec::new).push(v);
    });

    // Clean up remaining text
    let remaining = remaining
        .replace(" AND ", " ")
        .replace(" OR ", " ");
    let remaining = remaining.trim_start_matches("NOT ");
    let remaining = remaining.trim();

    if !remaining.is_empty() {
        q.text = Some(match q.text.take() {
            Some(existing) => format!("{existing} {remaining}"),
            None => remaining.to_string(),
        });
    }

    q
}

/// 解析 YYYY-MM-DD 日期为 Unix 时间戳
fn parse_date(s: &str) -> Option<i64> {
    let parts: Vec<&str> = s.split('-').collect();
    if parts.len() != 3 {
        return None;
    }
    let year: i32 = parts[0].parse().ok()?;
    let month: u32 = parts[1].parse().ok()?;
    let day: u32 = parts[2].parse().ok()?;
    if !(1..=12).contains(&month) || !(1..=31).contains(&day) {
        return None;
    }
    let days = days_since_epoch(year, month, day)?;
    Some(days * 86400)
}

fn days_since_epoch(year: i32, month: u32, day: u32) -> Option<i64> {
    // 直接计算自 1970-01-01 以来的天数
    let y = year as i64;
    let m = month as i64;
    let d = day as i64;

    const MONTH_DAYS: [i64; 13] = [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];

    // 从 1970 到 year-1 的总天数
    let mut days = 0i64;
    for yr in 1970..y {
        days += if is_leap(yr) { 366 } else { 365 };
    }

    // 加上当年 month 之前的月份天数
    for mo in 1..m {
        days += MONTH_DAYS[mo as usize];
        if mo == 2 && is_leap(y) {
            days += 1;
        }
    }

    // day-1: 1970-01-01 是第 0 天
    Some(days + d - 1)
}

fn is_leap(y: i64) -> bool {
    (y % 4 == 0 && y % 100 != 0) || y % 400 == 0
}

fn lua_parse_query(lua: &Lua, input: String) -> LuaResult<Table> {
    let q = parse_query_string(&input);
    let tbl = lua.create_table()?;
    if let Some(ref text) = q.text { tbl.set("text", text.as_str())?; }
    if let Some(ref folder) = q.folder { tbl.set("folder", folder.as_str())?; }
    if let Some(is_read) = q.is_read { tbl.set("is_read", is_read)?; }
    if let Some(is_starred) = q.is_starred { tbl.set("is_starred", is_starred)?; }
    if let Some(has_att) = q.has_attachments { tbl.set("has_attachments", has_att)?; }
    if let Some(ref tags) = q.tags {
        let tags_tbl = lua.create_table()?;
        for (i, tag) in tags.iter().enumerate() {
            tags_tbl.set(i + 1, tag.as_str())?;
        }
        tbl.set("tags", tags_tbl)?;
    }
    if let Some(date_from) = q.date_from { tbl.set("date_from", date_from)?; }
    if let Some(date_to) = q.date_to { tbl.set("date_to", date_to)?; }
    Ok(tbl)
}

pub fn folder_to_facet(folder: &str) -> String {
    if folder.is_empty() {
        String::new()
    } else if folder.starts_with('/') {
        folder.to_string()
    } else {
        format!("/{}", folder)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parse_empty_query() {
        let q = parse_query_string("");
        assert!(q.text.is_none());
        assert!(q.folder.is_none());
        assert!(q.is_read.is_none());
    }

    #[test]
    fn parse_fulltext_only() {
        let q = parse_query_string("hello world");
        assert_eq!(q.text.as_deref(), Some("hello world"));
    }

    #[test]
    fn parse_from_to() {
        let q = parse_query_string("from:alice to:bob");
        assert_eq!(q.text.as_deref(), Some("from:alice to:bob"));
    }

    #[test]
    fn parse_is_read() {
        let q = parse_query_string("is:read");
        assert_eq!(q.is_read, Some(true));
        assert!(q.text.is_none());
    }

    #[test]
    fn parse_is_unread() {
        let q = parse_query_string("is:unread");
        assert_eq!(q.is_read, Some(false));
    }

    #[test]
    fn parse_is_starred() {
        let q = parse_query_string("is:starred");
        assert_eq!(q.is_starred, Some(true));
    }

    #[test]
    fn parse_has_attachment() {
        let q = parse_query_string("has:attachment");
        assert_eq!(q.has_attachments, Some(true));
    }

    #[test]
    fn parse_folder() {
        let q = parse_query_string("folder:inbox");
        assert_eq!(q.folder.as_deref(), Some("inbox"));
    }

    #[test]
    fn parse_tags() {
        let q = parse_query_string("tag:important tag:work");
        assert_eq!(q.tags.as_ref().unwrap().len(), 2);
    }

    #[test]
    fn days_since_epoch_basic() {
        // 1970-01-01 = day 0
        assert_eq!(days_since_epoch(1970, 1, 1), Some(0));
        // 1970-01-02 = day 1
        assert_eq!(days_since_epoch(1970, 1, 2), Some(1));
        // 2024-01-01 = day 19723
        assert_eq!(days_since_epoch(2024, 1, 1), Some(19723));
        // 2024-01-15 = day 19737
        assert_eq!(days_since_epoch(2024, 1, 15), Some(19737));
    }

    #[test]
    fn parse_date_after() {
        let q = parse_query_string("after:2024-01-15");
        assert!(q.date_from.is_some());
        let ts = q.date_from.unwrap();
        assert_eq!(ts, 19737 * 86400);
    }

    #[test]
    fn parse_date_before() {
        let q = parse_query_string("before:2024-12-31");
        assert!(q.date_to.is_some());
    }

    #[test]
    fn parse_combined() {
        let q = parse_query_string("from:alice is:starred after:2024-06-01 meeting");
        assert_eq!(q.is_starred, Some(true));
        assert!(q.date_from.is_some());
        // "from:alice" and "meeting" should be in text
        let text = q.text.as_deref().unwrap();
        assert!(text.contains("from:alice"));
        assert!(text.contains("meeting"));
    }

    #[test]
    fn parse_quoted_value() {
        let q = parse_query_string(r#"from:"Alice Smith""#);
        assert_eq!(q.text.as_deref(), Some("from:Alice Smith"));
    }

    #[test]
    fn parse_date_valid() {
        assert!(parse_date("2024-01-01").is_some());
        assert!(parse_date("2024-13-01").is_none());
        assert!(parse_date("not-a-date").is_none());
    }

    #[test]
    fn folder_to_facet_slash() {
        assert_eq!(folder_to_facet("inbox"), "/inbox");
        assert_eq!(folder_to_facet("/inbox"), "/inbox");
        assert_eq!(folder_to_facet(""), "");
    }
}
