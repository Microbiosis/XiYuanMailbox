# 存储引擎改造设计：SQLite → redb + Tantivy

> **已归档**（2026-12-12）：「2026-05 的 redb + Tantivy 存储引擎改造设计」已完成，结论已被当前实现取代。文中数字与结构为当时状态，不代表现状。
> **现状入口**：[架构与模块](../../../ARCHITECTURE.md) ｜ [文档状态](../../../DOC_INVENTORY.md)

**日期：** 2026-05-17
**版本：** 1.0
**状态：** 设计完成，待审查

---

## 一、目标与动机

将 XiYuanMailbox 的存储层从 **SQLite（双路径：rusqlite + lsqlite3）** 替换为 **100% 纯 Rust 的 redb + Tantivy**，同时完成数据层架构重构。

**核心诉求：**
- 消除 Rust/Lua 双 SQLite 路径的复杂度，不再依赖 lsqlite3 C 库
- 所有数据访问统一走 Rust API，Lua 层纯做业务编排
- 借机重新设计数据模型，清理 Lua 层遗留的数据库抽象代码

**设计约束：**
- Tantivy 承担全部查询职责（全文检索 + 结构化过滤 + 排序 + 聚合），redb 退化为纯 PK→Blob KV 存储

### ⚠️ 破坏性变更（Breaking Change）

**本改造为不可逆的破坏性变更，不提供旧数据库自动迁移。** 原因：

- redb 和 Tantivy 均为纯 Rust 实现，与 SQLite 的 C 链（rusqlite / lsqlite3 / libsqlite3-sys）完全异构
- 双核引擎的数据模型（Tantivy 倒排索引 + Facet 聚合 + redb KV）与 SQLite 关系模型无法一一映射
- 实现自动迁移将引入对 SQLite C 库的编译期依赖，违背"100% 纯 Rust"的目标

**升级行为：**

1. V3.4.0 启动时检测旧数据文件（`data/xiyuan.db`、`data/xiyuan_index.db`）
2. 若存在，将其重命名为 `data/xiyuan.db.v340.bak` 和 `data/xiyuan_index.db.v340.bak`
3. 初始化全新的 redb 数据库（`data/xiyuan.redb`）和 Tantivy 索引目录（`data/xiyuan_index/`）
4. Lua 驱动器检测到空库，自动触发 IMAP 全量重新同步所有账户的全部邮件
5. 旧 `.bak` 文件保留在磁盘上，用户可手动删除或降级恢复（降级需重新编译 V3.3.x）

**用户影响：**
- 升级后首次启动会触发全量 IMAP 同步，耗时取决于邮件量和网络条件
- 本地标签、星标、已读状态丢失（IMAP 服务器端的状态通过 FLAGS 重新同步）
- 本地草稿、离线队列中的未发邮件丢失（后续版本可考虑从 `.bak` 文件单独提取）

---

## 二、架构总览

```
┌──────────────────┐    ┌──────────────────────┐
│   Flutter UI      │    │   Lua 后台态驱动器     │
│                    │    │                        │
│ • 用户交互展示     │    │ • IMAP/SMTP 同步协议   │
│ • 乐观更新        │    │ • 定时任务             │
│ • 状态合并        │    │ • 130+ 业务模块        │
│ • FRB FFI 调用    │    │ • ext.db 调用          │
└────────┬─────────┘    └───────────┬────────────┘
         │ FFI (纳秒级)              │ mlua
         │                          │
         └──────────┬───────────────┘
                    │ 都向下调用 Rust
         ┌──────────▼──────────────┐
         │   api.rs / lua_api.rs    │
         │   统一 API 入口          │
         └──────┬────────┬─────────┘
                │ 红写    │ 蓝写
    ┌───────────▼──┐ ┌──▼──────────────┐
    │   store.rs    │ │   search.rs      │
    │  redb 立即落盘 │ │  Tantivy 微批索引 │
    └──────┬───────┘ └──┬──────────────┘
           │            │
           └─────┬──────┘
                 │
    ┌────────────▼───────────┐
    │  文件系统                │
    │  xiyuan.redb / index/  │
    └────────────────────────┘
```

