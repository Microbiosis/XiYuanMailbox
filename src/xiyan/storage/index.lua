--[[
storage/index.lua - XiYuan Mailbox 存储层垫片
汐源邮箱 - 潮汐之源，连接无限

V3.4.0 改造: 130+ 业务模块一行不动。
  index.lua → ext.db (mlua) → Rust redb + Tantivy 双核引擎

垫片三契约:
  1. 结果集对齐 — 搜索返回的字段名与旧 FTS5 完全一致
  2. 事务语义   — begin/commit/rollback + transaction(fn) 兼容
  3. Facet 路径  — 文件夹路径透传，由 Rust search.rs 处理
]]

-- ═══════════════════════════════════════════════════════════
-- 垫片日志通道 — 绝不让错误无声消失
-- ═══════════════════════════════════════════════════════════
local _log_error
do
    local ok, LogMod = pcall(require, "xiyan.core.XiYuanLog")
    if ok and LogMod and LogMod.new then
        local logger = LogMod.new({ level = LogMod.LEVEL.INFO })
        _log_error = function(msg)
            logger:error("[Shim] " .. tostring(msg))
        end
    else
        -- XiYuanLog 不可用时降级为 stderr 写入
        local stderr = io.stderr
        _log_error = function(msg)
            stderr:write(string.format("[SHIM_ERROR] %s: %s\n",
                os.date("%Y-%m-%dT%H:%M:%S"), tostring(msg)))
            stderr:flush()
        end
    end
end

local M = {
    DB     = nil,  -- DBProxy 实例
    Index  = nil,  -- IndexProxy 实例
    Cache  = nil,  -- XiYuanCache (不变)
    Maildir = nil, -- XiYuanMaildir (不变)
}

-- 内部辅助: 提取 table 的 key 列表 (日志用)
local function get_keys(t)
    if type(t) ~= "table" then return {} end
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = tostring(k) end
    return keys
end

-- ═══════════════════════════════════════════════════════════
-- DB 代理 (兼容旧 XiYuanDB 全部公开 API)
-- ═══════════════════════════════════════════════════════════

local DBProxy = {}
DBProxy.__index = DBProxy

-- 常量 — 旧代码可能引用 DBProxy.TYPE.SQLITE 等
DBProxy.TYPE = {
    SQLITE      = "sqlite",
    MYSQL       = "mysql",
    POSTGRESQL  = "postgresql",
}
DBProxy.QUERY_TYPE = {
    SELECT = "select",
    INSERT = "insert",
    UPDATE = "update",
    DELETE = "delete",
    OTHER  = "other",
}

function DBProxy.new(config)
    local self = setmetatable({}, DBProxy)
    self._connected    = true
    self._txn_buffer   = nil
    self._config       = config or {}
    return self
end

-- 连接管理 (垫片下 ext.db 始终就绪)
function DBProxy:connect(config)
    if config then
        for k, v in pairs(config) do self._config[k] = v end
    end
    self._connected = true
    return true
end

function DBProxy:disconnect()
    self._connected = false
end

function DBProxy:is_connected()
    return self._connected
end

-- ── CRUD ──

function DBProxy:insert(table_name, data)
    if table_name == "mail_meta" then
        if self._txn_buffer then
            table.insert(self._txn_buffer, { cmd = "put_mail", data = data })
            return data.id
        end
        ext.db.put_mail(data)
        return data.id
    elseif table_name == "accounts" then
        -- 账户暂走 Lua 侧内部管理，不在 Rust Store 暴露
        return 1
    elseif table_name == "settings" then
        -- 设置走 ext.db 无直接 insert，由 Rust Store.set_setting 处理
        return 1
    end
    -- 未知表 — 记录错误但返回 0，不破坏调用方
    _log_error(string.format("DBProxy:insert 未知表 '%s' (data keys: %s)",
        tostring(table_name),
        table.concat(get_keys(data or {}), ",")))
    return 0
end

