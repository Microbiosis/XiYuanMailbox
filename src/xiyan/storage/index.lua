--[[
storage/index.lua - XiYuan Mailbox 存储层索引
汐源邮箱 - 潮汐之源，连接无限

V3.4.0 改造: index.lua → ext.db (mlua) → Rust redb + Tantivy 双核引擎
]]

local M = {
    DB = nil,     -- ext.db 代理 (延迟初始化)
    Index = nil,  -- ext.db 搜索代理 (延迟初始化)
    Cache = nil,  -- XiYuanCache (不变)
    Maildir = nil,-- XiYuanMaildir (不变)
}

-- ═════════════════════════════════════════
-- DB 代理 (兼容旧 XiYuanDB API)
-- ═════════════════════════════════════════

local DBProxy = {}
DBProxy.__index = DBProxy

function DBProxy.new()
    local self = setmetatable({}, DBProxy)
    self._txn_buffer = nil
    self._connected = true
    return self
end

function DBProxy:connect(config) self._connected = true; return true end
function DBProxy:disconnect() self._connected = false end
function DBProxy:is_connected() return self._connected end

function DBProxy:insert(table_name, data)
    if table_name == "mail_meta" then
        if self._txn_buffer then
            table.insert(self._txn_buffer, { cmd = "put_mail", data = data })
            return data.id
        else
            ext.db.put_mail(data)
            return data.id
        end
    end
    error("不支持的表: " .. table_name)
end

function DBProxy:update(table_name, data, where)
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
        return 1
    end
    error("不支持的 update")
end

function DBProxy:delete(table_name, where)
    if table_name == "mail_meta" and where and where.id then
        ext.db.delete_mail(where.id)
        return 1
    end
    error("不支持的 delete")
end

function DBProxy:query(sql, ...)
    error("垫片不支持原生 SQL，请使用 ext.db.search")
end

function DBProxy:execute(sql, ...)
    error("垫片不支持原生 SQL，请使用 ext.db API")
end

-- 事务 (契约二)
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

function DBProxy:builder()
    error("查询构建器已弃用，请使用 ext.db.search")
end

-- ═════════════════════════════════════════
-- 索引代理 (兼容旧 XiYuanIndex API)
-- ═════════════════════════════════════════

local IndexProxy = {}
IndexProxy.__index = IndexProxy

function IndexProxy.new()
    return setmetatable({ _initialized = true }, IndexProxy)
end

function IndexProxy:init(db, config) return true end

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
    options = options or {}
    local params = {
        text = query,
        limit = options.limit or 50,
        offset = options.offset or 0,
        sort_by = "relevance",
    }
    if options.folder then params.folder = options.folder end
    if options.is_read ~= nil then params.is_read = options.is_read end
    if options.is_starred ~= nil then params.is_starred = options.is_starred end
    local result = ext.db.search(params)
    return { results = result.mails, total = result.total }
end

function IndexProxy:clear() error("clear 不支持") end
function IndexProxy:is_initialized() return true end

-- ═════════════════════════════════════════
-- 懒加载
-- ═════════════════════════════════════════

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
        if key == "DB" then self.DB = DBProxy.new(); return self.DB
        elseif key == "Index" then self.Index = IndexProxy.new(); return self.Index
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
