---
--- 汐源邮箱 TTL 缓存策略
--- 基于时间的过期策略
---

local xiyuan_cache_ttl = {}
local _M = xiyuan_cache_ttl

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TTL Cache"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- TTL 条目
-- ============================================

local TTLEntry = {}
TTLEntry.__index = TTLEntry

function TTLEntry.create(key, value, ttl)
    local self = setmetatable({}, TTLEntry)

    self.key = key
    self.value = value
    self.ttl = ttl
    self.created_at = xiyuan_time.time()
    self.expires_at = self.created_at + ttl
    self.access_count = 0
    self.last_accessed = self.created_at

    return self
end

function TTLEntry:is_expired()
    return xiyuan_time.time() > self.expires_at
end

function TTLEntry:get_remaining_ttl()
    local remaining = self.expires_at - xiyuan_time.time()
    return remaining > 0 and remaining or 0
end

function TTLEntry:touch()
    self.access_count = self.access_count + 1
    self.last_accessed = xiyuan_time.time()
end

function TTLEntry:refresh(ttl)
    self.ttl = ttl or self.ttl
    self.expires_at = xiyuan_time.time() + self.ttl
    self:touch()
end

function TTLEntry:update(value)
    self.value = value
    self:touch()
end

-- ============================================
-- TTL 缓存
-- ============================================

local TTLCache = {}
TTLCache.__index = TTLCache

--- 创建 TTL 缓存实例
function _M.create(options)
    local self = setmetatable({}, TTLCache)

    options = options or {}

    self.name = options.name or "ttl_cache"
    self.default_ttl = options.default_ttl or 3600  -- 默认 1 小时
    self.max_entries = options.max_entries or 10000
    self.cleanup_interval = options.cleanup_interval or 60  -- 清理间隔（秒）
    self.on_expire = options.on_expire or nil  -- 过期回调
    self.on_evict = options.on_evict or nil    -- 驱逐回调

    self._entries = {}  -- key -> TTLEntry
    self._expiry_index = {}  -- expires_at -> [keys] 便于快速查找过期

    self._last_cleanup = xiyuan_time.time()

    -- 统计
    self.stats = {
        hits = 0,
        misses = 0,
        sets = 0,
        expirations = 0,
        evictions = 0,
        cleanups = 0,
    }

    return self
end

--- 获取值
function TTLCache:get(key)
    self:_maybe_cleanup()

    local entry = self._entries[key]
    if not entry then
        self.stats.misses = self.stats.misses + 1
        return nil
    end

    if entry:is_expired() then
        self:_remove(key)
        self.stats.misses = self.stats.misses + 1
        self.stats.expirations = self.stats.expirations + 1

        if self.on_expire then
            self.on_expire(key, entry.value)
        end

        return nil
    end

    entry:touch()
    self.stats.hits = self.stats.hits + 1
    return entry.value
end

--- 设置值
function TTLCache:set(key, value, ttl)
    ttl = ttl or self.default_ttl

    -- 清理过期条目
    self:_maybe_cleanup()

    local entry = self._entries[key]
    if entry then
        -- 更新现有条目
        entry:update(value)
        entry:refresh(ttl)
        self:_update_expiry_index(key)
    else
        -- 检查容量
        if #self._entries >= self.max_entries then
            self:_evict_oldest()
        end

        -- 创建新条目
        entry = TTLEntry.create(key, value, ttl)
        self._entries[key] = entry
        self:_add_to_expiry_index(key)
    end

    self.stats.sets = self.stats.sets + 1
    return true
end

--- 批量设置
function TTLCache:set_many(items, ttl)
    for key, value in pairs(items) do
        self:set(key, value, ttl)
    end
end

--- 获取或设置
function TTLCache:get_or_set(key, factory, ttl)
    local value = self:get(key)
    if value ~= nil then
        return value
    end

    local ok, new_value = pcall(factory)
    if not ok then
        return nil, new_value
    end

    if new_value ~= nil then
        self:set(key, new_value, ttl)
    end

    return new_value
end

--- 检查存在
function TTLCache:has(key)
    self:_maybe_cleanup()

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

--- 获取 TTL
function TTLCache:get_ttl(key)
    local entry = self._entries[key]
    if not entry then
        return nil
    end

    if entry:is_expired() then
        return 0
    end

    return entry:get_remaining_ttl()
