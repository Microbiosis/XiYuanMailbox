-- tests/shim/test_result_shape.lua
-- 垫片对比测试：通过代码分析建立新旧接口的等价性基准
--
-- 当前为静态分析版（阶段 0），记录从 XiYuanDB.lua 和 XiYuanIndex.lua
-- 源码中提取的所有 API 返回格式，作为 lua_api.rs 实现的契约基准。
--
-- 后续在 Rust 双核引擎完成且 --lua CLI 可用时，将转为动态对比测试。

-- ═══════════════════════════════════════════════════════════
-- 分析结论: XiYuanDB 查询返回格式
-- ═══════════════════════════════════════════════════════════
--
-- nguage: lua
-- source: src/xiyan/storage/XiYuanDB.lua
--
-- ## execute(sql, ...) → (ok, result)
--   result = {
--     changes = <number>,           -- 受影响行数
--     last_insert_rowid = <number>,  -- 最后插入 ID
--     rows = { <row>, ... }         -- 结果行数组
--   }
--   row = {
--     <column_name> = <value>,      -- 字段名 = SQLite 列原始名
--     ...
--   }
--
-- ## query(sql, ...) → rows
--   直接返回 result.rows，失败时抛出 error
--
-- ## insert(table_name, data) → last_insert_rowid
-- ## update(table_name, data, where) → changes
-- ## delete(table_name, where) → changes
--
-- ## 字段名基准（从 SQLite 列名推断，需与 lua_api.rs 对齐）:
--   id              string
--   message_id      string  (可空)
--   account_id      string
--   folder          string  默认 'INBOX'
--   from_field      string  ← 注意: 不是 'from'
--   to_field        string  ← 注意: 不是 'to'
--   cc_field        string  (可空)
--   subject_field   string  ← 注意: 不是 'subject'
--   body_html       string
--   body_text       string  (可空)
--   date            string  (ISO 8601)
--   size            number
--   is_read         boolean (SQLite 存 0/1, XiYuanDB 转换为 boolean)
--   is_starred      boolean
--   has_attachments boolean
--   tags            table   (字符串数组)
--   uid             number  (IMAP, 可选)
--   uid_validity    number  (IMAP, 可选)
--   imap_flags      string  (IMAP, 可选)
--   attachments     table   (附件对象数组, 可选)
--
-- ═══════════════════════════════════════════════════════════
-- 分析结论: XiYuanIndex 搜索返回格式
-- ═══════════════════════════════════════════════════════════
--
-- source: src/xiyan/storage/XiYuanIndex.lua
--
-- ## search(query, options) → rows
--   rows = { { message_id, subject_field, from_field, to_field,
--              date_field, rank (bm25), snippet (HTML 高亮) }, ... }
--   无匹配 → {}
--
-- ## search_advanced(criteria) → rows
--   结构化搜索，返回同上格式
--
-- options 字段:
--   folder    - 文件夹过滤
--   limit     - 默认 100
--   offset    - 默认 0
--   order     - 排序方向
--   wildcard  - 是否添加通配符

-- ═══════════════════════════════════════════════════════════
-- 告警: 前 lua_api.rs 实现必须满足的契约
-- ═══════════════════════════════════════════════════════════

local CONTRACT = {
    -- 契约一: 结果集对齐
    result_shape = {
        field_names = {
            "id", "message_id", "account_id", "folder",
            "from_field", "to_field", "cc_field", "subject_field",
            "body_html", "body_text", "date", "size",
            "is_read", "is_starred", "has_attachments",
            "tags", "uid", "uid_validity", "imap_flags", "attachments",
        },
        -- 关键告警: 字段名必须是 from_field 不是 from
        -- 字段名必须是 subject_field 不是 subject
        -- is_read/is_starred 必须是 boolean 不是 0/1
        -- cc_field 空值可以是 nil 或空字符串
        -- tags 必须是 Lua 数组不是逗号分隔字符串
    },

    -- 契约二: 事务语义
    transaction = {
        -- db:begin()  → 开始收集命令
        -- db:commit() → 批量发送 transaction_batch(cmds)
        -- db:rollback() → 丢弃缓存
    },

    -- 契约三: Facet 路径映射
    facet = {
        -- "INBOX/Work" → Tantivy Facet "/INBOX/Work"
        -- "INBOX/%" → Facet prefix query
    },
}

return CONTRACT
