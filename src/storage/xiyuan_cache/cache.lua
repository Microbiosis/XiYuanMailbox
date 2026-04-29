---
--- 汐源邮箱缓存模块
--- 通用的内存缓存实现
---

local xiyuan_cache = {}
local _M = xiyuan_cache

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan Cache"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- 缓存条目
-- ============================================

local CacheEntry = {}
CacheEntry.__index = CacheEntry

--- 创建缓存条目
function CacheEntry.create(key, value, options)
    local self = setmetatable({}, CacheEntry)

    self.key = key
    self.value = value
    self.created_at = xiyuan_time.time()
    self.updated_at = self.created_at
    self.access_count = 0
    self.last_accessed = self.created_at

    -- TTL 相关
    self.ttl = options.ttl or nil  -- 存活时间（秒）
    self.expires_at = self.ttl and (self.created_at + self.ttl) or nil

    -- 大小
    self.size = options.size or _M._estimate_size(value)

    return self
end

--- 检查是否过期
function CacheEntry:is_expired()
    if not self.expires_at then
        return false
    end
    return xiyuan_time.time() > self.expires_at
end

--- 获取剩余 TTL
function CacheEntry:get_remaining_ttl()
    if not self.expires_at then
        return nil  -- 永不过期
    end
    local remaining = self.expires_at - xiyuan_time.time()
    return remaining > 0 and remaining or 0
end

--- 记录访问
function CacheEntry:touch()
    self.access_count = self.access_count + 1
    self.last_accessed = xiyuan_time.time()
end

--- 更新值
function CacheEntry:update(value, options)
    self.value = value
    self.updated_at = xiyuan_time.time()
    self.size = options and options.size or _M._estimate_size(value)

    if options and options.ttl then
        self.ttl = options.ttl
        self.expires_at = self.updated_at + options.ttl
    end
end

-- ============================================
-- 缓存基类
-- ============================================

local Cache = {}
Cache.__index = Cache

--- 创建缓存实例
function _M.create(options)
    local self = setmetatable({}, Cache)

    options = options or {}

    self.name = options.name or "cache"
    self.max_size = options.max_size or 1000  -- 最大条目数
    self.max_memory = options.max_memory or nil  -- 最大内存（字节）
    self.default_ttl = options.default_ttl or nil  -- 默认 TTL（秒）
    self.on_evict = options.on_evict or nil  -- 驱逐回调

    self._entries = {}  -- key -> CacheEntry
    self._order = {}    -- 保持访问顺序
    self._total_size = 0

    -- 统计
    self.stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
        expirations = 0,
    }

    return self
end

--- 估计值的大小
function _M._estimate_size(value)
    if type(value) == "string" then
        return #value
    elseif type(value) == "number" then
        return 8
    elseif type(value) == "boolean" then
        return 1
    elseif type(value) == "table" then
        -- 粗略估计
        local count = 0
        for _ in pairs(value) do count = count + 1 end
        return count * 64  -- 假设平均每个元素 64 字节
    end
    return 0
end

--- 获取值
function Cache:get(key)
    local entry = self._entries[key]
    if not entry then
        self.stats.misses = self.stats.misses + 1
        return nil
    end

    if entry:is_expired() then
        self:_remove(key)
        self.stats.misses = self.stats.misses + 1
        self.stats.expirations = self.stats.expirations + 1
        return nil
    end

    entry:touch()
    self.stats.hits = self.stats.hits + 1
    return entry.value
end

--- 设置值
function Cache:set(key, value, options)
    options = options or {}

    local ttl = options.ttl or self.default_ttl
    local size = options.size or _M._estimate_size(value)

    local entry = self._entries[key]
    if entry then
        -- 更新已有条目
        local old_size = entry.size
        entry:update(value, { ttl = ttl, size = size })
        self._total_size = self._total_size - old_size + size
    else
        -- 创建新条目
        entry = CacheEntry.create(key, value, {
            ttl = ttl,
            size = size,
        })

        -- 检查容量限制
        self:_ensure_capacity()

        self._entries[key] = entry
        table.insert(self._order, key)
        self._total_size = self._total_size + size
    end

    return true
