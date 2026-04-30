---
--- 汐源邮箱 LRU 缓存策略
--- 最近最少使用淘汰策略
---

local xiyuan_cache_lru = {}
local _M = xiyuan_cache_lru

-- ============================================
-- 模块信息
-- ============================================

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan LRU Cache"

-- ============================================
-- 依赖模块
-- ============================================

local xiyuan_time = require("xiyuan.xiyuan_utils").time

-- ============================================
-- LRU 节点
-- ============================================

local LRUNode = {}
LRUNode.__index = LRUNode

function LRUNode.create(key, value)
    local self = setmetatable({}, LRUNode)

    self.key = key
    self.value = value
    self.prev = nil
    self.next = nil
    self.accessed_at = xiyuan_time.time()
    self.created_at = self.accessed_at

    return self
end

function LRUNode:touch()
    self.accessed_at = xiyuan_time.time()
end

function LRUNode:update(value)
    self.value = value
    self.accessed_at = xiyuan_time.time()
end

-- ============================================
-- LRU 双向链表
-- ============================================

local LRULinkedList = {}
LRULinkedList.__index = LRULinkedList

function _M.create_linked_list()
    local self = setmetatable({}, LRULinkedList)

    self.head = nil  -- 最久未使用的
    self.tail = nil  -- 最近使用的
    self.size = 0

    return self
end

--- 添加到尾部（最近使用）
function LRULinkedList:push(node)
    node.prev = self.tail
    node.next = nil

    if self.tail then
        self.tail.next = node
    end
    self.tail = node

    if not self.head then
        self.head = node
    end

    self.size = self.size + 1
end

--- 移除节点
function LRULinkedList:remove(node)
    if node.prev then
        node.prev.next = node.next
    else
        self.head = node.next
    end

    if node.next then
        node.next.prev = node.prev
    else
        self.tail = node.prev
    end

    node.prev = nil
    node.next = nil
    self.size = self.size - 1
end

--- 移动到尾部（最近使用）
function LRULinkedList:move_to_tail(node)
    if node == self.tail then
        return
    end

    self:remove(node)
    self:push(node)
end

--- 获取最久未使用的节点
function LRULinkedList:get_oldest()
    return self.head
end

--- 获取最近使用的节点
function LRULinkedList:get_newest()
    return self.tail
end

--- 检查是否为空
function LRULinkedList:is_empty()
    return self.size == 0
end

--- 清空
function LRULinkedList:clear()
    self.head = nil
    self.tail = nil
    self.size = 0
end

-- ============================================
-- LRU 缓存
-- ============================================

local LRUCache = {}
LRUCache.__index = LRUCache

--- 创建 LRU 缓存实例
function _M.create(options)
    local self = setmetatable({}, LRUCache)

    options = options or {}

    self.name = options.name or "lru_cache"
    self.max_size = options.max_size or 1000
    self.on_evict = options.on_evict or nil
    self.ttl = options.ttl or nil  -- 可选的 TTL

    self._cache = {}  -- key -> LRUNode
    self._list = _M.create_linked_list()

    -- 统计
    self.stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
    }

    return self
end

--- 获取值
function LRUCache:get(key)
    local node = self._cache[key]
    if not node then
        self.stats.misses = self.stats.misses + 1
        return nil
    end

    -- 检查 TTL
    if self.ttl then
        local age = xiyuan_time.time() - node.accessed_at
        if age > self.ttl then
            self:_remove(key)
            self.stats.misses = self.stats.misses + 1
            return nil
        end
    end

    -- 移动到尾部（最近使用）
    self._list:move_to_tail(node)
    node:touch()

    self.stats.hits = self.stats.hits + 1
    return node.value
end

--- 设置值
function LRUCache:set(key, value)
    local node = self._cache[key]
    if node then
        -- 更新现有节点
        node:update(value)
        self._list:move_to_tail(node)
    else
        -- 创建新节点
        -- 先检查容量
        while #self._cache >= self.max_size do
            self:_evict_oldest()
        end

        node = LRUNode.create(key, value)
        self._cache[key] = node
        self._list:push(node)
    end

    return true
end

--- 检查是否存在
function LRUCache:has(key)
    if not self._cache[key] then
        return false
    end

    -- 检查 TTL
    if self.ttl then
        local node = self._cache[key]
        local age = xiyuan_time.time() - node.accessed_at
        if age > self.ttl then
            self:_remove(key)
            return false
        end
    end

    return true
end

--- 删除
function LRUCache:delete(key)
    return self:_remove(key)
end

--- 内部删除
function LRUCache:_remove(key)
    local node = self._cache[key]
    if not node then
        return false
    end

    -- 调用回调
    if self.on_evict then
        self.on_evict(key, node.value)
    end

    self._list:remove(node)
    self._cache[key] = nil

    return true
end

--- 驱逐最旧条目
function LRUCache:_evict_oldest()
    local oldest = self._list:get_oldest()
    if oldest then
        self:_remove(oldest.key)
        self.stats.evictions = self.stats.evictions + 1
    end
end

--- 清空
function LRUCache:clear()
    if self.on_evict then
        for key, node in pairs(self._cache) do
            self.on_evict(key, node.value)
        end
    end

    self._cache = {}
    self._list:clear()
end

