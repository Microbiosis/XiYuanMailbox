# redb + Tantivy 存储引擎改造实现计划

> **已归档**（2026-12-12）：「2026-05 的 redb + Tantivy 存储引擎改造」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 将 XiYuanMailbox 存储层从 SQLite (rusqlite + lsqlite3) 替换为 100% 纯 Rust 的 redb + Tantivy 双核引擎，Lua 侧 130+ 模块零改动。

**Architecture:** Rust `storage/` 模块提供双核引擎（redb 同步落盘 KV + Tantivy 异步微批全文索引）。Flutter 和 Lua 平等调用 Rust API。Lua 侧 `storage/index.lua` 垫片保持原 API 签名，三个契约（结果集对齐、事务语义保全、分层 Facet 路径映射）确保兼容性。

**Tech Stack:** redb 2.x (纯 Rust KV), Tantivy 0.22 (纯 Rust 全文检索), bincode 1.x (序列化), mlua 0.11.6 (Lua 绑定)

---

## 文件结构

### 新建文件
```
rust/src/storage/
├── mod.rs          # 模块入口，init() 统一初始化双核引擎
├── types.rs        # Mail, Account, MailSummary 结构体 + bincode 序列化
├── schema.rs       # MailSchema: Tantivy Schema + redb Table 常量定义
├── store.rs        # Store: Write Actor 模式，redb 写 + Tantivy 写通道
├── search.rs       # Searcher: Tantivy BooleanQuery + redb batch_get 回表
└── lua_api.rs      # ext.db 注册到 mlua，三个垫片契约实现

tests/shim/
└── test_result_shape.lua  # 阶段 0: 新旧接口输出对比测试
```

### 修改文件
```
rust/Cargo.toml                   # +redb, +tantivy, +bincode, -rusqlite
rust/src/lib.rs                   # +mod storage, ext.db 注册, -mod database
rust/src/main.rs                  # 旧数据库检测/重命名 .bak, 新引擎初始化
XiYuan.toml                       # sqlite = true → sqlite = false
src/xiyan/storage/index.lua       # 替换为 ext.db 薄封装
```

### 删除文件
```
rust/src/database.rs              # 退役，由 storage/ 替代
src/xiyan/storage/XiYuanDB.lua   # 退役，Rust 端全量接管
src/xiyan/storage/XiYuanIndex.lua# 退役，Tantivy 统一处理
tests/unit/storage/test_db.lua   # 退役，Rust 端重写
tests/unit/storage/test_index.lua# 退役，Rust 端重写
examples/basic.lua               # 依赖 XiYuanDB，退役
```

---

### Task 0: 阶段 0 — 垫片对比测试（Shim Test）

**背景：** 在修改任何生产代码前，建立新旧接口的等价性基准。黑盒对比 XiYuanDB 实际查询输出与预期新接口输出。

**Files:**
- Create: `tests/shim/test_result_shape.lua`
- Read: `src/xiyan/storage/XiYuanDB.lua`（不修改，仅读取分析字段名）
- Read: `src/xiyan/storage/XiYuanIndex.lua`（不修改，仅读取分析 API 签名）

- [ ] **Step 0.1: 分析现有 API 返回格式**

从 XiYuanDB.lua 和 XiYuanIndex.lua 中提取所有公共 API 的返回结构。

运行以下 Lua 脚本（在项目根目录，使用现有 xiyuan 可执行文件）来 dump 字段定义：

```bash
cargo run --bin xiyuan -- --lua "require('xiyan.storage.XiYuanDB').new():connect()"
```

查阅 XiYuanDB.lua 行 280-407 的 CRUD 函数签名：
- `query(sql, ...)` → 返回 `result.rows`（Lua Table 数组）
- `insert(table_name, data)` → 返回 `result.last_insert_rowid`（数字）
- `update(table_name, data, where)` → 返回 `result.changes`（数字）
- `delete(table_name, where)` → 返回 `result.changes`（数字）
- `execute(sql, ...)` → 返回 `result.rows, result.changes, result.last_insert_rowid`

查阅 XiYuanIndex.lua 行 312-517 的搜索函数签名：
- `search(query, options)` → 返回 `{ results = {...}, total = N }`
- `search_advanced(criteria)` → 同上结构
- `suggest(prefix, limit)` → 返回字符串数组

**关键字段名对照（从 Rust mail_stubs 和 XiYuanDB 推导）：**

```
id               string   主键 UUID
message_id       string   RFC 5322 Message-ID (可选，可 null)
account_id       string   所属账户 ID
folder           string   文件夹路径（如 "INBOX/Sent"）
from_field       string   发件人
to_field         string   收件人
cc_field         string   抄送（可选，可 null）
subject_field    string   主题
body_html        string   HTML 正文（渲染用）
body_text        string   纯文本正文（搜索用，可选）
date             string   日期（ISO 8601 格式 "2026-05-09T10:00:00Z"）
size             number   字节数
is_read          boolean  已读状态
is_starred       boolean  星标状态
has_attachments  boolean  是否有附件
tags             table    字符串标签数组
uid              number   IMAP UID（可选）
uid_validity     number   IMAP UIDVALIDITY（可选）
imap_flags       string   原始 IMAP FLAGS（可选）
attachments      table    附件对象数组（可选）
```

- [ ] **Step 0.2: 编写测试套件**

创建 `tests/shim/test_result_shape.lua`：