end

--- 刷新 TTL
function TTLCache:refresh(key, ttl)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    entry:refresh(ttl)
    return true
end

--- 延长 TTL
function TTLCache:touch(key)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    entry:touch()
    return true
end

--- 删除
function TTLCache:delete(key)
    return self:_remove(key)
end

--- 内部删除
function TTLCache:_remove(key)
    local entry = self._entries[key]
    if not entry then
        return false
    end

    if self.on_evict then
        self.on_evict(key, entry.value)
    end

    self:_remove_from_expiry_index(key)
    self._entries[key] = nil

    return true
end

--- 清空
function TTLCache:clear()
    for key, entry in pairs(self._entries) do
        if self.on_evict then
            self.on_evict(key, entry.value)
        end
    end

    self._entries = {}
    self._expiry_index = {}
end

--- 可能执行清理
function TTLCache:_maybe_cleanup()
    local now = xiyuan_time.time()
    if now - self._last_cleanup < self.cleanup_interval then
        return
    end

    self:_cleanup()
end

--- 执行清理
function TTLCache:_cleanup()
    local now = xiyuan_time.time()
    local removed = 0

    -- 按过期时间排序清理
    local expired_keys = {}
    for key, entry in pairs(self._entries) do
        if now > entry.expires_at then
            table.insert(expired_keys, key)
        end
    end

    for _, key in ipairs(expired_keys) do
        local entry = self._entries[key]
        if entry and now > entry.expires_at then
            if self.on_expire then
                self.on_expire(key, entry.value)
            end
            self:_remove(key)
            removed = removed + 1
        end
    end

    self._last_cleanup = now
    self.stats.cleanups = self.stats.cleanups + 1
    self.stats.expirations = self.stats.expirations + removed
end

--- 驱逐最旧的条目
function TTLCache:_evict_oldest()
    local oldest_key = nil
    local oldest_time = nil

    for key, entry in pairs(self._entries) do
        if not oldest_time or entry.created_at < oldest_time then
            oldest_key = key
            oldest_time = entry.created_at
        end
    end

    if oldest_key then
        self:_remove(oldest_key)
        self.stats.evictions = self.stats.evictions + 1
    end
end

--- 添加到过期索引
function TTLCache:_add_to_expiry_index(key)
    local entry = self._entries[key]
    if not entry then return end

    local expiry_bucket = math.floor(entry.expires_at)
    if not self._expiry_index[expiry_bucket] then
        self._expiry_index[expiry_bucket] = {}
    end

    table.insert(self._expiry_index[expiry_bucket], key)
end

--- 更新过期索引
function TTLCache:_update_expiry_index(key)
    self:_remove_from_expiry_index(key)
    self:_add_to_expiry_index(key)
end

--- 从过期索引移除
function TTLCache:_remove_from_expiry_index(key)
    local entry = self._entries[key]
    if not entry then return end

    local expiry_bucket = math.floor(entry.expires_at)
    if self._expiry_index[expiry_bucket] then
        for i, k in ipairs(self._expiry_index[expiry_bucket]) do
            if k == key then
                table.remove(self._expiry_index[expiry_bucket], i)
                break
            end
        end

        if #self._expiry_index[expiry_bucket] == 0 then
            self._expiry_index[expiry_bucket] = nil
        end
    end
end

--- 获取统计
function TTLCache:get_stats()
    local hit_rate = 0
    local total = self.stats.hits + self.stats.misses
    if total > 0 then
        hit_rate = self.stats.hits / total
    end

    return {
        size = #self._entries,
        max_entries = self.max_entries,
        hit_rate = hit_rate,
        hits = self.stats.hits,
        misses = self.stats.misses,
        sets = self.stats.sets,
        expirations = self.stats.expirations,
        evictions = self.stats.evictions,
        cleanups = self.stats.cleanups,
        last_cleanup = self._last_cleanup,
    }
end

--- 获取所有键
function TTLCache:keys()
    self:_maybe_cleanup()
    local keys = {}
    for key, _ in pairs(self._entries) do
        table.insert(keys, key)
    end
    return keys
end

--- 获取所有条目
function TTLCache:entries()
    self:_maybe_cleanup()
    local result = {}
    for key, entry in pairs(self._entries) do
        result[key] = entry.value
    end
    return result