--- 获取命中统计
function LRUCache:get_stats()
    local hit_rate = 0
    local total = self.stats.hits + self.stats.misses
    if total > 0 then
        hit_rate = self.stats.hits / total
    end

    return {
        size = #self._cache,
        max_size = self.max_size,
        hit_rate = hit_rate,
        hits = self.stats.hits,
        misses = self.stats.misses,
        evictions = self.stats.evictions,
    }
end

--- 获取最近使用的条目
function LRUCache:get_recently_used(count)
    count = count or 10
    local result = {}
    local node = self._list.tail

    while node and count > 0 do
        table.insert(result, {
            key = node.key,
            value = node.value,
            accessed_at = node.accessed_at,
        })
        node = node.prev
        count = count - 1
    end

    return result
end

--- 获取最少使用的条目
function LRUCache:get_least_used(count)
    count = count or 10
    local result = {}
    local node = self._list.head

    while node and count > 0 do
        table.insert(result, {
            key = node.key,
            value = node.value,
            accessed_at = node.accessed_at,
        })
        node = node.next
        count = count - 1
    end

    return result
end

--- 迭代器
function LRUCache:pairs()
    local node = self._list.tail
    return function()
        if node then
            local k = node.key
            local v = node.value
            node = node.prev
            return k, v
        end
        return nil
    end
end

-- ============================================
-- TTL-Aware LRU
-- ============================================

local TTLLRUCache = {}
TTLLRUCache.__index = TTLLRUCache

function _M.create_ttl_cache(options)
    local self = setmetatable({}, TTLLRUCache)

    options = options or {}

    self.name = options.name or "ttl_lru_cache"
    self.max_size = options.max_size or 1000
    self.default_ttl = options.default_ttl or 3600  -- 默认 1 小时
    self.on_evict = options.on_evict or nil

    self._cache = {}  -- key -> { node, expires_at }
    self._list = _M.create_linked_list()
    self._expiry_queue = {}  -- 按过期时间排序的队列

    self.stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
        expirations = 0,
    }

    return self
end

function TTLLRUCache:get(key)
    local entry = self._cache[key]
    if not entry then
        self.stats.misses = self.stats.misses + 1
        return nil
    end

    -- 检查是否过期
    if xiyuan_time.time() > entry.expires_at then
        self:_remove(key)
        self.stats.misses = self.stats.misses + 1
        self.stats.expirations = self.stats.expirations + 1
        return nil
    end

    entry.node:touch()
    self._list:move_to_tail(entry.node)

    self.stats.hits = self.stats.hits + 1
    return entry.node.value
end

function TTLLRUCache:set(key, value, ttl)
    ttl = ttl or self.default_ttl

    local expires_at = xiyuan_time.time() + ttl

    local entry = self._cache[key]
    if entry then
        entry.node:update(value)
        entry.expires_at = expires_at
        self._list:move_to_tail(entry.node)
    else
        while #self._cache >= self.max_size do
            self:_evict_one()
        end

        local node = LRUNode.create(key, value)
        entry = {
            node = node,
            expires_at = expires_at,
        }
        self._cache[key] = entry
        self._list:push(node)
    end

    return true
end

function TTLLRUCache:_remove(key)
    local entry = self._cache[key]
    if not entry then
        return false
    end

    if self.on_evict then
        self.on_evict(key, entry.node.value)
    end

    self._list:remove(entry.node)
    self._cache[key] = nil

    return true
end

function TTLLRUCache:_evict_one()
    -- 优先驱逐过期条目
    local now = xiyuan_time.time()
    for key, entry in pairs(self._cache) do
        if now > entry.expires_at then
            self:_remove(key)
            self.stats.expirations = self.stats.expirations + 1
            return
        end
    end

    -- 否则驱逐最旧的
    local oldest = self._list:get_oldest()
    if oldest then
        self:_remove(oldest.key)
        self.stats.evictions = self.stats.evictions + 1
    end
end

function TTLLRUCache:has(key)
    local entry = self._cache[key]
    if not entry then
        return false
    end

    if xiyuan_time.time() > entry.expires_at then
        self:_remove(key)
        return false
    end

    return true
end

function TTLLRUCache:delete(key)
    return self:_remove(key)
end

function TTLLRUCache:clear()
    for key, entry in pairs(self._cache) do
        if self.on_evict then
            self.on_evict(key, entry.node.value)
        end
    end

    self._cache = {}
    self._list:clear()
end

function TTLLRUCache:get_stats()
    local hit_rate = 0
    local total = self.stats.hits + self.stats.misses
    if total > 0 then
        hit_rate = self.stats.hits / total
    end

    return {
        size = #self._cache,
        max_size = self.max_size,
        hit_rate = hit_rate,
        hits = self.stats.hits,
        misses = self.stats.misses,
        evictions = self.stats.evictions,
        expirations = self.stats.expirations,
    }
end

function TTLLRUCache:pairs()
    local node = self._list.tail
    return function()
        if node then
            local k = node.key
            local v = node.value
            node = node.prev
            return k, v
        end
        return nil
    end
end

-- ============================================
-- 工厂函数
-- ============================================

--- 创建标准 LRU 缓存
function _M.new(options)
    return _M.create(options)
end

--- 创建 TTL LRU 缓存
function _M.new_with_ttl(options)
    return _M.create_ttl_cache(options)
end

return _M