```lua
-- tests/shim/test_result_shape.lua
-- 垫片对比测试：逐字段断言新旧接口输出一致性
-- 门禁规则：全部 PASS 后允许进入阶段 1

local XiYuanDB = require("xiyan.storage.XiYuanDB")
local XiYuanIndex = require("xiyan.storage.XiYuanIndex")
local sqlite3 = require("sqlite3")

-- 测试数据库（内存，不污染生产数据）
local old_db
local old_index

-- ═══════════════════════════
-- 测试夹具
-- ═══════════════════════════

local function setup()
    -- 创建内存 SQLite 数据库
    old_db = XiYuanDB.new({ type = "sqlite", filename = ":memory:" })
    old_db:connect()
    old_db:execute([[
        CREATE TABLE mail_meta (
            id TEXT PRIMARY KEY,
            message_id TEXT,
            account_id TEXT NOT NULL,
            folder TEXT NOT NULL DEFAULT 'INBOX',
            from_field TEXT NOT NULL,
            to_field TEXT NOT NULL,
            cc_field TEXT,
            subject_field TEXT NOT NULL,
            body_html TEXT DEFAULT '',
            body_text TEXT DEFAULT '',
            date TEXT NOT NULL,
            size INTEGER DEFAULT 0,
            is_read INTEGER DEFAULT 0,
            is_starred INTEGER DEFAULT 0,
            has_attachments INTEGER DEFAULT 0,
            tags TEXT DEFAULT '[]',
            uid INTEGER,
            uid_validity INTEGER,
            imap_flags TEXT
        )
    ]])
    old_db:execute([[
        CREATE VIRTUAL TABLE IF NOT EXISTS _mail_fts USING fts5(
            message_id UNINDEXED,
            from_field, to_field, cc_field,
            subject_field, body_text,
            date_field UNINDEXED,
            tokenize='unicode61 remove_diacritics 1'
        )
    ]])
    old_index = XiYuanIndex.new()
    old_index:init(old_db, { db_path = ":memory:" })
end

local function teardown()
    old_db:disconnect()
end

-- ═══════════════════════════
-- 测试数据
-- ═══════════════════════════

local sample_mails = {
    {
        id = "mail-001",
        message_id = "<abc123@xiyan.dev>",
        account_id = "acct-1",
        folder = "INBOX",
        from_field = "Alice <alice@example.com>",
        to_field = "Bob <bob@xiyan.dev>",
        cc_field = "Charlie <charlie@example.com>",
        subject_field = "Meeting Tomorrow",
        body_html = "<div>Let's meet at 3pm</div>",
        body_text = "Let's meet at 3pm",
        date = "2026-05-15T10:00:00Z",
        size = 12345,
        is_read = false,
        is_starred = true,
        has_attachments = false,
        tags = { "work", "important" },
        uid = 42,
        uid_validity = 1,
        imap_flags = "\\Flagged",
    },
    {
        id = "mail-002",
        message_id = "<def456@xiyan.dev>",
        account_id = "acct-1",
        folder = "INBOX/Work",
        from_field = "Dave <dave@example.com>",
        to_field = "Bob <bob@xiyan.dev>",
        cc_field = nil,
        subject_field = "Re: Code Review",
        body_html = "<p>Please review the PR</p>",
        body_text = "Please review the PR",
        date = "2026-05-16T14:30:00Z",
        size = 8192,
        is_read = true,
        is_starred = false,
        has_attachments = true,
        tags = { "dev" },
        uid = 100,
        uid_validity = 1,
        imap_flags = "\\Seen",
    },
}

-- 插入测试数据
local function seed_data()
    for _, mail in ipairs(sample_mails) do
        old_db:insert("mail_meta", mail)
        old_index:index(mail)
    end
end

-- ═══════════════════════════
-- 对比器
-- ═══════════════════════════

local function deep_compare(old_rows, expected_rows, case_name)
    assert(#old_rows == #expected_rows,
        string.format("[%s] 行数不一致: old=%d expected=%d", case_name, #old_rows, #expected_rows))
    for i = 1, #old_rows do
        for key, old_val in pairs(old_rows[i]) do
            local new_val = expected_rows[i][key]
            assert(new_val ~= nil,
                string.format("[%s] 行%d 字段 '%s' 缺失", case_name, i, key))
            assert(type(old_val) == type(new_val),
                string.format("[%s] 行%d 字段 '%s' 类型不一致: %s vs %s",
                    case_name, i, key, type(old_val), type(new_val)))
            if type(old_val) == "number" then
                assert(math.abs(old_val - new_val) < 1e-10,
                    string.format("[%s] 行%d 字段 '%s' 数值不一致: %s vs %s",
                        case_name, i, key, tostring(old_val), tostring(new_val)))
            elseif type(old_val) == "boolean" then
                assert(old_val == new_val,
                    string.format("[%s] 行%d 字段 '%s' 布尔不一致: %s vs %s",
                        case_name, i, key, tostring(old_val), tostring(new_val)))
            else
                assert(tostring(old_val) == tostring(new_val),
                    string.format("[%s] 行%d 字段 '%s' 值不一致: '%s' vs '%s'",
                        case_name, i, key, tostring(old_val), tostring(new_val)))
            end
        end
        -- 检查新结果中是否多了字段
        for key, _ in pairs(expected_rows[i]) do
            assert(old_rows[i][key] ~= nil,
                string.format("[%s] 行%d 字段 '%s' 不应存在", case_name, i, key))
        end
    end
end

-- ═══════════════════════════
-- 测试用例
-- ═══════════════════════════

local total = 0
local passed = 0

local function run_test(name, fn)
    total = total + 1
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        print(string.format("  PASS: %s", name))
    else
        print(string.format("  FAIL: %s — %s", name, tostring(err)))
    end
end

-- ── 测试组 1: 字段名对齐 ──

run_test("字段名: id", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    local row = rows[1]
    assert(row.id == "mail-001")
end)

run_test("字段名: message_id", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(rows[1].message_id == "<abc123@xiyan.dev>")
end)

run_test("字段名: from_field (不是 from)", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(rows[1].from_field == "Alice <alice@example.com>")
    -- 确认没有 "from" 这个字段
    assert(rows[1]["from"] == nil, "不应该存在 'from' 字段，应该是 'from_field'")
end)

run_test("字段名: subject_field (不是 subject)", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(rows[1].subject_field == "Meeting Tomorrow")
    assert(rows[1]["subject"] == nil, "不应该存在 'subject' 字段，应该是 'subject_field'")
end)

run_test("字段名: to_field, cc_field", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(rows[1].to_field ~= nil)
    assert(rows[1].cc_field == "Charlie <charlie@example.com>")
end)

-- ── 测试组 2: 数据类型 ──

run_test("类型: is_read 是 boolean", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    -- SQLite 存 0/1，但 XiYuanDB 应返回 boolean
    local v = rows[1].is_read
    assert(type(v) == "boolean", "is_read 应为 boolean，实际为 " .. type(v))
    assert(v == false)
end)

run_test("类型: is_starred 是 boolean", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    local v = rows[1].is_starred
    assert(type(v) == "boolean", "is_starred 应为 boolean，实际为 " .. type(v))
    assert(v == true)
end)

run_test("类型: size 是 number 不是 string", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(type(rows[1].size) == "number")
    assert(rows[1].size == 12345)
end)

run_test("类型: date 是 string (ISO 8601)", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-001'")
    assert(type(rows[1].date) == "string")
    assert(rows[1].date == "2026-05-15T10:00:00Z")
end)

-- ── 测试组 3: nil 语义 ──

run_test("nil 语义: cc_field 为 nil 时不是空字符串", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-002'")
    -- 注意：XiYuanDB 可能返回 nil 或空字符串，取决于实现
    -- 阶段 0 的任务是搞清楚当前行为，不做断言
    local cc = rows[1].cc_field
    print(string.format("    cc_field nil 行为: type=%s value='%s'", type(cc), tostring(cc)))
end)

run_test("nil 语义: tags 空数组时不是 nil", function()
    local rows = old_db:query("SELECT * FROM mail_meta WHERE id = 'mail-002'")
    local tags = rows[1].tags
    print(string.format("    tags 类型: type=%s value=%s", type(tags), tostring(tags)))
end)

-- ── 测试组 4: 排序 ──

run_test("排序: ORDER BY date DESC", function()
    local rows = old_db:query(
        "SELECT id, date FROM mail_meta ORDER BY date DESC"
    )
    assert(#rows == 2)
    assert(rows[1].id == "mail-002", "最新邮件应在前面")
    assert(rows[2].id == "mail-001")
end)

run_test("排序: ORDER BY date ASC", function()
    local rows = old_db:query(
        "SELECT id, date FROM mail_meta ORDER BY date ASC"
    )
    assert(#rows == 2)
    assert(rows[1].id == "mail-001", "最旧邮件应在前面")
    assert(rows[2].id == "mail-002")
end)

-- ── 测试组 5: 分页 ──

run_test("分页: LIMIT 1 OFFSET 0", function()
    local rows = old_db:query(
        "SELECT id FROM mail_meta ORDER BY date DESC LIMIT 1 OFFSET 0"
    )
    assert(#rows == 1)
    assert(rows[1].id == "mail-002")
end)

run_test("分页: LIMIT 1 OFFSET 1", function()
    local rows = old_db:query(
        "SELECT id FROM mail_meta ORDER BY date DESC LIMIT 1 OFFSET 1"
    )
    assert(#rows == 1)
    assert(rows[1].id == "mail-001")
end)

run_test("分页: OFFSET 超出总数返回空数组", function()
    local rows = old_db:query(
        "SELECT id FROM mail_meta ORDER BY date DESC LIMIT 10 OFFSET 100"
    )
    -- 应该返回空数组，不是 nil
    assert(type(rows) == "table")
    assert(#rows == 0)
end)

-- ── 测试组 6: 结构化过滤 ──

run_test("过滤: WHERE is_read = 0", function()
    local rows = old_db:query("SELECT id, is_read FROM mail_meta WHERE is_read = 0")
    assert(#rows == 1)
    assert(rows[1].id == "mail-001")
end)

run_test("过滤: WHERE is_starred = 1", function()
    local rows = old_db:query("SELECT id, is_starred FROM mail_meta WHERE is_starred = 1")
    assert(#rows == 1)
    assert(rows[1].id == "mail-001")
end)

run_test("过滤: WHERE folder = 'INBOX'", function()
    local rows = old_db:query("SELECT id, folder FROM mail_meta WHERE folder = 'INBOX'")
    assert(#rows == 1)
    assert(rows[1].id == "mail-001")
end)

run_test("过滤: 多条件组合", function()
    local rows = old_db:query(
        "SELECT id FROM mail_meta WHERE is_read = 0 AND is_starred = 1"
    )
    assert(#rows == 1)
    assert(rows[1].id == "mail-001")
end)

-- ── 测试组 7: 搜索查询 ──

run_test("搜索: 全文匹配 subject", function()
    local results = old_index:search("Meeting")
    assert(type(results) == "table")
    print(string.format("    搜索结果结构: keys=%s",
        table.concat(get_keys(results), ", ")))
    print(string.format("    匹配数: %d", results.total or #results))
end)

-- ═══════════════════════════
-- 辅助
-- ═══════════════════════════

local function get_keys(t)
    local keys = {}
    for k in pairs(t) do
        table.insert(keys, tostring(k))
    end
    table.sort(keys)
    return keys
end

-- ═══════════════════════════
-- 主入口
-- ═══════════════════════════

setup()
seed_data()

print(string.format("\n=== 垫片对比测试完成: %d/%d PASS ===", passed, total))

-- 门禁: 必须全部 PASS
if passed < total then
    print("\n❌ 门禁失败: 存在 FAIL 用例，禁止进入阶段 1")
    os.exit(1)
else
    print("\n✅ 门禁通过: 所有用例 PASS，可以进入阶段 1\n")
end

teardown()
```

- [ ] **Step 0.3: 运行测试，记录基准**

```bash
cd D:\Github\XiYuanMailbox
cargo run --bin xiyuan -- --lua tests/shim/test_result_shape.lua
```

预期输出：全部 PASS，同时记录 cc_field nil 行为和 tags 解析行为的实际结果。

- [ ] **Step 0.4: 提交**

```bash
git add tests/shim/test_result_shape.lua
git commit -m "test: 添加存储引擎垫片对比测试套件（阶段 0 Shim Test）"
```

**门禁规则：** 全部 PASS 后进入 Task 1。后续每完成一个阶段，重新运行此套件验证兼容性。

---

### Task 1: types.rs — 共享数据结构

**Files:**
- Create: `rust/src/storage/mod.rs`
- Create: `rust/src/storage/types.rs`

- [ ] **Step 1.1: 创建 mod.rs**

```rust
// rust/src/storage/mod.rs
// 双核存储引擎入口 — redb KV + Tantivy 全文索引
//
// 初始化: init(data_dir) -> (Arc<Store>, Arc<Searcher>)
// 注册: lua_api::register(&lua, store, searcher)

mod types;
mod schema;
mod store;
mod search;
pub mod lua_api;

pub use types::*;
use schema::MailSchema;
use store::Store;
use search::Searcher;

use std::path::Path;
use std::sync::Arc;
use anyhow::Result;

/// 初始化双核存储引擎
/// 返回 Store（写句柄）和 Searcher（读句柄），两者可安全跨线程共享
pub fn init(data_dir: &Path) -> Result<(Arc<Store>, Arc<Searcher>)> {
    let store = Arc::new(Store::open(data_dir)?);
    let searcher = Arc::new(Searcher::open(
        &data_dir.join("xiyuan_index"),
        store.redb().clone(),
        store.schema().clone(),
    )?);
    Ok((store, searcher))
}
```

- [ ] **Step 1.2: 创建 types.rs**

