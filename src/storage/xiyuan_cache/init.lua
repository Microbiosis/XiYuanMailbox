---
--- 汐源邮箱缓存管理模块入口
---

local _M = {
    _VERSION = "2.0.0",
    _NAME = "XiYuan Cache",
}

-- ============================================
-- 子模块
-- ============================================

_M.cache = require("storage.xiyuan_cache.cache")
_M.lru = require("storage.xiyuan_cache.lru")
_M.ttl = require("storage.xiyuan_cache.ttl")

-- ============================================
-- 常量
-- ============================================

_M.STRATEGIES = {
    LRU = "lru",
    TTL = "ttl",
    FIFO = "fifo",
    LFU = "lfu",
}

-- ============================================
-- 工厂函数
-- ============================================

--- 创建缓存实例（默认使用 TTL）
function _M.create(options)
    return _M.cache.create(options)
end

--- 创建 LRU 缓存
function _M.create_lru(options)
    return _M.lru.create(options)
end

--- 创建 TTL 缓存
function _M.create_ttl(options)
    return _M.ttl.create(options)
end

--- 创建分层 TTL 缓存
function _M.create_layered_ttl(options)
    return _M.ttl.create_layered(options)
end

-- ============================================
-- 便捷函数
-- ============================================

--- 创建带 TTL 的缓存
function _M.new(options)
    options = options or {}
    options.default_ttl = options.default_ttl or 3600
    return _M.cache.create(options)
end

--- 创建高速缓存（TTL = 1 分钟）
function _M.create_fast(options)
    options = options or {}
    options.default_ttl = 60
    options.max_size = options.max_size or 500
    return _M.cache.create(options)
end

--- 创建中速缓存（TTL = 1 小时）
function _M.create_medium(options)
    options = options or {}
    options.default_ttl = 3600
    options.max_size = options.max_size or 2000
    return _M.cache.create(options)
end

--- 创建低速缓存（TTL = 1 天）
function _M.create_slow(options)
    options = options or {}
    options.default_ttl = 86400
    options.max_size = options.max_size or 5000
    return _M.cache.create(options)
end

--- 创建邮件缓存
function _M.create_mail_cache()
    return _M.cache.create({
        name = "mail_cache",
        max_size = 1000,
        default_ttl = 1800,  -- 30 分钟
    })
end

--- 创建联系人缓存
function _M.create_contact_cache()
    return _M.ttl.create({
        name = "contact_cache",
        default_ttl = 3600,  -- 1 小时
        max_entries = 5000,
    })
end

--- 创建会话缓存
function _M.create_session_cache()
    return _M.ttl.create({
        name = "session_cache",
        default_ttl = 86400,  -- 1 天
        max_entries = 10000,
        cleanup_interval = 300,  -- 5 分钟清理
    })
end

--- 创建配置缓存
function _M.create_config_cache()
    return _M.lru.create({
        name = "config_cache",
        max_size = 100,
        ttl = 3600,  -- 1 小时
    })
end

--- 创建账户缓存
function _M.create_account_cache()
    return _M.cache.create({
        name = "account_cache",
        max_size = 50,
        default_ttl = 7200,  -- 2 小时
    })
end

-- ============================================
-- 全局缓存管理器
-- ============================================

local GlobalCacheManager = {}
GlobalCacheManager.__index = GlobalCacheManager

_M._manager = nil

--- 获取全局管理器
function _M.get_manager()
    if not _M._manager then
        _M._manager = setmetatable({}, GlobalCacheManager)
        _M._manager._caches = {}
    end
    return _M._manager
end

--- 获取命名缓存
function GlobalCacheManager:get(name)
    if not self._caches[name] then
        self._caches[name] = _M.cache.create({ name = name })
    end
    return self._caches[name]
end

--- 注册缓存
function GlobalCacheManager:register(name, cache)
    self._caches[name] = cache
end

--- 获取所有统计
function GlobalCacheManager:get_all_stats()
    local stats = {}
    for name, cache in pairs(self._caches) do
        stats[name] = cache.get_stats and cache:get_stats() or {}
    end
    return stats
end

--- 清空所有缓存
function GlobalCacheManager:clear_all()
    for name, cache in pairs(self._caches) do
        cache:clear()
    end
end

-- ============================================
-- 缓存装饰器
-- ============================================

--- 创建带缓存的函数包装
function _M.decorate(func, options)
    options = options or {}

    local cache = options.cache or _M.create({
        default_ttl = options.ttl,
    })

    return function(key, ...)
        -- 使用第一个参数作为缓存键
        if key == nil then
            return func(...)
        end

        local cached = cache:get(key)
        if cached ~= nil then
            return cached
        end

        local result = func(key, ...)
        if result ~= nil then
            cache:set(key, result)
        end

        return result
    end
end

--- 创建带 TTL 缓存的函数包装
function _M.decorate_ttl(func, options)
    options = options or {}

    local cache = _M.ttl.create({
        default_ttl = options.ttl or 300,
    })

    return function(key, ...)
        if key == nil then
            return func(...)
        end

        local cached = cache:get(key)
        if cached ~= nil then
            return cached
        end

        local result = func(key, ...)
        if result ~= nil then
            cache:set(key, result)
        end

        return result
    end
end

--- 创建带 LRU 缓存的函数包装
function _M.decorate_lru(func, options)
    options = options or {}

    local cache = _M.lru.create({
        max_size = options.max_size or 100,
    })

    return function(key, ...)
        if key == nil then
            return func(...)
        end

        local cached = cache:get(key)
        if cached ~= nil then
            return cached
        end

        local result = func(key, ...)
        if result ~= nil then
            cache:set(key, result)
        end

        return result
    end
end

-- ============================================
-- 批量缓存操作
-- ============================================

--- 创建批量加载器
function _M.create_batcher(load_func, options)
    options = options or {}

    local cache = _M.ttl.create({
        default_ttl = options.ttl or 300,
        max_entries = options.max_entries or 10000,
    })

    return function(keys)
        if not keys or #keys == 0 then
            return {}
        end

        -- 先从缓存获取
        local result = {}
        local missing = {}

        for _, key in ipairs(keys) do
            local value = cache:get(key)
            if value ~= nil then
                result[key] = value
            else
                table.insert(missing, key)
            end
        end

        -- 批量加载缺失的
        if #missing > 0 then
            local loaded = load_func(missing) or {}

            for key, value in pairs(loaded) do
                cache:set(key, value)
                result[key] = value
            end
        end

        return result
    end
end

return _M