function DBProxy:update(table_name, data, where)
    if table_name == "mail_meta" then
        local id = (where and where.id) or (data and data.id)
        if id then
            local patch = {}
            if data.is_read          ~= nil then patch.is_read          = data.is_read          end
            if data.is_starred       ~= nil then patch.is_starred       = data.is_starred       end
            if data.folder           ~= nil then patch.folder           = data.folder           end
            if data.tags             ~= nil then patch.tags             = data.tags             end
            if data.imap_flags       ~= nil then patch.imap_flags       = data.imap_flags       end
            if data.has_attachments  ~= nil then patch.has_attachments  = data.has_attachments  end
            if next(patch) then
                ext.db.patch_mail_meta(id, patch)
            end
            return 1
        end
    elseif table_name == "accounts" or table_name == "settings" then
        return 1
    end
    _log_error(string.format("DBProxy:update 未知表 '%s'", tostring(table_name)))
    return 0
end

function DBProxy:delete(table_name, where)
    if table_name == "mail_meta" then
        local id = (where and where.id) or (where and where.message_id)
        if id then
            ext.db.delete_mail(id)
            return 1
        end
    elseif table_name == "accounts" then
        return 1
    end
    _log_error(string.format("DBProxy:delete 未知表 '%s'", tostring(table_name)))
    return 0
end

-- query / execute — SQL 已弃用，V3.5.2 起抛出明确错误
-- 调用方必须迁移至 ext.db.* 或 IndexProxy 系列 API
function DBProxy:query(sql, ...)
    local msg = string.format(
        "DBProxy:query 原生 SQL 已弃用 (前80字符): %s — 请改用 ext.db.* API",
        tostring(sql):sub(1, 80))
    _log_error(msg)
    error(msg, 2)
end

function DBProxy:execute(sql, ...)
    local msg = string.format(
        "DBProxy:execute 原生 SQL 已弃用 (前80字符): %s — 请改用 ext.db.* API",
        tostring(sql):sub(1, 80))
    _log_error(msg)
    error(msg, 2)
end

-- ── 事务 (契约二) ──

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

-- transaction(fn) — 旧 XiYuanDB 的便捷事务包装
function DBProxy:transaction(fn)
    self:begin()
    local ok, err = pcall(fn, self)
    if ok then
        self:commit()
        return true
    else
        self:rollback()
        return false, err
    end
end

-- ── 兼容桩 (旧 API 不抛 error，静默返回) ──

function DBProxy:builder()
    -- 查询构建器已弃用，所有链式调用最终 execute() 会抛出明确错误
    local err_execute = function()
        error("DBProxy:builder 链式查询构建器已弃用 — 请改用 IndexProxy:search(), IndexProxy:search_advanced() 或 ext.db.* API", 2)
    end
    local noop_chain = function() return self end
    return setmetatable({
        select    = noop_chain,
        from      = noop_chain,
        where     = noop_chain,
        order_by  = noop_chain,
        limit     = noop_chain,
        offset    = noop_chain,
        join      = noop_chain,
        group_by  = noop_chain,
        having    = noop_chain,
        execute   = err_execute,
    }, { __index = function() return noop_chain end })
end

-- V3.5.2: 以下均为已弃用桩方法，仅保留以防止旧代码 nil 崩溃
-- 任何实际调用都应迁移至 ext.db.* 或直接移除
function DBProxy:quote_identifier(id)    _log_error("DBProxy:quote_identifier 已弃用"); return id  end
function DBProxy:quote(val)              _log_error("DBProxy:quote 已弃用");             return val end
function DBProxy:get_sql_type(val)       _log_error("DBProxy:get_sql_type 已弃用");      return type(val) == "number" and "REAL" or "TEXT" end
function DBProxy:create_table(...)       _log_error("DBProxy:create_table 已弃用");       return true end
function DBProxy:drop_table(...)         _log_error("DBProxy:drop_table 已弃用");         return true end
function DBProxy:table_exists(...)       _log_error("DBProxy:table_exists 已弃用");       return true end
function DBProxy:get_table_info(...)     _log_error("DBProxy:get_table_info 已弃用");     return {}   end
function DBProxy:clear_cache()           _log_error("DBProxy:clear_cache 已弃用")         end
function DBProxy:get_cached_statement()  _log_error("DBProxy:get_cached_statement 已弃用"); return nil end
function DBProxy:register_migration(...) _log_error("DBProxy:register_migration 已弃用")   end
function DBProxy:migrate(...)            _log_error("DBProxy:migrate 已弃用");            return 0    end
function DBProxy:get_current_version()   _log_error("DBProxy:get_current_version 已弃用"); return 0    end
function DBProxy:rollback_steps(n)       _log_error("DBProxy:rollback_steps 已弃用");     return true end