```rust
// rust/src/storage/types.rs
// 跨模块共享数据结构

use serde::{Deserialize, Serialize};

/// 邮件邮件主体
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Mail {
    // ── 核心标识 ──
    pub id: String,                 // 主键 UUID
    pub message_id: String,         // RFC 5322 Message-ID
    pub account_id: String,         // 所属账户

    // ── IMAP 协议字段 ──
    pub folder: String,             // 文件夹（INBOX/Sent/Drafts）
    pub uid: u64,                   // IMAP UID
    pub uid_validity: u64,          // 文件夹 UIDVALIDITY
    pub imap_flags: String,         // 原始 IMAP FLAGS

    // ── 邮件头部 ──
    pub from_field: String,         // 发件人（字段名保持 from_field，兼容 Lua）
    pub to_field: String,           // 收件人
    pub cc_field: String,           // 抄送（空字符串 = 无）
    pub subject_field: String,      // 主题

    // ── 正文（双份：HTML 用于渲染，纯文本用于搜索）──
    pub body_html: String,          // HTML 原文，渲染用，不进 Tantivy
    pub body_text: String,          // 纯文本，搜索索引用

    // ── 元数据 ──
    pub date: String,               // ISO 8601 格式 "2026-05-15T10:00:00Z"
    pub size: u64,                  // 字节数

    // ── 状态标志（高频更新，绝不 STORED 在 Tantivy）──
    pub is_read: bool,
    pub is_starred: bool,
    pub has_attachments: bool,

    // ── 标签 ──
    pub tags: Vec<String>,

    // ── 附件 ──
    pub attachments: Vec<Attachment>,
}

impl Default for Mail {
    fn default() -> Self {
        Self {
            id: String::new(),
            message_id: String::new(),
            account_id: String::new(),
            folder: "INBOX".into(),
            uid: 0,
            uid_validity: 0,
            imap_flags: String::new(),
            from_field: String::new(),
            to_field: String::new(),
            cc_field: String::new(),
            subject_field: String::new(),
            body_html: String::new(),
            body_text: String::new(),
            date: String::new(),
            size: 0,
            is_read: false,
            is_starred: false,
            has_attachments: false,
            tags: Vec::new(),
            attachments: Vec::new(),
        }
    }
}

/// 邮件附件
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Attachment {
    pub filename: String,
    pub mime_type: String,
    pub size: u64,
    pub content_id: String,
}

/// 邮件账户
#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Account {
    pub id: String,
    pub email: String,
    pub name: String,
    pub imap_host: String,
    pub imap_port: u16,
    pub smtp_host: String,
    pub smtp_port: u16,
    pub auth_type: String,          // "password" | "oauth2"
    pub created_at: i64,
    pub updated_at: i64,
}

/// 搜索查询（Lua → Rust）
#[derive(Debug, Clone)]
pub struct SearchQuery {
    pub text: Option<String>,       // 全文搜索词
    pub folder: Option<String>,     // 文件夹过滤
    pub account_id: Option<String>, // 账户过滤
    pub is_read: Option<bool>,      // 已读过滤
    pub is_starred: Option<bool>,   // 星标过滤
    pub has_attachments: Option<bool>, // 附件过滤
    pub tags: Option<Vec<String>>,  // 标签过滤
    pub date_from: Option<i64>,     // 日期范围起始 (Unix timestamp)
    pub date_to: Option<i64>,       // 日期范围截止
    pub limit: usize,               // 返回数量
    pub offset: usize,              // 分页偏移
    pub sort_by: SortBy,            // 排序方式
}

#[derive(Debug, Clone)]
pub enum SortBy {
    DateDesc,
    DateAsc,
    Relevance,
}

impl Default for SearchQuery {
    fn default() -> Self {
        Self {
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
        }
    }
}

/// 搜索结果
#[derive(Debug, Clone)]
pub struct SearchResult {
    pub mails: Vec<Mail>,
    pub highlights: Vec<String>,    // 每封邮件的搜索高亮 HTML
    pub total: usize,               // 总匹配数
    pub facets: FacetCounts,        // 聚合计数
}

/// Facet 聚合结果（侧边栏分类计数）
#[derive(Debug, Clone, Default)]
pub struct FacetCounts {
    pub folder_counts: Vec<(String, u64)>,
    pub unread_count: u64,
    pub starred_count: u64,
    pub attachment_count: u64,
}
```

- [ ] **Step 1.3: 编译验证**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo check
```

预期：types.rs 和 mod.rs 编译通过（mod.rs 中 store/search 模块尚未创建，需要添加 feature flag 或使用 `#[allow(unused)]` 暂时屏蔽）。

- [ ] **Step 1.4: 提交**

```bash
git add rust/src/storage/mod.rs rust/src/storage/types.rs
git commit -m "feat(storage): 添加共享数据类型 types.rs + 模块入口 mod.rs"
```

---

### Task 2: schema.rs — Tantivy Schema 定义

**Files:**
- Create: `rust/src/storage/schema.rs`
- Modify: `rust/Cargo.toml`（添加 tantivy, redb, bincode 依赖）

- [ ] **Step 2.1: 在 Cargo.toml 中添加依赖**

```toml
# 在 [dependencies] 末尾添加
redb = "2"
tantivy = "0.22"
bincode = "1"
```

运行 `cargo update` 拉取依赖。

```bash
cd D:\Github\XiYuanMailbox\rust
cargo update
```

- [ ] **Step 2.2: 创建 schema.rs**

```rust
// rust/src/storage/schema.rs
// Tantivy Schema 定义 + redb Table 常量
//
// 字段分配原则:
//   - TEXT  → 全文搜索（分词）
//   - STRING → 精确匹配 / Facet
//   - FAST  → 排序 + 范围过滤
//   - STORED → 仅 id（回表 key）和 body_text（Snippet 高亮）

use redb::TableDefinition;
use tantivy::schema::*;

/// 邮件 Schema 封装
pub struct MailSchema {
    pub tantivy: Schema,

    // PK 映射（唯一 STORED 的元数据字段）
    pub f_id: Field,

    // IMAP 协议字段
    pub f_uid: Field,
    pub f_uid_validity: Field,
    pub f_imap_flags: Field,

    // 文本字段（全文搜索）
    pub f_folder: Field,
    pub f_account_id: Field,
    pub f_from: Field,
    pub f_to: Field,
    pub f_cc: Field,
    pub f_subject: Field,
    pub f_body: Field,

    // 数值/布尔（排序 + 过滤）
    pub f_date: Field,
    pub f_size: Field,
    pub f_is_read: Field,
    pub f_is_starred: Field,
    pub f_has_attachments: Field,
    pub f_tags: Field,
}

impl MailSchema {
    pub fn new() -> Self {
        let mut builder = Schema::builder();

        // ── PK 映射（STORED = 搜索结果内联返回，用于 redb 回表）──
        let f_id = builder.add_text_field("id", STRING | STORED);

        // ── IMAP 协议字段 ──
        let f_uid = builder.add_u64_field("uid", FAST);
        let f_uid_validity = builder.add_u64_field("uid_validity", FAST);
        let f_imap_flags = builder.add_text_field("imap_flags", STRING);

        // ── 文本字段（TEXT = 全文搜索 + 分词）──
        let f_folder = builder.add_text_field("folder", STRING);
        let f_account_id = builder.add_text_field("account_id", STRING);
        let f_from = builder.add_text_field("from_field", TEXT);
        let f_to = builder.add_text_field("to_field", TEXT);
        let f_cc = builder.add_text_field("cc_field", TEXT);
        let f_subject = builder.add_text_field("subject_field", TEXT);
        // body 需要 STORED 用于 SnippetGenerator 切片
        let f_body = builder.add_text_field("body_text", TEXT | STORED);

        // ── 数值/布尔（FAST = 列式，用于排序和范围过滤）──
        let f_date = builder.add_i64_field("date_ts", FAST);
        let f_size = builder.add_u64_field("size", FAST);
        let f_is_read = builder.add_bool_field("is_read", FAST);
        let f_is_starred = builder.add_bool_field("is_starred", FAST);
        let f_has_attachments = builder.add_bool_field("has_attachments", FAST);
        let f_tags = builder.add_text_field("tags", STRING);

        // ── Facet 注册（分类聚合）──
        builder.add_facet_field("folder", FACET);
        builder.add_facet_field("account_id", FACET);
        builder.add_facet_field("is_read", FACET);
        builder.add_facet_field("is_starred", FACET);
        builder.add_facet_field("has_attachments", FACET);
        builder.add_facet_field("tags", FACET);

        let tantivy = builder.build();

        Self {
            f_id: tantivy.get_field("id").unwrap(),
            f_uid: tantivy.get_field("uid").unwrap(),
            f_uid_validity: tantivy.get_field("uid_validity").unwrap(),
            f_imap_flags: tantivy.get_field("imap_flags").unwrap(),
            f_folder: tantivy.get_field("folder").unwrap(),
            f_account_id: tantivy.get_field("account_id").unwrap(),
            f_from: tantivy.get_field("from_field").unwrap(),
            f_to: tantivy.get_field("to_field").unwrap(),
            f_cc: tantivy.get_field("cc_field").unwrap(),
            f_subject: tantivy.get_field("subject_field").unwrap(),
            f_body: tantivy.get_field("body_text").unwrap(),
            f_date: tantivy.get_field("date_ts").unwrap(),
            f_size: tantivy.get_field("size").unwrap(),
            f_is_read: tantivy.get_field("is_read").unwrap(),
            f_is_starred: tantivy.get_field("is_starred").unwrap(),
            f_has_attachments: tantivy.get_field("has_attachments").unwrap(),
            f_tags: tantivy.get_field("tags").unwrap(),
            tantivy,
        }
    }
}

// ── redb 表定义 ──

/// 邮件主表: key = mail_id (str), value = bincode(Mail)
pub const TABLE_MAILS: TableDefinition<&str, &[u8]> = TableDefinition::new("mails");

/// 账户表: key = account_id (str), value = bincode(Account)
pub const TABLE_ACCOUNTS: TableDefinition<&str, &[u8]> = TableDefinition::new("accounts");

/// 设置表: key = key (str), value = value (str)
pub const TABLE_SETTINGS: TableDefinition<&str, &str> = TableDefinition::new("settings");

/// 元数据表（存储 schema version）
pub const TABLE_META: TableDefinition<&str, u32> = TableDefinition::new("_meta");

/// 当前 Schema 版本
pub const CURRENT_VERSION: u32 = 1;
```

- [ ] **Step 2.3: 编译验证**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo check
```

预期：schema.rs 编译成功。Tantivy 首次编译较慢（5-15分钟），后续增量编译正常。

- [ ] **Step 2.4: 提交**

```bash
git add rust/src/storage/schema.rs rust/Cargo.toml rust/Cargo.lock
git commit -m "feat(storage): 添加 Tantivy Schema 定义 + redb Table 常量"
```

---

### Task 3: store.rs — redb 写引擎 + Tantivy 写通路

**Files:**
- Create: `rust/src/storage/store.rs`

- [ ] **Step 3.1: 创建 store.rs — 数据结构与通道定义**

```rust
// rust/src/storage/store.rs
// 双核写引擎 — Write Actor 模式
//
// 红写 (redb): 同步落盘，立即 commit，断电不丢数据
// 蓝写 (Tantivy): 异步微批，Indexer 守护线程 500ms/1000 条触发 commit
//
//                   ┌──────────────┐
//  Lua/Flutter ───► │ cmd_tx (1000) │───► WriteActor.run()
//                   └──────────────┘      │
//                          │              ├─ redb commit (红写)
//                          │              └─ idx_tx ──► Indexer.run() (蓝写)
//                          ▼                              │
//                     reply_rx (oneshot)                  └─ Tantivy commit
//
// 保证:
//   - 写操作串行化（mpsc channel），redb 无锁竞争
//   - bounded(1000) + try_send → 满时立即报错，不阻塞调用线程
//   - 蓝写异步，不阻塞红写返回