end

--- 删除条目
function Cache:delete(key)
    return self:_remove(key)
end

--- 内部删除
function Cache:_remove(key)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    -- 调用驱逐回调
    if self.on_evict then
        self:on_evict(key, entry.value)
    end

    self._total_size = self._total_size - entry.size
    self._entries[key] = nil

    -- 从顺序列表中移除
    for i, k in ipairs(self._order) do
        if k == key then
            table.remove(self._order, i)
            break
        end
    end

    self.stats.evictions = self.stats.evictions + 1
    return true
end

--- 检查是否存在
function Cache:has(key)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    if entry:is_expired() then
        self:_remove(key)
        return false
    end

    return true
end

--- 清空缓存
function Cache:clear()
    if self.on_evict then
        for key, entry in pairs(self._entries) do
            self:on_evict(key, entry.value)
        end
    end

    self._entries = {}
    self._order = {}
    self._total_size = 0
    self.stats.evictions = self.stats.evictions + #self._order

    return true
end

--- 确保容量
function Cache:_ensure_capacity()
    -- 检查条目数限制
    while #self._order >= self.max_size do
        -- 删除最旧的条目
        local oldest_key = self._order[1]
        self:_remove(oldest_key)
    end

    -- 检查内存限制
    if self.max_memory then
        while self._total_size > self.max_memory do
            local oldest_key = self._order[1]
            if oldest_key then
                self:_remove(oldest_key)
            else
                break
            end
        end
    end
end

--- 获取 TTL
function Cache:get_ttl(key)
    local entry = self._entries[key]
    if not entry then
        return nil
    end
    return entry:get_remaining_ttl()
end

--- 设置 TTL
function Cache:expire(key, ttl)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    entry.ttl = ttl
    entry.expires_at = ttl and (xiyuan_time.time() + ttl) or nil
    return true
end

--- 获取或设置（不存在时）
function Cache:get_or_set(key, factory, options)
    local value = self:get(key)
    if value ~= nil then
        return value
    end

    -- 调用工厂函数
    local ok, new_value = pcall(factory)
    if not ok then
        return nil, new_value
    end

    if new_value ~= nil then
        self:set(key, new_value, options)
    end

    return new_value
end

--- 批量获取
function Cache:get_many(keys)
    local result = {}
    for _, key in ipairs(keys) do
        result[key] = self:get(key)
    end
    return result
end

--- 批量设置
function Cache:set_many(items, options)
    for key, value in pairs(items) do
        self:set(key, value, options)
    end
end

--- 获取统计信息
function Cache:get_stats()
    local hit_rate = 0
    local total = self.stats.hits + self.stats.misses
    if total > 0 then
        hit_rate = self.stats.hits / total
    end

    return {
        size = #self._order,
        total_size = self._total_size,
        max_size = self.max_size,
        max_memory = self.max_memory,
        hit_rate = hit_rate,
        hits = self.stats.hits,
        misses = self.stats.misses,
        evictions = self.stats.evictions,
        expirations = self.stats.expirations,
    }
end

--- 清理过期条目
function Cache:cleanup()
    local removed = 0
    for key, entry in pairs(self._entries) do
        if entry:is_expired() then
            self:_remove(key)
            removed = removed + 1
        end
    end
    return removed
end

--- 获取所有键
function Cache:keys()
    local keys = {}
    for key, entry in pairs(self._entries) do
        if not entry:is_expired() then
            table.insert(keys, key)
        end
    end
    return keys
end

--- 获取所有条目
function Cache:entries()
    local result = {}
    for key, entry in pairs(self._entries) do
        if not entry:is_expired() then
            result[key] = entry.value
        end
    end
    return result
end

--- 迭代器
function Cache:pairs()
    return function()
        return self:_next()
    end
end

function Cache:_next()
    for key, entry in pairs(self._entries) do
        if not entry:is_expired() then
            return key, entry.value
        end
    end
    return nil
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建命名的缓存实例
function _M.new(name, options)
    options = options or {}
    options.name = name
    return _M.create(options)
end

return _M
