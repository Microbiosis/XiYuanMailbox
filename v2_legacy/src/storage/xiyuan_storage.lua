---
--- xiyuan_storage - 简易存储模块
--- 为需要 cache_get/cache_set 的模块提供兼容接口
---

local Storage

local _cache = {}

local M = {}

function M.cache_get(key)
    return _cache[key]
end

function M.cache_set(key, value)
    _cache[key] = value
end

function M.cache_delete(key)
    _cache[key] = nil
end

function M.cache_clear()
    _cache = {}
end

-- 也支持通过 Storage 主模块访问
function M.get_manager()
    if not Storage then
        Storage = require("src.storage")
    end
    return Storage.get_manager()
end

setmetatable(M, {
    __index = function(_, key)
        if not Storage then
            Storage = require("src.storage")
        end
        local mgr = Storage.get_manager()
        if mgr[key] then
            return mgr[key]
        end
        return nil
    end
})

return M