end

--- 获取即将过期的条目
function TTLCache:get_expiring_soon(threshold)
    threshold = threshold or 300  -- 默认 5 分钟
    local now = xiyuan_time.time()
    local threshold_time = now + threshold

    local result = {}
    for key, entry in pairs(self._entries) do
        if entry.expires_at <= threshold_time then
            result[key] = {
                value = entry.value,
                remaining_ttl = entry:get_remaining_ttl(),
            }
        end
    end

    return result
end

--- 迭代器
function TTLCache:pairs()
    return self:entries()
end

-- ============================================
-- 分层 TTL 缓存
-- ============================================

local LayeredTTLCache = {}
LayeredTTLCache.__index = LayeredTTLCache

--- 创建分层 TTL 缓存
function _M.create_layered(options)
    local self = setmetatable({}, LayeredTTLCache)

    options = options or {}

    -- 多层 TTL 配置
    -- 例如：{ { ttl = 60, size = 100 }, { ttl = 3600, size = 1000 }, { ttl = 86400, size = 10000 } }
    self.layers = options.layers or {
        { ttl = 60, name = "minute" },      -- 1 分钟
        { ttl = 300, name = "five_minutes" }, -- 5 分钟
        { ttl = 3600, name = "hour" },      -- 1 小时
        { ttl = 86400, name = "day" },      -- 1 天
        { ttl = 604800, name = "week" },    -- 1 周
    }

    self.default_ttl = options.default_ttl or self.layers[3].ttl
    self.on_evict = options.on_evict or nil

    -- 每层一个缓存
    self._caches = {}
    for i, layer in ipairs(self.layers) do
        self._caches[i] = _M.create({
            name = layer.name,
            default_ttl = layer.ttl,
            max_entries = options.max_entries or 10000,
            on_evict = self.on_evict,
        })
    end

    self.stats = {
        hits = 0,
        misses = 0,
        layer_hits = {},
    }

    for i, _ in ipairs(self.layers) do
        self.stats.layer_hits[i] = 0
    end

    return self
end

--- 获取值
function LayeredTTLCache:get(key)
    for i, cache in ipairs(self._caches) do
        if cache:has(key) then
            local value = cache:get(key)
            self.stats.hits = self.stats.hits + 1
            self.stats.layer_hits[i] = self.stats.layer_hits[i] + 1

            -- 刷新到更高层
            if i > 1 then
                self._caches[i - 1]:set(key, value)
            end

            return value
        end
    end

    self.stats.misses = self.stats.misses + 1
    return nil
end

--- 设置值
function LayeredTTLCache:set(key, value, ttl)
    -- 根据 TTL 选择合适的层
    local layer_index = self:_select_layer(ttl or self.default_ttl)

    -- 设置到选中层及其以上的所有层
    for i = layer_index, #self._caches do
        self._caches[i]:set(key, value)
    end
end

--- 选择层
function LayeredTTLCache:_select_layer(ttl)
    for i, layer in ipairs(self.layers) do
        if ttl <= layer.ttl then
            return i
        end
    end
    return #self.layers
end

--- 删除
function LayeredTTLCache:delete(key)
    for _, cache in ipairs(self._caches) do
        cache:delete(key)
    end
end

--- 清空
function LayeredTTLCache:clear()
    for _, cache in ipairs(self._caches) do
        cache:clear()
    end
end

--- 获取统计
function LayeredTTLCache:get_stats()
    local total_entries = 0
    local layer_stats = {}

    for i, cache in ipairs(self._caches) do
        local stats = cache:get_stats()
        layer_stats[i] = {
            name = self.layers[i].name,
            ttl = self.layers[i].ttl,
            entries = stats.size,
            hits = stats.hits,
        }
        total_entries = total_entries + stats.size
    end

    return {
        total_entries = total_entries,
        hit_rate = self.stats.hits / (self.stats.hits + self.stats.misses),
        hits = self.stats.hits,
        misses = self.stats.misses,
        layer_hits = self.stats.layer_hits,
        layers = layer_stats,
    }
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建标准 TTL 缓存
function _M.new(options)
    return _M.create(options)
end

--- 创建分层 TTL 缓存
function _M.new_layered(options)
    return _M.create_layered(options)
end

return _M
