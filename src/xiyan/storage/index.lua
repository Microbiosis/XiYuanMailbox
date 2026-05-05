--[[
storage/index.lua - XiYuan Mailbox 存储层索引

汐源邮箱 - 潮汐之源，连接无限

所有存储层模块的统一导出点（含 L4 存储层 cache/ 模块）。
]]

------------------------------------------------------------------------------
-- 模块索引
------------------------------------------------------------------------------

--- 存储层模块表
-- @table xiyan.storage
local M = {
    DB = nil,     -- XiYuanDB (延迟加载)
    Index = nil,  -- XiYuanIndex (延迟加载)
    Cache = nil,  -- XiYuanCache (延迟加载，位于 cache/)
    Maildir = nil,-- XiYuanMaildir (延迟加载)
}

--- 加载存储模块
-- @local
-- @tparam string name 模块名
-- @treturn table|nil 模块
local function load_module(name)
    local ok, module = pcall(require, "xiyan.storage." .. name)
    if ok then
        return module
    else
        return nil
    end
end

--- 获取数据库模块
-- @function get_db
-- @treturn XiYuanDB 数据库抽象
function M.get_db()
    if not M.DB then
        M.DB = load_module("XiYuanDB")
    end
    return M.DB
end

--- 获取索引模块
-- @function get_index
-- @treturn XiYuanIndex 全文索引
function M.get_index()
    if not M.Index then
        M.Index = load_module("XiYuanIndex")
    end
    return M.Index
end

--- 获取缓存模块（跨目录引用，实际位于 cache/）
-- @function get_cache
-- @treturn XiYuanCache 缓存
function M.get_cache()
    if not M.Cache then
        local ok, module = pcall(require, "xiyan.cache.XiYuanCache")
        if ok then M.Cache = module end
    end
    return M.Cache
end

--- 获取 Maildir 模块
-- @function get_maildir
-- @treturn XiYuanMaildir Maildir 格式
function M.get_maildir()
    if not M.Maildir then
        M.Maildir = load_module("XiYuanMaildir")
    end
    return M.Maildir
end

------------------------------------------------------------------------------
-- 便捷访问
------------------------------------------------------------------------------

--- 存储层便捷访问
setmetatable(M, {
    __index = function(self, key)
        if key == "DB" then
            self.DB = load_module("XiYuanDB")
            return self.DB
        elseif key == "Index" then
            self.Index = load_module("XiYuanIndex")
            return self.Index
        elseif key == "Cache" then
            local ok, module = pcall(require, "xiyan.cache.XiYuanCache")
            if ok then self.Cache = module; return module end
        elseif key == "Maildir" then
            self.Maildir = load_module("XiYuanMaildir")
            return self.Maildir
        end
    end,
})

--- 列出所有已注册模块名
function M.list_modules()
    local modules = {}
    for k in pairs(M) do
        if type(M[k]) == "table" then modules[#modules + 1] = k end
    end
    return modules
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return M