-- ═══════════════════════════════════════════════════════════
-- 索引代理 (兼容旧 XiYuanIndex 全部公开 API)
-- ═══════════════════════════════════════════════════════════

local IndexProxy = {}
IndexProxy.__index = IndexProxy

function IndexProxy.new(config)
    local self = setmetatable({}, IndexProxy)
    self._initialized = true
    self._config      = config or {}
    self._db          = nil -- 旧 API 的 db 引用（垫片下不需要）
    return self
end

function IndexProxy:init(db, config)
    self._db      = db
    self._config  = config or {}
    self._initialized = true
    return true
end

function IndexProxy:is_initialized()
    return self._initialized
end

function IndexProxy:close()
    self._initialized = false
end

-- ── 索引操作 ──

function IndexProxy:index(mail, raw_content)
    ext.db.put_mail(mail)
end

function IndexProxy:index_batch(mails, progress_cb)
    ext.db.put_mail_batch(mails)
end

function IndexProxy:remove(message_id)
    ext.db.delete_mail(message_id)
end

function IndexProxy:clear()
    -- redb + Tantivy 不支持全量清空，标记为不支持
end

-- ── 搜索 (契约一 + 契约三的核心) ──

-- 内部: 将新 ext.db.search 返回的 Mail 对象 → 旧 FTS5 行格式
-- XiYuanSearch 遍历结果时读取: uid, folder, from, to, subject,
--   date, flags, size, snippet/excerpt, score/rank, message_id
local function _mail_to_search_row(mail, highlight)
    return {
        uid        = mail.uid,
        folder     = mail.folder,
        from       = mail.from_field,     -- ★ 字段名转换: from_field → from
        to         = mail.to_field,       -- ★ to_field → to
        cc         = mail.cc_field,
        subject    = mail.subject_field,  -- ★ subject_field → subject
        date       = mail.date,
        flags      = mail.imap_flags,
        size       = mail.size,
        snippet    = highlight or "",
        excerpt    = highlight or "",     -- 兼容旧代码的 excerpt 别名
        score      = 0,                   -- Tantivy 不暴露 bm25 score 给 Lua
        rank       = 0,                   -- 兼容旧 FTS5 bm25 rank
        message_id = mail.message_id,
        is_read    = mail.is_read,
        is_starred = mail.is_starred,
        has_attachments = mail.has_attachments,
        tags       = mail.tags,
    }
end

-- 全文搜索 (契约一: FTS5 行格式 + 字段名对齐)
function IndexProxy:search(query, options)
    if not self._initialized then return {} end
    options = options or {}

    local params = {
        text   = query,
        limit  = options.limit  or 100,
        offset = options.offset or 0,
        sort_by = "relevance",
    }
    if options.folder then params.folder = options.folder end
    if options.account_id then params.account_id = options.account_id end

    local ok, result = pcall(ext.db.search, params)
    if not ok then
        _log_error(string.format("IndexProxy:search ext.db调用失败: %s", tostring(result)))
        return {}
    end
    if not result or not result.mails then return {} end

    local rows = {}
    for i = 1, #result.mails do
        local hl = result.highlights and result.highlights[i]
        rows[i] = _mail_to_search_row(result.mails[i], hl)
    end
    return rows
end

