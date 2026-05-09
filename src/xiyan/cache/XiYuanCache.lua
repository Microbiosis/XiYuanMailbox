--[[
XiYuanCache - 本地缓存管理

汐源邮箱 - 潮汐之源，连接无限

提供高效的本地数据缓存能力，支持内存缓存和持久化缓存。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local setmetatable = setmetatable
local XiYuanCache = {}
XiYuanCache.__index = XiYuanCache
XiYuanCache.__name = "XiYuanCache"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 缓存级别
XiYuanCache.LEVEL = {
    MEMORY = "memory",         -- 纯内存缓存
    PERSISTENT = "persistent", -- 持久化缓存
    HYBRID = "hybrid",        -- 混合缓存
}

--- 淘汰策略
XiYuanCache.EVICTION = {
    LRU = "lru",              -- 最近最少使用
    LFU = "lfu",              -- 最不经常使用
    FIFO = "fifo",            -- 先进先出
    TTL = "ttl",              -- 基于过期时间
}

--- 存储后端
XiYuanCache.BACKEND = {
    TABLE = "table",          -- Lua table (默认)
    FILE = "file",            -- 文件存储
}

--- 默认配置
XiYuanCache.DEFAULTS = {
    level = XiYuanCache.LEVEL.MEMORY,
    max_size = 1000,          -- 最大条目数
    max_memory = 50 * 1024 * 1024,  -- 最大内存 (50MB)
    ttl = 3600,              -- 默认 TTL (秒)
    eviction = XiYuanCache.EVICTION.LRU,
    auto_cleanup = true,      -- 自动清理过期条目
    cleanup_interval = 300,   -- 清理间隔 (秒)
    persist_path = nil,       -- 持久化路径
    compress = false,         -- 压缩存储
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class CacheEntry
---@field key string 缓存键
---@field value any 缓存值
---@field size number 条目大小
---@field created_at number 创建时间
---@field accessed_at number 访问时间
---@field access_count number 访问次数
---@field ttl number 过期时间 (0 表示永不过期)
---@field tags string[] 标签列表

---@class CacheStats
---@field hits number 命中次数
---@field misses number 未命中次数
---@field hit_rate number 命中率
---@field evictions number 淘汰次数
---@field current_size number 当前条目数
---@field memory_used number 当前内存使用
---@field total_memory number 总内存配额

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- 初始化缓存 @en Initialize cache
--- 创建缓存实例 @en Create cache instance
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanCache 缓存实例 @en Cache instance
function XiYuanCache.new(options)
    local self = setmetatable({}, XiYuanCache)

    self._options = {}
    for k, v in pairs(XiYuanCache.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 存储
    self._store = {}
    self._access_order = {}  -- 访问顺序，用于 LRU

    -- 统计
    self._stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
        current_size = 0,
        memory_used = 0,
    }

    -- 持久化
    self._dirty = false
    if self._options.persist_path then
        self:_load_from_disk()
    end

    -- 自动清理定时器
    self._last_cleanup = os.time()

    return self
end

------------------------------------------------------------------------------ @en Set
-- 基础操作 @en Set
------------------------------------------------------------------------------ @en Set

--- 设置缓存值 @en Set cache value
--- 设置缓存值 @en Set cache value
-- @tparam string key 键 @en Key
-- @tparam mixed value 值 @en Value
-- @tparam[opt] table options 选项 @en Options
-- @treturn boolean 是否成功 @en Success
function XiYuanCache:set(key, value, options)
    options = options or {}

    local ttl = options.ttl or self._options.ttl
    local tags = options.tags or {}
    local size = self:_estimate_size(value)

    -- 检查是否需要淘汰
    while self._stats.current_size >= self._options.max_size or
          self._stats.memory_used + size > self._options.max_memory do
        if not self:_evict_one() then
            break  -- 没有更多条目可以淘汰
        end
    end

    -- 更新已存在的条目
    if self._store[key] then
        local old_entry = self._store[key]
        self._stats.memory_used = self._stats.memory_used - old_entry.size
        self._stats.current_size = self._stats.current_size - 1
    else
        self._stats.current_size = self._stats.current_size + 1
    end

    -- 创建新条目
    local now = os.time()
    local entry = {
        key = key,
        value = value,
        size = size,
        created_at = now,
        accessed_at = now,
        access_count = 0,
        ttl = ttl > 0 and (now + ttl) or 0,
        tags = tags,
    }

    self._store[key] = entry
    self._stats.memory_used = self._stats.memory_used + size
    self._dirty = true

    -- 更新 LRU 顺序
    self:_update_access_order(key)

    return true
end

--- 获取缓存值 @en Get cache value
--- 获取缓存值 @en Get cache value
-- @tparam string key 键 @en Key
-- @treturn mixed 值 @en Value
function XiYuanCache:get(key)
    local entry = self._store[key]

    if not entry then
        self._stats.misses = self._stats.misses + 1
        return nil, "key not found"
    end

    -- 检查过期
    if entry.ttl > 0 and os.time() > entry.ttl then
        self:delete(key)
        self._stats.misses = self._stats.misses + 1
        return nil, "key expired"
    end

    -- 更新访问信息
    entry.accessed_at = os.time()
    entry.access_count = entry.access_count + 1
    self._stats.hits = self._stats.hits + 1

    -- 更新 LRU 顺序
    self:_update_access_order(key)

    return entry.value
end

--- 检查键是否存在 @en Check if key exists
--- 检查键是否存在 @en Check if key exists
-- @tparam string key 键 @en Key
-- @treturn boolean 是否存在 @en Exists
function XiYuanCache:has(key)
    local entry = self._store[key]

    if not entry then
        return false
    end

    -- 检查过期
    if entry.ttl > 0 and os.time() > entry.ttl then
        self:delete(key)
        return false
    end

    return true
end

--- 删除缓存项 @en Delete cache entry
--- 删除缓存项 @en Delete cache item
-- @tparam string key 键 @en Key
-- @treturn boolean 是否成功 @en Success
function XiYuanCache:delete(key)
    local entry = self._store[key]

    if entry then
        self._stats.memory_used = self._stats.memory_used - entry.size
        self._stats.current_size = self._stats.current_size - 1
        self._store[key] = nil
        self._dirty = true
        -- access_order 中的幽灵引用由 _compact_access_order 延迟清理
        return true
    end

    return false
end

--- 清空所有缓存 @en Clear all cache
--- 清空缓存 @en Clear all cache
function XiYuanCache:clear()
    local count = self._stats.current_size

    self._store = {}
    self._access_order = {}
    self._stats.current_size = 0
    self._stats.memory_used = 0
    self._dirty = true

    return count
end

------------------------------------------------------------------------------
-- 批量操作
------------------------------------------------------------------------------

--- 批量设置 @en Set many entries
--- 批量设置 @en Set multiple values
-- @tparam table items 键值对 @en Key-value pairs
-- @tparam[opt] table options 选项 @en Options
function XiYuanCache:set_many(items, options)
    local count = 0
    for key, value in pairs(items) do
        if self:set(key, value, options) then
            count = count + 1
        end
    end
    return count
end

--- 批量获取 @en Get many entries
--- 批量获取 @en Get multiple values
-- @tparam table keys 键列表 @en Key list
-- @treturn table 值列表 @en Value list
function XiYuanCache:get_many(keys)
    local results = {}
    for _, key in ipairs(keys) do
        local value, err = self:get(key)
        if value then
            results[key] = value
        end
    end
    return results
end

--- 批量删除 @en Delete many entries
--- 批量删除 @en Delete multiple keys
-- @tparam table keys 键列表 @en Key list
function XiYuanCache:delete_many(keys)
    local count = 0
    for _, key in ipairs(keys) do
        if self:delete(key) then
            count = count + 1
        end
    end
    return count
end

------------------------------------------------------------------------------
-- TTL 操作 @en Expire
------------------------------------------------------------------------------

--- 设置过期时间 @en Set expiration time
--- 设置过期时间 @en Set key expiration
-- @tparam string key 键 @en Key
-- @tparam number ttl 过期时间（秒） @en TTL in seconds
-- @treturn boolean 是否成功 @en Success
function XiYuanCache:expire(key, ttl)
    local entry = self._store[key]

    if entry then
        entry.ttl = ttl > 0 and (os.time() + ttl) or 0
        self._dirty = true
        return true
    end

    return false
end

--- 获取剩余 TTL @en Get remaining TTL
--- 获取剩余 TTL @en Get key TTL
-- @tparam string key 键 @en Key
-- @treturn number TTL（秒） @en TTL in seconds
function XiYuanCache:ttl(key)
    local entry = self._store[key]

    if not entry or entry.ttl == 0 then
        return -1  -- 永不过期
    end

    local remaining = entry.ttl - os.time()
    return remaining > 0 and remaining or -2  -- -2 表示已过期
end

--- 持久化键 @en Persist key
--- 移除过期 @en Make key persistent
-- @tparam string key 键 @en Key
-- @treturn boolean 是否成功 @en Success
function XiYuanCache:persist(key)
    -- 确保条目被持久化
    self._dirty = true
    return true
end

------------------------------------------------------------------------------
-- 标签操作
------------------------------------------------------------------------------

--- 按标签获取 @en Get by tag
--- 按标签获取 @en Get items by tag
-- @tparam string tag 标签 @en Tag
-- @treturn table 匹配的项 @en Matching items
function XiYuanCache:get_by_tag(tag)
    local results = {}

    for _, entry in pairs(self._store) do
        for _, t in ipairs(entry.tags) do
            if t == tag then
                -- 检查过期
                if entry.ttl == 0 or os.time() <= entry.ttl then
                    table.insert(results, entry.value)
                end
                break
            end
        end
    end

    return results
end

--- 按标签删除 @en Delete by tag
--- 按标签删除 @en Delete items by tag
-- @tparam string tag 标签 @en Tag
-- @treturn number 删除数量 @en Deleted count
function XiYuanCache:delete_by_tag(tag)
    local keys_to_delete = {}

    for key, entry in pairs(self._store) do
        for _, t in ipairs(entry.tags) do
            if t == tag then
                table.insert(keys_to_delete, key)
                break
            end
        end
    end

    return self:delete_many(keys_to_delete)
end

--- 添加标签 @en Add tag to key
--- 添加标签 @en Add tag to key
-- @tparam string key 键 @en Key
-- @tparam string tag 标签 @en Tag
-- @treturn boolean 是否成功 @en Success
function XiYuanCache:add_tag(key, tag)
    local entry = self._store[key]

    if entry then
        for _, t in ipairs(entry.tags) do
            if t == tag then
                return false  -- 标签已存在
            end
        end
        table.insert(entry.tags, tag)
        self._dirty = true
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 淘汰策略
------------------------------------------------------------------------------

--- 驱逐一个缓存项 @en Evict one entry
--- 驱逐一个 @en Evict one item
function XiYuanCache:_evict_one()
    if self._stats.current_size == 0 then
        return false
    end

    local eviction = self._options.eviction
    local key_to_evict

    if eviction == XiYuanCache.EVICTION.LRU then
        self:_compact_access_order()
        local store = self._store
        for i = 1, #self._access_order do
            local k = self._access_order[i]
            if store[k] then
                key_to_evict = k
                break
            end
        end

    elseif eviction == XiYuanCache.EVICTION.LFU then
        -- 淘汰访问次数最少的
        local min_count = math.huge
        for key, entry in pairs(self._store) do
            if entry.access_count < min_count then
                min_count = entry.access_count
                key_to_evict = key
            end
        end

    elseif eviction == XiYuanCache.EVICTION.FIFO then
        -- 淘汰最早的
        local earliest = math.huge
        for key, entry in pairs(self._store) do
            if entry.created_at < earliest then
                earliest = entry.created_at
                key_to_evict = key
            end
        end

    elseif eviction == XiYuanCache.EVICTION.TTL then
        -- 淘汰最快过期的
        local earliest_ttl = math.huge
        for key, entry in pairs(self._store) do
            if entry.ttl > 0 and entry.ttl < earliest_ttl then
                earliest_ttl = entry.ttl
                key_to_evict = key
            end
        end
        -- 如果没有 TTL 条目，淘汰最久未访问的
        if not key_to_evict then
            key_to_evict = self._access_order[1]
        end

    else
        -- 默认淘汰最久未访问的
        key_to_evict = self._access_order[1]
    end

    if key_to_evict then
        self:delete(key_to_evict)
        self._stats.evictions = self._stats.evictions + 1
        return true
    end

    return false
end

--- 更新访问顺序 @en Update access order
--- 更新访问顺序 @en Update access order
-- @tparam string key 键 @en Key
function XiYuanCache:_update_access_order(key)
    -- O(1) Lazy Append：直接追加，周期性压缩去重
    table.insert(self._access_order, key)
    -- 当列表膨胀到存储键数 3 倍以上时，一次性重建
    local n = #self._access_order
    if n > 300 and n > self._stats.current_size * 3 then
        self:_compact_access_order()
    end
end

--- 压缩并去重访问顺序：移除已删除键 + 每个键只保留最后出现位置
function XiYuanCache:_compact_access_order()
    local store = self._store
    local src = self._access_order
    if self._stats.current_size <= 0 then
        self._access_order = {}
        return
    end
    -- 反向扫描，用 seen 表去重（保留最后一次出现 = 最近访问）
    local seen = {}
    local unique = table.create(#src, 0)
    local n = 0
    for i = #src, 1, -1 do
        local k = src[i]
        if store[k] and not seen[k] then
            seen[k] = true
            n = n + 1
            unique[n] = k
        end
    end
    -- 反转恢复原始顺序（最久未访问在 index 1）
    local dst = table.create(n, 0)
    for i = 1, n do
        dst[i] = unique[n - i + 1]
    end
    self._access_order = dst
end

------------------------------------------------------------------------------ @en Cleanup
-- 清理 @en Cleanup
------------------------------------------------------------------------------ @en Cleanup

--- 清理过期项 @en Cleanup expired entries
--- 清理过期项 @en Cleanup expired items
function XiYuanCache:cleanup()
    local now = os.time()
    local removed = 0

    for key, entry in pairs(self._store) do
        if entry.ttl > 0 and now > entry.ttl then
            self:delete(key)
            removed = removed + 1
        end
    end

    return removed
end

--- 修剪缓存 @en Prune cache
--- 清理超过阈值的项 @en Prune items over threshold
-- @tparam number threshold 阈值（字节） @en Threshold in bytes
function XiYuanCache:prune(threshold)
    -- 清理访问次数低于阈值的条目
    threshold = threshold or 1
    local removed = 0
    local keys_to_remove = {}

    for key, entry in pairs(self._store) do
        if entry.access_count < threshold then
            table.insert(keys_to_remove, key)
        end
    end

    for _, key in ipairs(keys_to_remove) do
        self:delete(key)
        removed = removed + 1
    end

    return removed
end

--- 检查是否应清理 @en Check if should cleanup
--- 检查是否应清理 @en Check if should cleanup
-- @treturn boolean 是否应清理 @en Should cleanup
function XiYuanCache:should_cleanup()
    if not self._options.auto_cleanup then
        return false
    end

    local now = os.time()
    if now - self._last_cleanup >= self._options.cleanup_interval then
        self._last_cleanup = now
        return true
    end

    return false
end

------------------------------------------------------------------------------ @en Save
-- 持久化 @en Save
------------------------------------------------------------------------------ @en Save

--- 保存缓存 @en Save cache to disk
function XiYuanCache:save()
    if not self._options.persist_path then
        return false, "no persist path configured"
    end

    if not self._dirty then
        return true, "no changes"
    end

    -- 清理过期条目
    self:cleanup()

    -- 序列化数据
    local data = {
        store = self._store,
        stats = self._stats,
        saved_at = os.time(),
    }

    -- 保存到文件
    local ok, err = self:_save_to_disk(data)

    if ok then
        self._dirty = false
    end

    return ok, err
end

--- 保存到磁盘 @en Save to disk
-- @tparam table data 数据 @en Data
function XiYuanCache:_save_to_disk(data)
    -- 简单序列化（实际应用中应使用更安全的序列化方法）
    local content = string.format("return %s", self:_serialize(data))

    local file <close>, err = io.open(self._options.persist_path, "w")
    if not file then
        return false, err
    end

    file:write(content)

    return true
end

--- 从磁盘加载 @en Load from disk
function XiYuanCache:_load_from_disk()
    local file <close>, err = io.open(self._options.persist_path, "r")
    if not file then
        return false, err
    end

    local content = file:read("*a")

    local ok, data = pcall(loadstring(content))
    if not ok or not data then
        return false, "invalid data format"
    end

    self._store = data.store or {}
    self._stats = data.stats or self._stats

    -- 重建访问顺序
    local store_count = 0
    for _, _ in pairs(self._store) do store_count = store_count + 1 end
    local access_order = table.create(store_count, 0)
    local n = 0
    for key, _ in pairs(self._store) do
        n = n + 1
        access_order[n] = key
    end
    self._access_order = access_order

    return true
end

--- 序列化数据 @en Serialize data
-- @tparam mixed data 数据 @en Data
-- @treturn string 序列化字符串 @en Serialized string
function XiYuanCache:_serialize(data)
    -- 预分配：每个键产生一个字符串片段，加开闭括号
    local count = 0
    for _ in pairs(data) do count = count + 1 end
    local parts = table.create(count + 2, 0)
    parts[1] = "{"
    local n = 1

    for k, v in pairs(data) do
        if type(v) ~= "nil" then
            n = n + 1
            if type(k) == "string" then
                if type(v) == "string" then
                    parts[n] = "[\"" .. k .. "\"]=" .. string.format("%q", v) .. ","
                elseif type(v) == "table" then
                    parts[n] = "[\"" .. k .. "\"]=" .. self:_serialize(v) .. ","
                else
                    parts[n] = "[\"" .. k .. "\"]=" .. tostring(v) .. ","
                end
            else
                if type(v) == "string" then
                    parts[n] = "[" .. k .. "]=" .. string.format("%q", v) .. ","
                elseif type(v) == "table" then
                    parts[n] = "[" .. k .. "]=" .. self:_serialize(v) .. ","
                else
                    parts[n] = "[" .. k .. "]=" .. tostring(v) .. ","
                end
            end
        end
    end

    n = n + 1
    parts[n] = "}"
    return table.concat(parts, "", 1, n)
end

------------------------------------------------------------------------------
-- 统计
------------------------------------------------------------------------------

--- 获取统计信息 @en Get statistics
--- 获取统计信息 @en Get cache statistics
-- @treturn table 统计信息 @en Statistics
function XiYuanCache:get_stats()
    local total = self._stats.hits + self._stats.misses
    local hit_rate = total > 0 and (self._stats.hits / total) or 0

    return {
        hits = self._stats.hits,
        misses = self._stats.misses,
        hit_rate = hit_rate,
        evictions = self._stats.evictions,
        current_size = self._stats.current_size,
        memory_used = self._stats.memory_used,
        total_memory = self._options.max_memory,
    }
end

--- 获取缓存信息 @en Get cache info
--- 获取缓存信息 @en Get cache info
-- @treturn table 缓存信息 @en Cache info
function XiYuanCache:get_info()
    return {
        level = self._options.level,
        eviction = self._options.eviction,
        max_size = self._options.max_size,
        max_memory = self._options.max_memory,
        ttl = self._options.ttl,
        persist_path = self._options.persist_path,
        dirty = self._dirty,
    }
end

--- 重置统计 @en Reset statistics
--- 重置统计 @en Reset statistics
function XiYuanCache:reset_stats()
    self._stats.hits = 0
    self._stats.misses = 0
    self._stats.evictions = 0
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 估算大小 @en Estimate size
--- 估算大小 @en Estimate value size
-- @tparam mixed value 值 @en Value
-- @treturn number 大小（字节） @en Size in bytes
function XiYuanCache:_estimate_size(value)
    if type(value) == "string" then
        return #value
    elseif type(value) == "number" then
        return 8
    elseif type(value) == "boolean" then
        return 1
    elseif type(value) == "table" then
        local size = 0
        for k, v in pairs(value) do
            size = size + self:_estimate_size(k) + self:_estimate_size(v)
        end
        return size
    else
        return 0
    end
end

--- 获取缓存项数量 @en Count entries
--- 获取缓存项数量 @en Get cache count
-- @treturn number 数量 @en Count
function XiYuanCache:count()
    return self._stats.current_size
end

--- 获取所有键 @en Get all keys
--- 获取所有键 @en Get all keys
-- @treturn table 键列表 @en Key list
function XiYuanCache:keys()
    local keys = {}
    for key, _ in pairs(self._store) do
        table.insert(keys, key)
    end
    return keys
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

--- 设置选项 @en Set option
--- 设置选项 @en Set cache option
-- @tparam string key 键 @en Key
-- @tparam mixed value 值 @en Value
function XiYuanCache:set_option(key, value)
    self._options[key] = value
end

--- 获取选项 @en Get option
--- 获取选项 @en Get cache option
-- @tparam string key 键 @en Key
-- @treturn mixed 值 @en Value
function XiYuanCache:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

--- 创建内存缓存 @en Create memory cache
--- 创建内存缓存 @en Create memory cache
-- @tparam[opt] number max_size 最大大小 @en Max size
-- @treturn XiYuanCache 缓存实例 @en Cache instance
function XiYuanCache.new_memory(max_size)
    return XiYuanCache.new({
        level = XiYuanCache.LEVEL.MEMORY,
        max_size = max_size or 1000,
    })
end

--- 创建持久化缓存 @en Create persistent cache
--- 创建持久化缓存 @en Create persistent cache
-- @tparam string path 路径 @en Path
-- @tparam[opt] number max_size 最大大小 @en Max size
-- @treturn XiYuanCache 缓存实例 @en Cache instance
function XiYuanCache.new_persistent(path, max_size)
    return XiYuanCache.new({
        level = XiYuanCache.LEVEL.PERSISTENT,
        persist_path = path,
        max_size = max_size or 10000,
    })
end

return XiYuanCache