**层级关系：** Flutter 和 Lua 是平等的调用方，都向下调用 Rust 存储引擎。

---

## 三、Rust 存储模块 (`rust/src/storage/`)

### 3.1 模块清单

```
rust/src/storage/
├── mod.rs          # 模块入口，统一初始化
├── types.rs        # 共享数据结构（Mail, Account, Settings 等）
├── schema.rs       # Tantivy Schema + redb Table 定义，版本管理
├── store.rs        # redb KV 存储 + Tantivy 索引写（Write Actor 模式）
├── search.rs       # Tantivy 统一查询引擎（全文 + 结构化 + 排序 + 聚合）
└── lua_api.rs      # mlua 绑定，暴露 ext.db 给 Lua
```

### 3.2 字段职责矩阵（关键架构决策）

**核心原则：** Tantivy 中除 `id`（PK 映射）和 `body_text`（Snippet 高亮需要原文）外，**绝对不 STORED**。其余字段全部从 redb 出。

| 字段 | Tantivy 角色 | STORED | redb 角色 | 原因 |
|------|-------------|--------|-----------|------|
| `id` | PK 映射 | ✅ 唯一回表 key | ✅ | 搜索结果映射回 redb |
| `uid` | 增量同步锚点 | ❌ | ✅ | IMAP 协议必需 |
| `uid_validity` | 文件夹重分配检测 | ❌ | ✅ | IMAP 协议必需 |
| `imap_flags` | 原始标志搜索 | ❌ | ✅ | 比布尔更细腻 |
| `account_id` | FACET 按账户筛选 | ❌ | ✅ | 列表展示 |
| `folder` | FACET 分层分类 | ❌ | ✅ | 列表展示 |
| `from/to/cc` | TEXT 全文 | ❌ | ✅ | 列表展示 |
| `subject` | TEXT 全文（权重 3.0） | ❌ | ✅ | 列表展示 |
| `body_text` | TEXT 全文 | ✅ Snippet 切片 | ✅ | 搜索高亮需要原文 |
| `date` | FAST 排序 + 范围过滤 | ❌ | ✅ | 列表展示 |
| `size` | FAST 范围过滤 | ❌ | ✅ | 列表展示 |
| `is_read` | FACET 未读计数 | ❌ **绝不 STORED** | ✅ | 高频更新，Tantivy 更新= tombstone+重写 |
| `is_starred` | FACET 星标筛选 | ❌ **绝不 STORED** | ✅ | 高频更新 |
| `has_attachments` | FACET 附件筛选 | ❌ | ✅ | 列表展示 |
| `tags` | FACET 多值标签 | ❌ | ✅ | 列表展示 |
| `body_html` | ❌ 不进 | ❌ **不进 Tantivy** | ✅ | HTML 标签污染倒排索引，仅渲染用 |

### 3.3 Tantivy Schema 构建（schema.rs）

Tantivy 字段类型约定：
- `TEXT` — 全文搜索（分词、倒排索引）
- `STRING` — 精确匹配 / Facet 字段
- `FAST` — 列式存储，用于排序和范围过滤
- `STORED` — 搜索结果内联返回字段值（仅 id 和 body 使用）

IMAP 协议字段（uid, uid_validity, imap_flags）进 Tantivy FAST/STRING，不进 redb 主 blob。

### 3.4 写引擎（store.rs）— CQRS 异步微批处理

**红写（redb 同步落盘）：**
- 接收到写命令后立即在 redb 中修改并 commit
- 哪怕下一秒断电，状态也绝对不丢失
- redb 是 B-Tree 结构，单主键修改极其迅速

**蓝写（Tantivy 异步微批）：**
- 红写完成后，仅向后台 Indexer 通道发射一条命令
- Indexer 守护线程通过 `tokio::select!` 监听两个条件：
  - 积压队列满 1000 条
  - 距离上次刷新超过 500ms
- 满足任一条件时执行 `index_writer.commit()`

**PatchMailMeta（标已读/星标等高频更新）流程：**
1. 从 redb 读完整 Mail blob
2. 修改对应字段（is_read, is_starred 等）
3. 写入 redb（新 blob 覆盖旧 blob）
4. 向 Tantivy Indexer 发送 re-index 命令
5. Indexer 做 tombstone + add_document（Tantivy 不支持原地更新）