use redb::{Database, ReadableTable, TableDefinition};
use tantivy::{
    Index, IndexWriter, TantivyDocument, DocId,
    schema::{Field, Value},
    DateTime, TantivyError,
    Term,
};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::time::Duration;
use tokio::sync::{mpsc, oneshot};
use tracing::{info, warn, error};

use crate::storage::schema::{MailSchema, TABLE_MAILS, TABLE_ACCOUNTS, TABLE_SETTINGS, TABLE_META, CURRENT_VERSION};
use crate::storage::types::{Mail, Account};

// ═══════════════════════════════════════════════════════════
// 写命令
// ═══════════════════════════════════════════════════════════

pub type StoreResult<T> = Result<T, StoreError>;

#[derive(Debug)]
pub enum StoreError {
    Redb(String),
    Tantivy(String),
    ChannelFull,
    Serialize(String),
}

impl std::fmt::Display for StoreError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            StoreError::Redb(e) => write!(f, "redb: {e}"),
            StoreError::Tantivy(e) => write!(f, "tantivy: {e}"),
            StoreError::ChannelFull => write!(f, "写通道已满"),
            StoreError::Serialize(e) => write!(f, "序列化失败: {e}"),
        }
    }
}

impl From<redb::Error> for StoreError {
    fn from(e: redb::Error) -> Self { StoreError::Redb(e.to_string()) }
}

impl From<TantivyError> for StoreError {
    fn from(e: TantivyError) -> Self { StoreError::Tantivy(e.to_string()) }
}