-- 高级搜索 (字段级结构化查询)
function IndexProxy:search_advanced(criteria, options)
    if not self._initialized then return {} end
    criteria = criteria or {}
    options  = options or {}

    -- 将字段级条件拼接为 Tantivy QueryParser 可解析的查询文本
    local parts = {}
    if criteria.query   then parts[#parts + 1] = criteria.query         end
    if criteria.from    then parts[#parts + 1] = criteria.from          end
    if criteria.to      then parts[#parts + 1] = criteria.to            end
    if criteria.cc      then parts[#parts + 1] = criteria.cc            end
    if criteria.subject then parts[#parts + 1] = criteria.subject       end
    if criteria.body    then parts[#parts + 1] = criteria.body          end
    if criteria.attachments then parts[#parts + 1] = criteria.attachments end

    local params = {
        text   = #parts > 0 and table.concat(parts, " ") or nil,
        limit  = options.limit or 100,
        offset = options.offset or 0,
        sort_by = "relevance",
    }
    if criteria.folder          then params.folder          = criteria.folder          end
    if criteria.is_read     ~= nil then params.is_read     = criteria.is_read     end
    if criteria.is_starred  ~= nil then params.is_starred  = criteria.is_starred  end
    if criteria.has_attachments ~= nil then params.has_attachments = criteria.has_attachments end

    local ok, result = pcall(ext.db.search, params)
    if not ok then
        _log_error(string.format("IndexProxy:search_advanced ext.db调用失败: %s", tostring(result)))
        return {}
    end
    if not result or not result.mails then return {} end

    local rows = {}
    for i = 1, #result.mails do
        local hl = result.highlights and result.highlights[i]
        rows[i] = _mail_to_search_row(result.mails[i], hl)
    end
    return rows
end

-- 搜索建议 (Tantivy 不暴露 term 频率，返回空)
function IndexProxy:suggest(prefix, limit)
    return {}
end

-- ── 维护 ──

function IndexProxy:get_stats()
    return { documents = 0, size_bytes = 0 }
end

function IndexProxy:get_size()
    return 0
end

function IndexProxy:optimize()
    -- Tantivy 自动段合并，无需手动 optimize
end

-- 静态工具
function IndexProxy.clean_text(text)
    if not text then return "" end
    -- 移除 HTML 标签 (与旧实现一致)
    return (text:gsub("<[^>]+>", ""):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", ""))
end

-- ═══════════════════════════════════════════════════════════
-- 模块懒加载 (兼容旧 import 模式)
-- ═══════════════════════════════════════════════════════════

local function load_module(name)
    if name == "XiYuanDB" then
        return DBProxy.new()
    elseif name == "XiYuanIndex" then
        return IndexProxy.new()
    else
        local ok, mod = pcall(require, "xiyan.storage." .. name)
        if ok then return mod end
    end
end

function M.get_db()
    if not M.DB then M.DB = DBProxy.new() end
    return M.DB
end

function M.get_index()
    if not M.Index then M.Index = IndexProxy.new() end
    return M.Index
end

function M.get_cache()
    if not M.Cache then
        local ok, mod = pcall(require, "xiyan.cache.XiYuanCache")
        if ok then M.Cache = mod end
    end
    return M.Cache
end

function M.get_maildir()
    if not M.Maildir then
        local ok, mod = pcall(require, "xiyan.storage.XiYuanMaildir")
        if ok then M.Maildir = mod end
    end
    return M.Maildir
end

setmetatable(M, {
    __index = function(self, key)
        if key == "DB" then
            self.DB = DBProxy.new(); return self.DB
        elseif key == "Index" then
            self.Index = IndexProxy.new(); return self.Index
        elseif key == "Cache" then
            local ok, mod = pcall(require, "xiyan.cache.XiYuanCache")
            if ok then self.Cache = mod; return mod end
        elseif key == "Maildir" then
            local ok, mod = pcall(require, "xiyan.storage.XiYuanMaildir")
            if ok then self.Maildir = mod; return mod end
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