**Flutter 层配合：** 乐观更新 + 状态合并，抹平 Tantivy 500ms 延迟差。

### 3.5 查询引擎（search.rs）

统一入口 `search(query)` → 构建 `BooleanQuery`（全文子句 + 结构化过滤子句）→ Tantivy 搜索 → 提取 mail_id 集合 → redb batch_get 回表 → 反序列化完整 Mail 对象。

**查询构成：**
- 全文子句：subject(权重3.0) + from(1.5) + body(1.0)，使用 `QueryParser`
- 过滤子句：folder(is_read/is_starred/has_attachments/tags（TermQuery），date（RangeQuery）全部用 Occur::Must
- 排序：date desc/asc → `order_by_fast_field`；relevance → 默认 BM25

**Snippet 高亮：** 对 `body` 字段使用 `SnippetGenerator` 生成 HTML 高亮片段。

---

## 四、垫片层设计（存储层 API 兼容）

### 4.1 依赖现状

只有 **3 个源文件** 直接依赖 XiYuanDB/XiYuanIndex：

```
src/xiyan/storage/
├── XiYuanDB.lua        ← 定义者（1095行），唯一 SQL 入口
├── XiYuanIndex.lua     ← 依赖 XiYuanDB（744行）
└── index.lua           ← 懒加载门面（113行）
```

130+ 业务模块 **全部数据库无关**，操作内存数据结构或委托协议模块。

### 4.2 垫片策略

修改 `src/xiyan/storage/index.lua`，将懒加载目标从 `XiYuanDB`/`XiYuanIndex` 替换为对 `ext.db` 的薄代理：

```
改造前：index.lua → XiYuanDB.lua → lsqlite3 → xiyuan.db
                 → XiYuanIndex.lua → lsqlite3 → xiyuan_index.db

改造后：index.lua → ext.db (mlua) → store.rs / search.rs
```

`XiYuanDB.lua` 和 `XiYuanIndex.lua` 退役删除。

---

## 五、三个垫片终极契约

### 契约一：结果集对齐（Result Shape Matching）

**问题：** 老代码期望从 XiYuanDB 拿到的是 Lua Table 行数组，字段名必须绝对一致。

**实现（lua_api.rs）：** Rust 侧拿到 Mail 结构体后，通过 mlua 序列化为 Lua Table：

```rust
// Rust Mail → Lua Table（字段名必须与原 XiYuanDB 查询结果一致）
fn mail_to_lua_table<'lua>(lua: &'lua Lua, mail: &Mail) -> mlua::Result<Table<'lua>> {
    let t = lua.create_table()?;
    t.set("id", mail.id.as_str())?;
    t.set("message_id", mail.message_id.as_str())?;
    t.set("account_id", mail.account_id.as_str())?;
    t.set("folder", mail.folder.as_str())?;
    t.set("from_field", mail.from_field.as_str())?;
    t.set("to_field", mail.to_field.as_str())?;
    t.set("cc_field", mail.cc_field.as_str())?;
    t.set("subject_field", mail.subject.as_str())?;
    t.set("body_html", mail.body_html.as_str())?;
    t.set("body_text", mail.body_text.as_str())?;
    t.set("date", mail.date)?;
    t.set("size", mail.size)?;
    t.set("is_read", mail.is_read)?;
    t.set("is_starred", mail.is_starred)?;
    t.set("has_attachments", mail.has_attachments)?;
    t.set("tags", mail.tags.clone())?;
    t.set("uid", mail.uid)?;
    t.set("uid_validity", mail.uid_validity)?;
    t.set("imap_flags", mail.imap_flags.as_str())?;
    Ok(t)
}
```

**验证清单：** 与 `XiYuanDB.lua` 现有查询返回值做逐字段对比，确保字段名、类型、可选性完全一致。

### 契约二：事务语义的退化与保全（Transaction Semantics）

**问题：** 老代码中存在 `db:begin() / db:commit() / db:rollback()` 的事务包装模式。redb 是独占写 Actor 架构，不能直接暴露裸事务给 Lua。

**实现：** 垫片层将 Lua 的连续写操作打包为一个整体 `WriteCmd::Batch`，在 Rust 侧的单次 `WriteTransaction` 内闭环执行：

```rust
// lua_api.rs：事务入口
lua.set("transaction", lua.create_function(move |lua, (txn_table,): (Table,)| {
    // Lua 侧调用：
    // ext.db.transaction(function()
    //     ext.db.put_mail(mail1)
    //     ext.db.put_mail(mail2)
    // end)
    //
    // 实现：在 Rust 侧用一个 Vec<WriteCmd> 收集所有操作
    // Lua 函数执行完毕后，一次性作为 Batch 命令发送给 Write Actor
    // Write Actor 在单个 redb write txn 内执行全部命令
    // 任何一步失败 → 整个 txn 回滚
    Ok(())
})?)?;
```

**Lua 垫片适配（storage/index.lua）：**

```lua
-- 包装 ext.db.transaction，保持原 begin/commit 语义
function DBProxy:begin()
    self._txn_buffer = {}
end

function DBProxy:commit()
    local cmds = self._txn_buffer
    self._txn_buffer = nil
    ext.db.transaction_batch(cmds)  -- 一次性发给 Rust
end

function DBProxy:insert(table_name, data)
    if self._txn_buffer then
        table.insert(self._txn_buffer, {cmd = "insert", table = table_name, data = data})
    else
        ext.db.insert(table_name, data)
    end
end
```

### 契约三：分层 Facet 的路径映射

**问题：** 原 XiYuanSearch 通过 `LIKE 'INBOX/%'` 处理层级文件夹。Tantivy Facet 使用 `/Inbox/Work` 路径格式。

**实现：** 在 search.rs 的查询构建中做路径转换：

```rust
// 输入: folder = "INBOX/Work/ProjectA"
// 输出: Facet::from("/INBOX/Work/ProjectA")

// Tantivy 分层 Facet 查询支持层级通配：
//   搜索 INBOX 及所有子文件夹 → Facet::from("/INBOX") + prefix match
//   搜索 INBOX 一级子文件夹   → Facet::from("/INBOX") + 层级深度限制
fn build_folder_filter(folder: &str) -> FacetQuery {
    let path = folder.replace("/", "/");
    let facet = Facet::from(&format!("/{}", path));
    // 使用 FacetQuery::new + prefix: true 实现层级匹配
}
```

**老代码兼容（垫片层）：**

```lua
-- 老用法：search({ folder = "INBOX/Work" })
-- 垫片将 "INBOX/Work" 映射为 Tantivy Facet 路径 "/INBOX/Work"
-- 子文件夹搜索 "INBOX/%" 映射为 Facet prefix query
```

---

## 六、CQRS 数据流全景

```
用户点击"标为已读"
       │
┌──────▼──────────────────────────────────────────┐
│ Flutter 乐观更新                                  │
│ 1. Dart 内存中的 Mail.is_read = true             │
│ 2. UI 在 16ms 内变灰（Optimistic UI）            │
│ 3. FFI 调用 RustApi.mark_as_read(mail_id)        │
└──────┬──────────────────────────────────────────┘
       │
┌──────▼──────────────────────────────────────────┐
│ api.rs: mark_as_read(id)                         │
│ → store.patch_mail_meta(id, {is_read: true})     │
│ → cmd_tx.try_send(PatchMailMeta { ... })         │
└──────┬──────────────────────────────────────────┘
       │
┌──────▼──────────────────────────┐
│ Write Actor 线程（独占写）        │
│                                  │
│ 【红写】同步落盘                  │
│ 1. redb: 读 Mail blob            │
│ 2. 改 is_read = true             │
│ 3. redb: 写回 + commit           │
│ 4. 发射 IndexCommand → 蓝通道    │
└──────┬──────────────────────────┘
       │
┌──────▼──────────────────────────┐
│ Tantivy Indexer 守护线程         │
│                                  │
│ 【蓝写】异步微批                  │
│ • 队列满 1000 条 或 距上次 500ms │
│ → tombstone(old_doc)             │
│ → add_document(new_doc)          │
│ → index_writer.commit()          │
└──────────────────────────────────┘
       │
       │ Tantivy 旧结果（500ms 延迟窗口内）
┌──────▼──────────────────────────┐
│ Flutter 状态合并                  │
│ Dart 检查返回的 mail_id，如果     │
│ 本地 is_read=true → 盖掉后端数据  │
│ 用户看不到不一致                   │
└──────────────────────────────────┘
```

---

## 七、rust/src/lib.rs 改造点

### 新增模块注册

```rust
// lib.rs - register_modules() 中新增
mod storage;
use storage::{init as init_storage, lua_api};

// 初始化双核引擎
let (store, searcher) = init_storage(&data_dir)?;

// 注册 ext.db 到 Lua VM
lua_api::register(&lua, store, searcher)?;
```

### 移除的模块

```rust
// pub mod database;  ← 移除
// database.rs        ← 退役
```

### Cargo.toml 变更

```toml
# 新增
redb = "2"
tantivy = "0.22"
bincode = "1"

# 移除
# rusqlite = { version = "0.39", features = ["bundled"] }
```

---

## 八、Lua 侧变更清单

### 退役文件

| 文件 | 行数 | 原因 |
|------|------|------|
| `src/xiyan/storage/XiYuanDB.lua` | 1095 | 查询构建器、事务、迁移全部由 Rust 接管 |
| `src/xiyan/storage/XiYuanIndex.lua` | 744 | 搜索由 Tantivy 统一处理 |
| `tests/unit/storage/test_db.lua` | — | Rust 端重写测试 |
| `tests/unit/storage/test_index.lua` | — | Rust 端重写测试 |
| `examples/basic.lua` | — | 示例代码，随 XiYuanDB 移除 |

### 修改文件

| 文件 | 行数 | 修改内容 |
|------|------|----------|
| `src/xiyan/storage/index.lua` | 113 | 替换懒加载目标为 ext.db 薄封装 |
| `XiYuan.toml` | — | `sqlite = true` → `sqlite = false` 或移除 |

### 不变文件

130+ 业务模块：**零改动**。它们不直接依赖 XiYuanDB/XiYuanIndex。

---

## 九、Cargo.lock 变更预估

- 移除：`rusqlite` 及相关 FFI 依赖（`libsqlite3-sys` 等），约减少 15-20 个 crate
- 新增：`redb` + `tantivy` 及其依赖树，约增加 40-50 个 crate（Tantivy 依赖链较长）
- 净增：约 20-30 个 crate
- 编译时间净增：约 30-60 秒（首次编译 Tantivy）
- 二进制体积净增：约 2-3 MB（Tantivy 静态链接）

---

## 十、风险与缓解

| 风险 | 影响 | 缓解措施 |
|------|------|----------|
| Tantivy 更新惩罚拖慢高频操作 | 标已读/星标卡顿 | 蓝写异步微批 + Flutter 乐观更新 |
| Tantivy 段合并期间查询延迟 | 搜索响应变慢 | 3-searcher 并发读，commit 控制频率 |
| redb 文件损坏 | 用户数据丢失 | 后续版本增加定期 backup/export |
| 无自动迁移 | 用户需重建 | 文档明确告知，breaking change |
| Tantivy 编译时间长 | CI 变慢 | sccache 缓存 |

---

## 十一、进度预估

| 阶段 | 工作内容 | 预计 |
|------|----------|------|
| **0** | **垫片对比测试（Shim Test）** | **黑盒基准，先于任何实现代码** |
| 1 | `types.rs` + `schema.rs` | 数据结构与 Schema 定义 |
| 2 | `store.rs` | redb 写引擎 + Tantivy 写通路 |
| 3 | `search.rs` | Tantivy 查询引擎 + 回表逻辑 |
| 4 | `lua_api.rs` | mlua 绑定 + 三个垫片契约 |
| 5 | 垫片层 | `storage/index.lua` 改造 |
| 6 | 集成与退役 | 移除旧代码，测试，联调 |

### 阶段 0：垫片对比测试（Shim Test）

**目的：** 在不动任何生产代码的前提下，建立新旧接口的等价性基准。这是三个垫片契约能否保护 130+ 模块的关键验证。

**测试原理：** 双轨数据注入，输出结构 diff。

```
┌──────────────┐          ┌──────────────┐
│  旧 XiYuanDB  │          │  新 lua_api   │
│  (SQLite)    │          │  (Tantivy+redb)│
└──────┬───────┘          └──────┬───────┘
       │ SQL 查询                │ ext.db 调用
       ▼                         ▼
  Lua Table (rows)          Lua Table (rows)
       │                         │
       └────────┬────────────────┘
                ▼
         deep_compare()
       ┌────────┬────────┐
       │ 字段名  │ 类型   │
       │ 顺序   │ 值     │
       │ nil/sentinel │
       └────────┴────────┘
                │
          ┌─────▼──────┐
          │  PASS/FAIL  │
          └────────────┘
```

**测试套件结构：**

```lua
-- tests/shim/test_result_shape.lua
-- 双轨对比：旧 XiYuanDB 查询 vs 新 ext.db 查询
-- 用已知数据填充两边，执行相同查询，逐字段 diff

local test_cases = {
    {
        name = "单封邮件全字段查询",
        setup = function()
            -- 向 SQLite 插入测试邮件
            old_db:insert("mail_meta", sample_mail)
            -- 向 redb 写入 + Tantivy 索引相同数据
            ext.db.put_mail(sample_mail)
        end,
        query = function()
            local old_result = old_db:query("SELECT * FROM mail_meta WHERE id = ?", mail_id)
            local new_result = ext.db.get_mail(mail_id)
            return old_result, new_result
        end,
    },
    {
        name = "未读邮件列表 + 字段子集",
        query = function()
            local old_result = old_db:query(
                "SELECT id, subject_field, from_field, date, is_read FROM mail_meta WHERE is_read = 0 ORDER BY date DESC LIMIT 50"
            )
            local new_result = ext.db.search({ is_read = false, limit = 50, sort_by = "date_desc" })
            return old_result, new_result
        end,
    },
    {
        name = "全文搜索 + 结构化过滤组合",
        query = function()
            local old_result = old_index:search("Claude Code", { folder = "INBOX" })
            local new_result = ext.db.search({ text = "Claude Code", folder = "INBOX" })
            return old_result, new_result
        end,
    },
    -- ... 覆盖所有查询组合
}

-- 对比器：逐行、逐字段、逐类型断言
function deep_compare(old_rows, new_rows, case_name)
    assert(#old_rows == #new_rows, "行数不一致")
    for i = 1, #old_rows do
        for key, old_val in pairs(old_rows[i]) do
            local new_val = new_rows[i][key]
            assert(new_val ~= nil, "字段 '" .. key .. "' 在新结果中缺失")
            assert(type(old_val) == type(new_val),
                "字段 '" .. key .. "' 类型不一致: " .. type(old_val) .. " vs " .. type(new_val))
            if type(old_val) == "number" then
                -- 浮点容差 1e-10
                assert(math.abs(old_val - new_val) < 1e-10 or old_val == new_val,
                    "字段 '" .. key .. "' 数值不一致")
            else
                assert(tostring(old_val) == tostring(new_val),
                    "字段 '" .. key .. "' 值不一致: " .. tostring(old_val) .. " vs " .. tostring(new_val))
            end
        end
    end
end
```

**覆盖矩阵：**

| 测试维度 | 测试用例数 | 说明 |
|----------|-----------|------|
| 字段名对齐 | 每个 Mail 字段逐一 | 确保 `from_field` 不变成 `from`，`subject_field` 不是 `subject` |
| 数据类型 | string/i64/bool/array | 布尔不变成 0/1 整数，数组不变成逗号分隔字符串 |
| nil 语义 | 可选字段 | cc_field 为 nil 时不应该是空字符串 `""` |
| 行排序 | date_desc/date_asc/relevance | 相同条件输出顺序必须一致 |
| 分页 | limit + offset 边界 | offset 超出总数时返回空数组而非 nil |
| 聚合 | 文件夹计数、未读计数 | Facet 输出格式与老 Facet 计数一致 |

**门禁规则：** 全部测试用例 PASS 后，才允许进入阶段 1 的代码编写。任何 FAIL 都必须先修正三个契约中的对应定义，再重新跑测试套件。