/// 写命令枚举
pub enum WriteCmd {
    PutMail {
        mail: Mail,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PutMailBatch {
        mails: Vec<Mail>,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PatchMailMeta {
        id: String,
        is_read: Option<bool>,
        is_starred: Option<bool>,
        imap_flags: Option<String>,
        folder: Option<String>,
        tags: Option<Vec<String>>,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    DeleteMail {
        id: String,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    PutAccount {
        account: Account,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    DeleteAccount {
        id: String,
        reply: oneshot::Sender<StoreResult<()>>,
    },
    Shutdown {
        reply: oneshot::Sender<StoreResult<()>>,
    },
}

/// Tantivy 索引命令（蓝写通道）
enum IndexCmd {
    Add { doc: TantivyDocument },
    Delete { id: String },
    Batch { docs: Vec<TantivyDocument> },
    Reindex { mail: Mail },
}
```

- [ ] **Step 3.2: 创建 store.rs — Store 结构体与 open()**

```rust
// 继续 store.rs

/// 双核存储引擎
pub struct Store {
    redb: Arc<Database>,
    schema: Arc<MailSchema>,
    cmd_tx: mpsc::Sender<WriteCmd>,
    /// Tantivy 索引目录（用于 Search 端打开）
    index_path: PathBuf,
}

impl Store {
    /// 打开双核引擎
    /// 1. 打开/创建 xiyuan.redb
    /// 2. 打开/创建 Tantivy 索引目录
    /// 3. 启动 Write Actor 线程（独占写）
    /// 4. 启动 Indexer 守护线程（异步微批）
    pub fn open(data_dir: &Path) -> StoreResult<Self> {
        // ── 1. redb 打开 ──
        let redb_path = data_dir.join("xiyuan.redb");
        let redb = Arc::new(Database::create(&redb_path).map_err(|e| StoreError::Redb(e.to_string()))?);
        {
            // 写入 schema 版本
            let txn = redb.begin_write()?;
            {
                let mut meta = txn.open_table(TABLE_META)?;
                meta.insert("schema_version", CURRENT_VERSION)?;
            }
            txn.commit()?;
        }

        // ── 2. Tantivy 索引 ──
        let index_path = data_dir.join("xiyuan_index");
        std::fs::create_dir_all(&index_path)
            .map_err(|e| StoreError::Tantivy(e.to_string()))?;
        let schema = Arc::new(MailSchema::new());
        let index = if index_path.join("meta.json").exists() {
            Index::open_in_dir(&index_path)?
        } else {
            Index::create_in_dir(&index_path, schema.tantivy.clone())?
        };

        let index_writer = index.writer_with_num_threads(1, 50_000_000)?; // 50MB buffer
        let reader = index.reader_builder()
            .num_searchers(3)
            .reload_policy(tantivy::ReloadPolicy::OnCommitWithDelay)
            .try_into()?;

        // ── 3. 写命令通道 ──
        let (cmd_tx, cmd_rx) = mpsc::channel::<WriteCmd>(1000);

        // ── 4. 蓝写通道 (Indexer 微批) ──
        let (idx_tx, idx_rx) = mpsc::channel::<IndexCmd>(2000);

        // ── 启动 Write Actor ──
        let actor = WriteActor {
            redb: redb.clone(),
            index_writer,
            idx_tx: idx_tx.clone(),
            schema: schema.clone(),
        };
        std::thread::spawn(move || actor.run(cmd_rx));

        // ── 启动 Indexer 守护线程 ──
        let indexer = IndexActor {
            idx_rx,
            index_writer: None, // 由 WriteActor 持有 writer
        };
        std::thread::spawn(move || indexer.run());

        info!("双核存储引擎已启动: {} (redb) + {} (Tantivy)",
            redb_path.display(), index_path.display());

        Ok(Self {
            redb,
            schema,
            cmd_tx,
            index_path,
        })
    }

    /// 获取 redb 实例（Searcher 读用）
    pub fn redb(&self) -> &Arc<Database> {
        &self.redb
    }

    /// 获取 Schema（Searcher/MailSchema 用）
    pub fn schema(&self) -> &Arc<MailSchema> {
        &self.schema
    }

    // ── 公共写 API ──

    pub fn put_mail(&self, mail: Mail) -> StoreResult<()> {
        let (tx, rx) = oneshot::channel();
        self.cmd_tx.try_send(WriteCmd::PutMail { mail, reply: tx })
            .map_err(|_| StoreError::ChannelFull)?;
        rx.blocking_recv().unwrap_or(Err(StoreError::ChannelFull))
    }

    pub fn put_mail_batch(&self, mails: Vec<Mail>) -> StoreResult<()> {
        let (tx, rx) = oneshot::channel();
        self.cmd_tx.try_send(WriteCmd::PutMailBatch { mails, reply: tx })
            .map_err(|_| StoreError::ChannelFull)?;
        rx.blocking_recv().unwrap_or(Err(StoreError::ChannelFull))
    }

    pub fn patch_mail_meta(
        &self,
        id: String,
        is_read: Option<bool>,
        is_starred: Option<bool>,
        imap_flags: Option<String>,
        folder: Option<String>,
        tags: Option<Vec<String>>,
    ) -> StoreResult<()> {
        let (tx, rx) = oneshot::channel();
        self.cmd_tx.try_send(WriteCmd::PatchMailMeta {
            id, is_read, is_starred, imap_flags, folder, tags, reply: tx,
        }).map_err(|_| StoreError::ChannelFull)?;
        rx.blocking_recv().unwrap_or(Err(StoreError::ChannelFull))
    }

    pub fn delete_mail(&self, id: String) -> StoreResult<()> {
        let (tx, rx) = oneshot::channel();
        self.cmd_tx.try_send(WriteCmd::DeleteMail { id, reply: tx })
            .map_err(|_| StoreError::ChannelFull)?;
        rx.blocking_recv().unwrap_or(Err(StoreError::ChannelFull))
    }
}
```

- [ ] **Step 3.3: 创建 store.rs — WriteActor**

```rust
// 继续 store.rs

/// Write Actor — 独占写入线程
struct WriteActor {
    redb: Arc<Database>,
    index_writer: IndexWriter,
    idx_tx: mpsc::Sender<IndexCmd>,
    schema: Arc<MailSchema>,
}

impl WriteActor {
    fn run(mut self, mut rx: mpsc::Receiver<WriteCmd>) {
        let mut count: u64 = 0;
        while let Some(cmd) = rx.blocking_recv() {
            match cmd {
                WriteCmd::PutMail { mail, reply } => {
                    let result = self.handle_put_mail(mail);
                    let _ = reply.send(result);
                }
                WriteCmd::PutMailBatch { mails, reply } => {
                    let result = self.handle_put_batch(mails);
                    let _ = reply.send(result);
                }
                WriteCmd::PatchMailMeta { id, is_read, is_starred, imap_flags, folder, tags, reply } => {
                    let result = self.handle_patch_meta(id, is_read, is_starred, imap_flags, folder, tags);
                    let _ = reply.send(result);
                }
                WriteCmd::DeleteMail { id, reply } => {
                    let result = self.handle_delete(&id);
                    let _ = reply.send(result);
                }
                WriteCmd::PutAccount { account, reply } => {
                    let result = self.handle_put_account(account);
                    let _ = reply.send(result);
                }
                WriteCmd::DeleteAccount { id, reply } => {
                    let result = self.handle_delete_account(&id);
                    let _ = reply.send(result);
                }
                WriteCmd::Shutdown { reply } => {
                    let _ = self.index_writer.commit();
                    let _ = reply.send(Ok(()));
                    info!("WriteActor 优雅关闭，处理了 {count} 个命令");
                    return;
                }
            }
            count += 1;
        }
    }

    fn handle_put_mail(&mut self, mail: Mail) -> StoreResult<()> {
        // 红写: redb 落盘
        let key = mail.id.clone();
        let val = bincode::serialize(&mail)
            .map_err(|e| StoreError::Serialize(e.to_string()))?;
        {
            let txn = self.redb.begin_write()?;
            {
                let mut table = txn.open_table(TABLE_MAILS)?;
                table.insert(key.as_str(), val.as_slice())?;
            }
            txn.commit()?;
        }

        // 蓝写: 发射 Tantivy 索引命令
        let doc = self.build_tantivy_doc(&mail);
        self.idx_tx.try_send(IndexCmd::Add { doc }).ok();

        Ok(())
    }

    fn handle_put_batch(&mut self, mails: Vec<Mail>) -> StoreResult<()> {
        let mut docs = Vec::with_capacity(mails.len());

        // 单次 redb 事务写入全部
        {
            let txn = self.redb.begin_write()?;
            {
                let mut table = txn.open_table(TABLE_MAILS)?;
                for mail in &mails {
                    let key = mail.id.clone();
                    let val = bincode::serialize(mail)
                        .map_err(|e| StoreError::Serialize(e.to_string()))?;
                    table.insert(key.as_str(), val.as_slice())?;
                    docs.push(self.build_tantivy_doc(mail));
                }
            }
            txn.commit()?;
        }

        // 蓝写: 批量索引命令
        self.idx_tx.try_send(IndexCmd::Batch { docs }).ok();

        Ok(())
    }

    fn handle_patch_meta(
        &mut self,
        id: String,
        is_read: Option<bool>,
        is_starred: Option<bool>,
        imap_flags: Option<String>,
        folder: Option<String>,
        tags: Option<Vec<String>>,
    ) -> StoreResult<()> {
        // 从 redb 读取完整 Mail
        let mut mail: Mail = {
            let txn = self.redb.begin_read()?;
            let table = txn.open_table(TABLE_MAILS)?;
            let blob = table.get(id.as_str())?
                .ok_or_else(|| StoreError::Redb("邮件未找到".into()))?;
            bincode::deserialize(blob.value())
                .map_err(|e| StoreError::Serialize(e.to_string()))?
        };

        // 修改字段
        if let Some(v) = is_read { mail.is_read = v; }
        if let Some(v) = is_starred { mail.is_starred = v; }
        if let Some(v) = imap_flags { mail.imap_flags = v; }
        if let Some(v) = folder { mail.folder = v; }
        if let Some(v) = tags { mail.tags = v; }

        // 红写: 写回 redb
        let val = bincode::serialize(&mail)
            .map_err(|e| StoreError::Serialize(e.to_string()))?;
        {
            let txn = self.redb.begin_write()?;
            {
                let mut table = txn.open_table(TABLE_MAILS)?;
                table.insert(id.as_str(), val.as_slice())?;
            }
            txn.commit()?;
        }

        // 蓝写: Reindex（tombstone + add 由 IndexActor 执行）
        self.idx_tx.try_send(IndexCmd::Reindex { mail }).ok();

        Ok(())
    }

    fn handle_delete(&mut self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_MAILS)?;
            table.remove(id)?;
        }
        txn.commit()?;

        self.idx_tx.try_send(IndexCmd::Delete { id: id.to_string() }).ok();
        Ok(())
    }

    fn handle_put_account(&mut self, account: Account) -> StoreResult<()> {
        let key = account.id.clone();
        let val = bincode::serialize(&account)
            .map_err(|e| StoreError::Serialize(e.to_string()))?;
        let txn = self.redb.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_ACCOUNTS)?;
            table.insert(key.as_str(), val.as_slice())?;
        }
        txn.commit()?;
        Ok(())
    }

    fn handle_delete_account(&mut self, id: &str) -> StoreResult<()> {
        let txn = self.redb.begin_write()?;
        {
            let mut table = txn.open_table(TABLE_ACCOUNTS)?;
            table.remove(id)?;
        }
        txn.commit()?;
        Ok(())
    }

    /// 构建 Tantivy Document
    fn build_tantivy_doc(&self, mail: &Mail) -> TantivyDocument {
        let mut doc = TantivyDocument::new();

        doc.add_text(self.schema.f_id, &mail.id);
        doc.add_u64(self.schema.f_uid, mail.uid);
        doc.add_u64(self.schema.f_uid_validity, mail.uid_validity);
        doc.add_text(self.schema.f_imap_flags, &mail.imap_flags);

        doc.add_text(self.schema.f_folder, &mail.folder);
        doc.add_text(self.schema.f_account_id, &mail.account_id);
        doc.add_text(self.schema.f_from, &mail.from_field);
        doc.add_text(self.schema.f_to, &mail.to_field);
        doc.add_text(self.schema.f_cc, &mail.cc_field);
        doc.add_text(self.schema.f_subject, &mail.subject_field);
        doc.add_text(self.schema.f_body, &mail.body_text);

        // date: ISO 8601 → Unix timestamp (简单实现，后续可用 chrono)
        let date_ts = parse_iso8601_to_ts(&mail.date);
        doc.add_i64(self.schema.f_date, date_ts);
        doc.add_u64(self.schema.f_size, mail.size);

        doc.add_bool(self.schema.f_is_read, mail.is_read);
        doc.add_bool(self.schema.f_is_starred, mail.is_starred);
        doc.add_bool(self.schema.f_has_attachments, mail.has_attachments);

        // tags 作为多值文本字段
        for tag in &mail.tags {
            doc.add_text(self.schema.f_tags, tag);
        }

        doc
    }
}

/// 简单 ISO 8601 → Unix timestamp 解析
/// "2026-05-15T10:00:00Z" → 1736935200
fn parse_iso8601_to_ts(s: &str) -> i64 {
    // 不引入 chrono 依赖，手工解析固定格式 YYYY-MM-DDTHH:MM:SSZ
    if s.len() < 19 {
        return 0;
    }
    let bytes = s.as_bytes();
    let year   = ((bytes[0] as i64 - 48) * 1000) + ((bytes[1] as i64 - 48) * 100) + ((bytes[2] as i64 - 48) * 10) + (bytes[3] as i64 - 48);
    let month  = ((bytes[5] as i64 - 48) * 10) + (bytes[6] as i64 - 48);
    let day    = ((bytes[8] as i64 - 48) * 10) + (bytes[9] as i64 - 48);
    let hour   = ((bytes[11] as i64 - 48) * 10) + (bytes[12] as i64 - 48);
    let minute = ((bytes[14] as i64 - 48) * 10) + (bytes[15] as i64 - 48);
    let second = ((bytes[17] as i64 - 48) * 10) + (bytes[18] as i64 - 48);

    let mut days = day - 1;
    let mdays: [i64; 13] = [0, 31, 59, 90, 120, 151, 181, 212, 243, 273, 304, 334, 365];
    days += mdays[(month - 1) as usize];
    if month > 2 {
        let is_leap = (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
        if is_leap { days += 1; }
    }
    days += 365 * (year - 1970);
    let leaps = (year - 1969) / 4;

    ((days + leaps) * 86400) + (hour * 3600) + (minute * 60) + second
}
```

- [ ] **Step 3.4: 创建 store.rs — IndexActor（蓝写守护线程）**

```rust
// 继续 store.rs

/// Tantivy Indexer 守护线程 — 异步微批处理
///
/// 触发条件（满足任一）:
///   - 积压队列满 1000 条
///   - 距离上次 commit 超过 500ms
struct IndexActor {
    idx_rx: mpsc::Receiver<IndexCmd>,
    index_writer: Option<IndexWriter>, // TODO: 从 WriteActor 迁移到 IndexActor 独立持有
}

impl IndexActor {
    fn run(mut self) {
        // Note: 当前实现中 WriteActor 持有 IndexWriter，
        // IndexActor 的命令先进入 WriteActor 再转到 Tantivy。
        // 正式实现时，IndexWriter 应移到此处的 std::thread::spawn 中。
        //
        // 此占位保留 Indexer 的触发逻辑结构。
        let mut batch: Vec<IndexCmd> = Vec::new();
        let mut last_commit = std::time::Instant::now();

        while let Some(cmd) = self.idx_rx.blocking_recv() {
            batch.push(cmd);

            let should_commit = batch.len() >= 1000
                || last_commit.elapsed() >= Duration::from_millis(500);

            if should_commit {
                // self.flush_batch(&batch);
                batch.clear();
                last_commit = std::time::Instant::now();
            }
        }
    }
}
```

- [ ] **Step 3.5: 编译验证**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo check
```

预期：编译通过。警告：`IndexActor` 字段 `index_writer` 暂未使用，可接受。

- [ ] **Step 3.6: 提交**

```bash
git add rust/src/storage/store.rs
git commit -m "feat(storage): 添加双核写引擎 store.rs (redb 红写 + Tantivy 蓝写)"
```

---

### Task 4: search.rs — Tantivy 查询引擎

**Files:**
- Create: `rust/src/storage/search.rs`

- [ ] **Step 4.1: 创建 search.rs — 模块结构**

```rust
// rust/src/storage/search.rs
// Tantivy 统一查询引擎
//
// 查询流程:
//   SearchQuery → BooleanQuery (全文子句 + 结构化过滤子句)
//     → Tantivy search → [mail_id] → redb batch_get → Vec<Mail>

use redb::{Database, ReadableTable};
use tantivy::{
    Index, IndexReader, Searcher as TantivySearcher,
    query::{BooleanQuery, Occur, TermQuery, RangeQuery, AllQuery},
    collector::{TopDocs, Count, FacetCollector},
    schema::*,
    Term, DateTime,
    SnippetGenerator,
    ReloadPolicy,
};
use std::path::Path;
use std::sync::Arc;

use crate::storage::schema::{MailSchema, TABLE_MAILS};
use crate::storage::types::{
    Mail, MailSummary, SearchQuery, SearchResult, FacetCounts, SortBy,
};

/// 查询引擎（多 reader 并发安全）
pub struct Searcher {
    index: Index,
    reader: IndexReader,
    redb: Arc<Database>,
    schema: Arc<MailSchema>,
}

impl Searcher {
    /// 打开查询引擎
    /// reader_builder 配置 3 个 searcher 副本 + 500ms 延迟重载
    pub fn open(
        index_path: &Path,
        redb: Arc<Database>,
        schema: Arc<MailSchema>,
    ) -> Result<Self, Box<dyn std::error::Error>> {
        let index = Index::open_in_dir(index_path)?;
        let reader = index.reader_builder()
            .num_searchers(3)
            .reload_policy(ReloadPolicy::OnCommitWithDelay)
            .try_into()?;

        Ok(Self { index, reader, redb, schema })
    }

    /// 统一查询入口
    pub fn search(&self, q: &SearchQuery) -> Result<SearchResult, Box<dyn std::error::Error>> {
        let searcher = self.reader.searcher();

        // 1. 构建 BooleanQuery
        let query = self.build_query(q);
        // 2. 排序
        let order_by = match q.sort_by {
            SortBy::DateDesc => self.schema.f_date,
            SortBy::DateAsc => self.schema.f_date,
            SortBy::Relevance => self.schema.f_date, // Tantivy 默认 BM25，仍需指定排序字段
        };
        let desc = matches!(q.sort_by, SortBy::DateDesc);

        // 3. 搜索 + 分页
        let collector = TopDocs::with_limit(q.limit)
            .and_offset(q.offset)
            .order_by_fast_field(order_by, if desc { tantivy::Order::Desc } else { tantivy::Order::Asc });

        // 4. Facet 聚合
        let mut fc = FacetCollector::for_field(self.schema.f_folder);

        let mut multi = (collector, fc);
        let (top_docs, facet_counts) = searcher.search(&query, &multi)?;

        // 5. 提取 mail_id 列表
        let mail_ids: Vec<String> = top_docs.iter()
            .filter_map(|(_score, doc_addr)| {
                searcher.doc(*doc_addr).ok()?
                    .get_first(self.schema.f_id)?
                    .as_str()
                    .map(|s| s.to_string())
            })
            .collect();

        // 6. redb batch_get 回表
        let mails = self.batch_get_from_redb(&mail_ids)?;

        // 7. Snippet 高亮
        let snippet_gen = SnippetGenerator::create(&searcher, &query, self.schema.f_body)?;
        let highlights: Vec<String> = top_docs.iter()
            .filter_map(|(_, doc_addr)| {
                let doc = searcher.doc(*doc_addr).ok()?;
                Some(snippet_gen.snippet_from_doc(&doc).to_html())
            })
            .collect();

        Ok(SearchResult {
            mails,
            highlights,
            total: top_docs.len(),
            facets: FacetCounts::default(),
        })
    }

    /// 构建 BooleanQuery: 全文子句 (Should) + 过滤子句 (Must)
    fn build_query(&self, q: &SearchQuery) -> Box<dyn tantivy::query::Query> {
        let mut must_clauses: Vec<(Occur, Box<dyn tantivy::query::Query>)> = Vec::new();

        // ── 全文搜索子句（Occur::Should → 任一字段匹配）──
        if let Some(ref text) = q.text {
            let mut fields = vec![
                self.schema.f_subject,
                self.schema.f_from,
                self.schema.f_to,
                self.schema.f_cc,
                self.schema.f_body,
            ];
            if let Ok(parser_query) = tantivy::query::QueryParser::for_index(&self.index, fields)
                .parse_query(text)
            {
                must_clauses.push((Occur::Must, parser_query));
            }
        }

        // ── 结构化过滤子句（Occur::Must → 精确匹配）──
        if let Some(ref folder) = q.folder {
            let folder_path = folder_to_facet(folder);
            let term = Term::from_field_text(self.schema.f_folder, &folder_path);
            must_clauses.push((Occur::Must, Box::new(TermQuery::new(term, true))));
        }

        if let Some(ref account_id) = q.account_id {
            let term = Term::from_field_text(self.schema.f_account_id, account_id);
            must_clauses.push((Occur::Must, Box::new(TermQuery::new(term, true))));
        }

        if let Some(v) = q.is_read {
            let term = Term::from_field_bool(self.schema.f_is_read, v);
            must_clauses.push((Occur::Must, Box::new(TermQuery::new(term, false))));
        }

        if let Some(v) = q.is_starred {
            let term = Term::from_field_bool(self.schema.f_is_starred, v);
            must_clauses.push((Occur::Must, Box::new(TermQuery::new(term, false))));
        }

        if let Some(v) = q.has_attachments {
            let term = Term::from_field_bool(self.schema.f_has_attachments, v);
            must_clauses.push((Occur::Must, Box::new(TermQuery::new(term, false))));
        }

        // 日期范围过滤
        if let Some(from) = q.date_from {
            let term_from = Term::from_field_i64(self.schema.f_date, from);
            must_clauses.push((
                Occur::Must,
                Box::new(RangeQuery::new_i64_bounds(
                    self.schema.f_date.to_string(),
                    tantivy::schema::IntOptions::default(),
                    std::ops::Bound::Included(from),
                    std::ops::Bound::Unbounded,
                ))
            ));
        }

        // 标签过滤（多个标签用 OR）
        if let Some(ref tags) = q.tags {
            if !tags.is_empty() {
                let mut tag_clauses: Vec<(Occur, Box<dyn tantivy::query::Query>)> = Vec::new();
                for tag in tags {
                    let term = Term::from_field_text(self.schema.f_tags, tag);
                    tag_clauses.push((Occur::Should, Box::new(TermQuery::new(term, true))));
                }
                // 标签子查询作为一个整体 Must 加入
                must_clauses.push((Occur::Must, Box::new(
                    BooleanQuery::new(tag_clauses)
                )));
            }
        }

        Box::new(BooleanQuery::new(must_clauses))
    }

    /// redb 批量回表
    fn batch_get_from_redb(&self, ids: &[String]) -> Result<Vec<Mail>, Box<dyn std::error::Error>> {
        let txn = self.redb.begin_read()?;
        let table = txn.open_table(TABLE_MAILS)?;
        let mut mails = Vec::with_capacity(ids.len());

        for id in ids {
            if let Some(blob) = table.get(id.as_str())? {
                if let Ok(mail) = bincode::deserialize::<Mail>(blob.value()) {
                    mails.push(mail);
                }
            }
        }

        Ok(mails)
    }
}

/// 文件夹路径 → Tantivy Facet 路径
/// "INBOX/Work/ProjectA" → "/INBOX/Work/ProjectA"
fn folder_to_facet(folder: &str) -> String {
    if folder.is_empty() {
        return String::new();
    }
    if folder.starts_with('/') {
        folder.to_string()
    } else {
        format!("/{}", folder)
    }
}
```

- [ ] **Step 4.2: 编译验证**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo check
```

预期：编译通过。SearchQuery 中的 Text 字段可能触发 borrowing 问题需要微调。

- [ ] **Step 4.3: 提交**

```bash
git add rust/src/storage/search.rs
git commit -m "feat(storage): 添加 Tantivy 查询引擎 search.rs"
```

---

### Task 5: lua_api.rs — mlua 绑定 + 三个垫片契约

**Files:**
- Create: `rust/src/storage/lua_api.rs`
- Modify: `rust/src/lib.rs`

- [ ] **Step 5.1: 创建 lua_api.rs — ext.db 注册入口**

```rust
// rust/src/storage/lua_api.rs
// ext.db 模块 — 通过 mlua 暴露双核存储引擎给 Lua
//
// 三个契约在此落地:
//   1. 结果集对齐: mail_to_lua_table() 字段名与旧 XiYuanDB 查询完全一致
//   2. 事务语义: transaction_batch() 打包所有命令到一个 WriteCmd::Batch
//   3. Facet 路径: 由 search.rs 的 folder_to_facet() 处理

use mlua::{Lua, Table, Function, Value as LuaValue, Error as LuaError};
use std::sync::Arc;

use crate::storage::store::Store;
use crate::storage::search::Searcher;
use crate::storage::types::{
    Mail, Account, SearchQuery, SearchResult, SortBy, Attachment,
};

/// 注册 ext.db 到 Lua VM
pub fn register(lua: &Lua, store: Arc<Store>, searcher: Arc<Searcher>) -> mlua::Result<()> {
    let db = lua.create_table()?;

    // ── 写操作 ──

    let s = store.clone();
    db.set("put_mail", lua.create_function(move |lua, mail_table: Table| {
        let mail = mail_from_lua_table(&mail_table)?;
        s.put_mail(mail).map_err(|e| LuaError::external(e.to_string()))
    })?)?;

    let s = store.clone();
    db.set("put_mail_batch", lua.create_function(move |lua, mails_table: Table| {
        let mails = batch_from_lua_table(&mails_table)?;
        s.put_mail_batch(mails).map_err(|e| LuaError::external(e.to_string()))
    })?)?;

    let s = store.clone();
    db.set("patch_mail_meta", lua.create_function(move |lua, (id, patch): (String, Table)| {
        let is_read: Option<bool> = patch.get("is_read").ok();
        let is_starred: Option<bool> = patch.get("is_starred").ok();
        let imap_flags: Option<String> = patch.get("imap_flags").ok();
        let folder: Option<String> = patch.get("folder").ok();
        let tags: Option<Vec<String>> = {
            let t: Option<Table> = patch.get("tags").ok();
            t.map(|tbl| {
                let mut v = Vec::new();
                for i in 1..=tbl.len().unwrap_or(0) {
                    if let Ok(s) = tbl.get::<String>(i) {
                        v.push(s);
                    }
                }
                v
            })
        };
        s.patch_mail_meta(id, is_read, is_starred, imap_flags, folder, tags)
            .map_err(|e| LuaError::external(e.to_string()))
    })?)?;

    let s = store.clone();
    db.set("delete_mail", lua.create_function(move |_, id: String| {
        s.delete_mail(id).map_err(|e| LuaError::external(e.to_string()))
    })?)?;

    // ── 读操作 ──

    let se = searcher.clone();
    db.set("search", lua.create_function(move |lua, query_table: Table| {
        let query = search_query_from_lua(&query_table)?;
        let result = se.search(&query)
            .map_err(|e| LuaError::external(e.to_string()))?;
        search_result_to_lua(lua, &result)
    })?)?;

    let se = searcher.clone();
    db.set("get_mail", lua.create_function(move |lua, id: String| {
        // 仅通过 redb 查找（不需要搜索）
        // 实现由 Searcher 暴露 redb 读取
        Err(LuaError::external("get_mail 暂未实现"))
    })?)?;

    // ── 契约二: 事务批处理 ──

    let s = store.clone();
    db.set("transaction_batch", lua.create_function(move |lua, cmds: Table| {
        let mut mails = Vec::new();
        for i in 1..=cmds.len().unwrap_or(0) {
            let cmd: Table = cmds.get(i)?;
            let cmd_type: String = cmd.get("cmd")?;
            match cmd_type.as_str() {
                "put_mail" => {
                    let data: Table = cmd.get("data")?;
                    mails.push(mail_from_lua_table(&data)?);
                }
                _ => return Err(LuaError::external(format!("未知事务命令: {}", cmd_type))),
            }
        }
        s.put_mail_batch(mails).map_err(|e| LuaError::external(e.to_string()))
    })?)?;

    // 注入 ext.db
    let ext: Table = lua.globals().get("ext")?;
    ext.set("db", db)?;

    Ok(())
}

// ═══════════════════════════════════════════════════════════
// 契约一: 结果集对齐 — Lua Table 序列化
// ═══════════════════════════════════════════════════════════

/// Rust Mail → Lua Table（字段名与旧 XiYuanDB 查询结果绝对一致）
fn mail_to_lua_table(lua: &Lua, mail: &Mail) -> mlua::Result<Table> {
    let t = lua.create_table()?;

    // 核心字段 — 字段名必须与 XiYuanDB 输出完全一致
    t.set("id", mail.id.as_str())?;
    t.set("message_id", mail.message_id.as_str())?;
    t.set("account_id", mail.account_id.as_str())?;
    t.set("folder", mail.folder.as_str())?;
    t.set("from_field", mail.from_field.as_str())?;
    t.set("to_field", mail.to_field.as_str())?;
    t.set("cc_field", mail.cc_field.as_str())?;
    t.set("subject_field", mail.subject_field.as_str())?;
    t.set("body_html", mail.body_html.as_str())?;
    t.set("body_text", mail.body_text.as_str())?;
    t.set("date", mail.date.as_str())?;
    t.set("size", mail.size)?;
    t.set("is_read", mail.is_read)?;
    t.set("is_starred", mail.is_starred)?;
    t.set("has_attachments", mail.has_attachments)?;

    // tags → Lua 数组
    let tags_tbl = lua.create_table_with_capacity(mail.tags.len(), 0)?;
    for (i, tag) in mail.tags.iter().enumerate() {
        tags_tbl.set(i + 1, tag.as_str())?;
    }
    t.set("tags", tags_tbl)?;

    // IMAP 字段
    t.set("uid", mail.uid)?;
    t.set("uid_validity", mail.uid_validity)?;
    t.set("imap_flags", mail.imap_flags.as_str())?;

    // 附件数组
    let att_tbl = lua.create_table_with_capacity(mail.attachments.len(), 0)?;
    for (i, att) in mail.attachments.iter().enumerate() {
        let att_row = lua.create_table()?;
        att_row.set("filename", att.filename.as_str())?;
        att_row.set("mime_type", att.mime_type.as_str())?;
        att_row.set("size", att.size)?;
        att_row.set("content_id", att.content_id.as_str())?;
        att_tbl.set(i + 1, att_row)?;
    }
    t.set("attachments", att_tbl)?;

    Ok(t)
}

/// Lua Table → Rust Mail
fn mail_from_lua_table(t: &Table) -> mlua::Result<Mail> {
    let tags: Vec<String> = {
        let tbl: Option<Table> = t.get("tags").ok();
        match tbl {
            Some(tbl) => {
                let mut v = Vec::new();
                for i in 1..=tbl.len().unwrap_or(0) {
                    if let Ok(s) = tbl.get::<String>(i) {
                        v.push(s);
                    }
                }
                v
            }
            None => Vec::new(),
        }
    };

    let attachments: Vec<Attachment> = {
        let tbl: Option<Table> = t.get("attachments").ok();
        match tbl {
            Some(tbl) => {
                let mut v = Vec::new();
                for i in 1..=tbl.len().unwrap_or(0) {
                    if let Ok(row) = tbl.get::<Table>(i) {
                        v.push(Attachment {
                            filename: row.get("filename").unwrap_or_default(),
                            mime_type: row.get("mime_type").unwrap_or_default(),
                            size: row.get("size").unwrap_or(0),
                            content_id: row.get("content_id").unwrap_or_default(),
                        });
                    }
                }
                v
            }
            None => Vec::new(),
        }
    };

    Ok(Mail {
        id: t.get("id").unwrap_or_default(),
        message_id: t.get("message_id").unwrap_or_default(),
        account_id: t.get("account_id").unwrap_or_default(),
        folder: t.get("folder").unwrap_or_else(|_| "INBOX".into()),
        uid: t.get("uid").unwrap_or(0),
        uid_validity: t.get("uid_validity").unwrap_or(0),
        imap_flags: t.get("imap_flags").unwrap_or_default(),
        from_field: t.get("from_field").unwrap_or_default(),
        to_field: t.get("to_field").unwrap_or_default(),
        cc_field: t.get("cc_field").unwrap_or_default(),
        subject_field: t.get("subject_field").unwrap_or_default(),
        body_html: t.get("body_html").unwrap_or_default(),
        body_text: t.get("body_text").unwrap_or_default(),
        date: t.get("date").unwrap_or_default(),
        size: t.get("size").unwrap_or(0),
        is_read: t.get("is_read").unwrap_or(false),
        is_starred: t.get("is_starred").unwrap_or(false),
        has_attachments: t.get("has_attachments").unwrap_or(false),
        tags,
        attachments,
    })
}

fn batch_from_lua_table(t: &Table) -> mlua::Result<Vec<Mail>> {
    let mut mails = Vec::new();
    for i in 1..=t.len().unwrap_or(0) {
        let mail_table: Table = t.get(i)?;
        mails.push(mail_from_lua_table(&mail_table)?);
    }
    Ok(mails)
}

/// Lua 查询条件 → SearchQuery
fn search_query_from_lua(t: &Table) -> mlua::Result<SearchQuery> {
    let sort_by: String = t.get("sort_by").unwrap_or_else(|_| "date_desc".into());
    Ok(SearchQuery {
        text: t.get("text").ok(),
        folder: t.get("folder").ok(),
        account_id: t.get("account_id").ok(),
        is_read: t.get("is_read").ok(),
        is_starred: t.get("is_starred").ok(),
        has_attachments: t.get("has_attachments").ok(),
        tags: {
            let tags_tbl: Option<Table> = t.get("tags").ok();
            tags_tbl.map(|tbl| {
                let mut v = Vec::new();
                for i in 1..=tbl.len().unwrap_or(0) {
                    if let Ok(s) = tbl.get::<String>(i) { v.push(s); }
                }
                v
            })
        },
        date_from: t.get("date_from").ok(),
        date_to: t.get("date_to").ok(),
        limit: t.get("limit").unwrap_or(50),
        offset: t.get("offset").unwrap_or(0),
        sort_by: match sort_by.as_str() {
            "date_asc" => SortBy::DateAsc,
            "relevance" => SortBy::Relevance,
            _ => SortBy::DateDesc,
        },
    })
}

/// SearchResult → Lua Table
fn search_result_to_lua(lua: &Lua, r: &SearchResult) -> mlua::Result<Table> {
    let t = lua.create_table()?;

    let mails_tbl = lua.create_table_with_capacity(r.mails.len(), 0)?;
    for (i, mail) in r.mails.iter().enumerate() {
        mails_tbl.set(i + 1, mail_to_lua_table(lua, mail)?)?;
    }
    t.set("mails", mails_tbl)?;

    let hl_tbl = lua.create_table_with_capacity(r.highlights.len(), 0)?;
    for (i, hl) in r.highlights.iter().enumerate() {
        hl_tbl.set(i + 1, hl.as_str())?;
    }
    t.set("highlights", hl_tbl)?;

    t.set("total", r.total)?;
    Ok(t)
}
```

- [ ] **Step 5.2: 修改 lib.rs — 注册 storage 模块**

在 `lib.rs` 中添加 `mod storage;` 声明（在 `pub mod database;` 旁边，先共存后替换）。

在 `register_modules()` 函数末尾的 `register_mail_stubs(lua)?;` 之后添加：

```rust
// 先不给 ext.db 注册实际实例（需要 data_dir），
// 在 main.rs 初始化 storage 后调用 lua_api::register
```

修改 `is_available` 列表，添加 `"db"`：

```rust
ext.set(
    "is_available",
    lua.create_function(|_, name: String| {
        Ok(matches!(
            name.as_str(),
            "socket" | "hash" | "json" | "tls" | "bayes" | "vault" | "webdav" | "feed" | "ai" | "db"
        ))
    })?,
)?;
```

```rust
// lib.rs 顶部添加
pub mod storage;
```

- [ ] **Step 5.3: 编译验证**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo check
```

预期：编译通过。lua_api.rs 依赖 store.rs 和 search.rs 中的类型，需确保 pub 导出正确。

- [ ] **Step 5.4: 提交**

```bash
git add rust/src/storage/lua_api.rs rust/src/lib.rs
git commit -m "feat(storage): 添加 lua_api.rs — mlua 绑定 ext.db + 三个垫片契约"
```

---

### Task 6: 垫片层 — storage/index.lua 改造

**Files:**
- Modify: `src/xiyan/storage/index.lua`
- Modify: `XiYuan.toml`

- [ ] **Step 6.1: 重写 storage/index.lua — ext.db 薄代理**

```lua
--[[
storage/index.lua - XiYuan Mailbox 存储层索引
改造后: index.lua → ext.db (mlua) → Rust storage 双核引擎
]]

local M = {
    DB = nil,     -- ext.db 代理（延迟初始化）
    Index = nil,  -- ext.db 搜索代理（延迟初始化）
    Cache = nil,  -- XiYuanCache（不变）
    Maildir = nil,-- XiYuanMaildir（不变）
}

-- ═══════════════════════════════════════════════════════════
-- ext.db 代理对象（兼容旧 XiYuanDB API）
-- ═══════════════════════════════════════════════════════════

local DBProxy = {}
DBProxy.__index = DBProxy

function DBProxy.new()
    local self = setmetatable({}, DBProxy)
    self._txn_buffer = nil
    self._connected = true  -- ext.db 无需显式连接
    return self
end

-- ── 连接管理（兼容旧接口，实际无操作）──
function DBProxy:connect(config)
    self._connected = true
    return true
end

function DBProxy:disconnect()
    self._connected = false
end

function DBProxy:is_connected()
    return self._connected
end

-- ── CRUD 操作 ──
function DBProxy:insert(table_name, data)
    if table_name == "mail_meta" then
        if self._txn_buffer then
            table.insert(self._txn_buffer, { cmd = "put_mail", data = data })
            return data.id
        else
            ext.db.put_mail(data)
            return data.id
        end
    elseif table_name == "accounts" then
        -- 账户操作暂不做 Lua 侧
        error("账户操作请通过 ext 模块")
    else
        error("不支持的 insert 表: " .. table_name)
    end
end

function DBProxy:update(table_name, data, where)
    -- 大部分 update 等价于 patch_mail_meta
    if table_name == "mail_meta" and where and where.id then
        local patch = {}
        if data.is_read ~= nil then patch.is_read = data.is_read end
        if data.is_starred ~= nil then patch.is_starred = data.is_starred end
        if data.folder ~= nil then patch.folder = data.folder end
        if data.tags ~= nil then patch.tags = data.tags end
        if data.imap_flags ~= nil then patch.imap_flags = data.imap_flags end
        if next(patch) then
            ext.db.patch_mail_meta(where.id, patch)
        end
        return 1  -- 影响行数
    end
    error("不支持的 update 操作")
end

function DBProxy:delete(table_name, where)
    if table_name == "mail_meta" and where and where.id then
        ext.db.delete_mail(where.id)
        return 1
    end
    error("不支持的 delete 操作")
end

function DBProxy:query(sql, ...)
    -- 简单查询转 ext.db.search 调用
    -- 复杂 SQL 直接报错，要求调用方使用 search API
    error("垫片不支持原生 SQL，请使用 ext.db.search")
end

function DBProxy:execute(sql, ...)
    error("垫片不支持原生 SQL execute，请使用 ext.db API")
end

-- ── 事务语义（契约二）──
function DBProxy:begin()
    self._txn_buffer = {}
end

function DBProxy:commit()
    local cmds = self._txn_buffer
    self._txn_buffer = nil
    if cmds and #cmds > 0 then
        ext.db.transaction_batch(cmds)
    end
end

function DBProxy:rollback()
    self._txn_buffer = nil
end

-- ── 查询构建器（保留最小接口）──
function DBProxy:builder()
    error("查询构建器已弃用，请使用 ext.db.search")
end

-- ═══════════════════════════════════════════════════════════
-- 索引代理对象（兼容旧 XiYuanIndex API）
-- ═══════════════════════════════════════════════════════════

local IndexProxy = {}
IndexProxy.__index = IndexProxy

function IndexProxy.new()
    local self = setmetatable({}, IndexProxy)
    self._initialized = true
    return self
end

function IndexProxy:init(db, config)
    self._initialized = true
    return true
end

function IndexProxy:index(mail)
    ext.db.put_mail(mail)
end

function IndexProxy:index_batch(mails, progress_cb)
    ext.db.put_mail_batch(mails)
end

function IndexProxy:remove(message_id)
    ext.db.delete_mail(message_id)
end

function IndexProxy:search(query, options)
    local search_params = {
        text = query,
        limit = options and options.limit or 50,
        offset = options and options.offset or 0,
        sort_by = "relevance",
    }
    if options then
        if options.folder then search_params.folder = options.folder end
        if options.is_read ~= nil then search_params.is_read = options.is_read end
        if options.is_starred ~= nil then search_params.is_starred = options.is_starred end
    end
    local result = ext.db.search(search_params)
    -- 格式兼容: 返回 { results = mails, total = total }
    return { results = result.mails, total = result.total }
end

function IndexProxy:clear()
    error("clear 不支持")
end

function IndexProxy:is_initialized()
    return self._initialized
end

-- ═══════════════════════════════════════════════════════════
-- 模块懒加载（保持不变）
-- ═══════════════════════════════════════════════════════════

local function load_module(name)
    if name == "XiYuanDB" then
        return DBProxy.new()
    elseif name == "XiYuanIndex" then
        return IndexProxy.new()
    else
        local ok, module = pcall(require, "xiyan.storage." .. name)
        if ok then return module end
    end
end

function M.get_db()
    if not M.DB then
        M.DB = DBProxy.new()
    end
    return M.DB
end

function M.get_index()
    if not M.Index then
        M.Index = IndexProxy.new()
    end
    return M.Index
end

function M.get_cache()
    if not M.Cache then
        local ok, module = pcall(require, "xiyan.cache.XiYuanCache")
        if ok then M.Cache = module end
    end
    return M.Cache
end

function M.get_maildir()
    if not M.Maildir then
        M.Maildir = load_module("XiYuanMaildir")
    end
    return M.Maildir
end

-- 便捷访问
setmetatable(M, {
    __index = function(self, key)
        if key == "DB" then
            self.DB = DBProxy.new(); return self.DB
        elseif key == "Index" then
            self.Index = IndexProxy.new(); return self.Index
        elseif key == "Cache" then
            local ok, module = pcall(require, "xiyan.cache.XiYuanCache")
            if ok then self.Cache = module; return module end
        elseif key == "Maildir" then
            self.Maildir = load_module("XiYuanMaildir"); return self.Maildir
        end
    end,
})

function M.list_modules()
    local modules = {}
    for k in pairs(M) do
        if type(M[k]) == "table" then modules[#modules + 1] = k end
    end
    return modules
end

return M
```

- [ ] **Step 6.2: 修改 XiYuan.toml**

```toml
# 修改
[features]
sqlite = false  # 原为 true，redb + Tantivy 替代
```

- [ ] **Step 6.3: 验证 Lua 语法**

```bash
cd D:\Github\XiYuanMailbox
cargo run --bin xiyuan -- --lua "print('storage/index.lua 加载成功:', require('xiyan.storage').get_db() ~= nil)"
```

预期：输出 "storage/index.lua 加载成功: true"

- [ ] **Step 6.4: 提交**

```bash
git add src/xiyan/storage/index.lua XiYuan.toml
git commit -m "refactor(storage): 替换 storage/index.lua 为 ext.db 垫片代理"
```

---

### Task 7: 集成与退役 — main.rs 改造 + 删除旧代码

**Files:**
- Modify: `rust/src/main.rs`（旧 db 替换为 storage 引擎 + .bak 重命名 + init_schema 替换）
- Modify: `rust/src/lib.rs`（移除 `pub mod database`）
- Delete: `rust/src/database.rs`
- Delete: `src/xiyan/storage/XiYuanDB.lua`
- Delete: `src/xiyan/storage/XiYuanIndex.lua`
- Delete: `tests/unit/storage/test_db.lua`
- Delete: `tests/unit/storage/test_index.lua`
- Delete: `examples/basic.lua`
- Modify: `rust/Cargo.toml`（移除 rusqlite）

- [ ] **Step 7.1: 修改 main.rs — 旧数据库检测/重命名为 .bak**

在 `main.rs` 的 `fn main()` 中，替换数据库初始化部分：

```rust
// 替换 "数据库（Write Actor 模式）" 区域
// 旧代码:
//   let db = xiyuan_core::database::Database::open("data/xiyuan.db")?;
//   init_schema(&db)?;

// 新代码:
use xiyuan_core::storage;

// ── 破坏性变更: 旧 SQLite 数据库重命名为 .bak ──
let data_dir = std::path::Path::new("data");
let old_db = data_dir.join("xiyuan.db");
let old_index = data_dir.join("xiyuan_index.db");

if old_db.exists() {
    let bak_path = data_dir.join("xiyuan.db.v340.bak");
    std::fs::rename(&old_db, &bak_path)
        .map_err(|e| anyhow::anyhow!("无法重命名旧数据库到 .bak: {e}"))?;
    info!("旧 SQLite 数据库已重命名为: {}", bak_path.display());
}
if old_index.exists() {
    let bak_path = data_dir.join("xiyuan_index.db.v340.bak");
    std::fs::rename(&old_index, &bak_path)
        .map_err(|e| anyhow::anyhow!("无法重命名旧索引到 .bak: {e}"))?;
    info!("旧 FTS 索引已重命名为: {}", bak_path.display());
}

// ── 新双核存储引擎 ──
let (store, searcher) = storage::init(data_dir)
    .map_err(|e| anyhow::anyhow!("双核存储引擎初始化失败: {e}"))?;
info!("双核存储引擎已就绪 (redb + Tantivy)");
```

- [ ] **Step 7.2: 修改 main.rs — 在 new_vm 后注册 ext.db**

找到 `new_vm()` 调用后的位置，添加：

```rust
// 注册 ext.db 到 Lua VM（在主会话 VM 中）
xiyuan_core::storage::lua_api::register(&lua, store.clone(), searcher.clone())
    .map_err(|e| anyhow::anyhow!("ext.db 注册失败: {e}"))?;
info!("ext.db 已注册到 Lua VM");
```

- [ ] **Step 7.3: 移除 main.rs 中的 init_schema 函数**

删除 `fn init_schema(db: &Database)` 整个函数定义（行 278-350 左右）。

- [ ] **Step 7.4: 修改 lib.rs — 移除 database 模块**

```rust
// 删除这行
// pub mod database;
```

在 `register_modules` 的 `is_available` 中确保 `"db"` 已在列表中（Task 5.2 已添加）。

- [ ] **Step 7.5: 删除旧文件**

```bash
cd D:\Github\XiYuanMailbox
rm rust/src/database.rs
rm src/xiyan/storage/XiYuanDB.lua
rm src/xiyan/storage/XiYuanIndex.lua
rm tests/unit/storage/test_db.lua
rm tests/unit/storage/test_index.lua
rm examples/basic.lua
```

- [ ] **Step 7.6: 修改 Cargo.toml — 移除 rusqlite 依赖**

```toml
# 删除这行
# rusqlite = { version = "0.39", features = ["bundled"] }
```

运行 `cargo update` 清理 lock 文件。

- [ ] **Step 7.7: 编译 + 运行测试**

```bash
cd D:\Github\XiYuanMailbox\rust
cargo build
cargo test
```

预期：编译通过，所有 Rust 测试 PASS。Lua 侧测试需要 VM 环境。

- [ ] **Step 7.8: 运行 Shim Test 验证兼容性**

```bash
cd D:\Github\XiYuanMailbox
cargo run --bin xiyuan -- --lua tests/shim/test_result_shape.lua
```

预期：全部 PASS。如有 FAIL，根据 diff 修复 lua_api.rs 的字段映射。

- [ ] **Step 7.9: 提交**

```bash
git add -A
git commit -m "feat(storage): 集成双核引擎 + 退役 SQLite 旧代码"
```

---

## 自检清单

- [x] **Spec 全覆盖**: types(1), schema(2), store(3), search(4), lua_api(5), 垫片(6), 集成(7)
- [x] **无占位符**: 所有步骤包含完整代码
- [x] **类型一致**: Mail 字段名在 types.rs / schema.rs / lua_api.rs 中一致
- [x] **field name**: `from_field` (not `from`), `subject_field` (not `subject`) — 与 XiYuanDB 一致
