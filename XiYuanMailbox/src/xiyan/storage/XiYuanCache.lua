--[[
XiYuanCache - XiYuan Mailbox 缓存系统

汐源邮箱 - 潮汐之源，连接无限

提供多级缓存支持：内存缓存、文件缓存、分布式缓存接口。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanCache = {}
XiYuanCache.__index = XiYuanCache

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 缓存级别
local CACHE_LEVEL = {
    MEMORY = 1,   -- 内存缓存
    FILE = 2,      -- 文件缓存
    DISTRIBUTED = 3, -- 分布式缓存（预留）
}

--- 淘汰策略
local EVICTION_POLICY = {
    LRU = "lru",      -- 最近最少使用
    LFU = "lfu",      -- 最不经常使用
    FIFO = "fifo",    -- 先进先出
    TTL = "ttl",      -- 基于过期时间
}

--- 默认配置
local DEFAULTS = {
    max_memory_items = 1000,        -- 内存缓存最大条目数
    max_memory_size = 10 * 1024 * 1024,  -- 内存缓存最大大小 (10MB)
    default_ttl = 3600,            -- 默认过期时间 (秒)
    file_cache_dir = nil,           -- 文件缓存目录
    max_file_size = 100 * 1024 * 1024,  -- 文件缓存单个最大 (100MB)
    file_cache_max = 500 * 1024 * 1024, -- 文件缓存总最大 (500MB)
    eviction_policy = EVICTION_POLICY.LRU,
    cleanup_interval = 300,         -- 清理间隔 (秒)
    compression_threshold = 1024,    -- 压缩阈值 (字节)
}

------------------------------------------------------------------------------
-- 内存缓存节点
------------------------------------------------------------------------------

---@class CacheNode
---@field key string 缓存键
---@field value any 缓存值
---@field size integer 大小
---@field created_at number 创建时间
---@field accessed_at number 最后访问时间
---@field access_count integer 访问次数
---@field ttl integer 过期时间 (秒)
---@field expires_at number 过期时间戳

------------------------------------------------------------------------------
-- XiYuanCache 实现
------------------------------------------------------------------------------

--- 创建缓存实例
-- @function new
-- @tparam table options 配置选项
-- @treturn XiYuanCache 缓存实例
function XiYuanCache.new(options)
    local self = setmetatable({}, XiYuanCache)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 内存缓存存储
    self._memory = {}          -- key -> CacheNode
    self._memory_order = {}    -- 访问顺序 (用于 LRU)
    self._memory_size = 0      -- 当前内存大小
    self._memory_count = 0     -- 当前条目数

    -- 文件缓存存储 (索引)
    self._file_index = {}      -- key -> {path, size, created_at, expires_at}
    self._file_size = 0       -- 当前文件缓存大小

    -- 统计信息
    self._stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
        expirations = 0,
        writes = 0,
        reads = 0,
    }

    -- 初始化文件缓存目录
    if self._options.file_cache_dir then
        self:_init_file_cache()
    end

    return self
end

------------------------------------------------------------------------------
-- 基础操作
------------------------------------------------------------------------------

--- 设置缓存
-- @function set
-- @tparam string key 缓存键
-- @param value 缓存值
-- @tparam[opt] integer ttl 过期时间 (秒)
-- @tparam[opt] string level 缓存级别 ("memory"|"file"|"both")
function XiYuanCache:set(key, value, ttl, level)
    ttl = ttl or self._options.default_ttl
    level = level or "memory"

    local size = self:_estimate_size(value)

    -- 内存缓存
    if level == "memory" or level == "both" then
        self:_set_memory(key, value, size, ttl)
    end

    -- 文件缓存
    if (level == "file" or level == "both") and self._options.file_cache_dir then
        self:_set_file(key, value, size, ttl)
    end

    self._stats.writes = self._stats.writes + 1
end

--- 获取缓存
-- @function get
-- @tparam string key 缓存键
-- @tparam[opt] string level 缓存级别 ("memory"|"file"|"both")
-- @treturn any,boolean 值和是否存在
function XiYuanCache:get(key, level)
    level = level or "memory"

    -- 内存缓存优先
    if level == "memory" or level == "both" then
        local value, found = self:_get_memory(key)
        if found then
            self._stats.hits = self._stats.hits + 1
            return value, true
        end
    end

    -- 文件缓存
    if (level == "file" or level == "both") and self._options.file_cache_dir then
        local value, found = self:_get_file(key)
        if found then
            -- 回填内存缓存
            if level == "both" then
                local size = self:_estimate_size(value)
                self:_set_memory(key, value, size, self._options.default_ttl)
            end
            self._stats.hits = self._stats.hits + 1
            return value, true
        end
    end

    self._stats.misses = self._stats.misses + 1
    return nil, false
end

--- 删除缓存
-- @function delete
-- @tparam string key 缓存键
-- @tparam[opt] string level 缓存级别
-- @treturn boolean 是否删除成功
function XiYuanCache:delete(key, level)
    level = level or "both"
    local deleted = false

    if level == "memory" or level == "both" then
        if self._memory[key] then
            self:_delete_memory(key)
            deleted = true
        end
    end

    if level == "file" or level == "both" then
        if self:_delete_file(key) then
            deleted = true
        end
    end

    return deleted
end

--- 清空缓存
-- @function clear
-- @tparam[opt] string level 缓存级别
function XiYuanCache:clear(level)
    level = level or "both"

    if level == "memory" or level == "both" then
        self._memory = {}
        self._memory_order = {}
        self._memory_size = 0
        self._memory_count = 0
    end

    if level == "file" or level == "both" then
        self:_clear_file_cache()
    end
end

--- 检查键是否存在
-- @function has
-- @tparam string key 缓存键
-- @treturn boolean 是否存在
function XiYuanCache:has(key)
    if self._memory[key] then
        local node = self._memory[key]
        if node.expires_at == 0 or node.expires_at > os.time() then
            return true
        end
    end

    if self._file_index[key] then
        local info = self._file_index[key]
        if info.expires_at == 0 or info.expires_at > os.time() then
            return true
        end
    end

    return false
end

--- 获取 TTL
-- @function ttl
-- @tparam string key 缓存键
-- @treturn integer,-1 剩余 TTL 或 -1 (无过期)
function XiYuanCache:ttl(key)
    local node = self._memory[key]
    if node then
        if node.expires_at == 0 then
            return -1
        end
        local remaining = node.expires_at - os.time()
        return remaining > 0 and remaining or 0
    end

    local info = self._file_index[key]
    if info then
        if info.expires_at == 0 then
            return -1
        end
        local remaining = info.expires_at - os.time()
        return remaining > 0 and remaining or 0
    end

    return -2  -- 键不存在
end

--- 设置 TTL
-- @function expire
-- @tparam string key 缓存键
-- @tparam integer ttl 新过期时间 (秒)
-- @treturn boolean 是否成功
function XiYuanCache:expire(key, ttl)
    local node = self._memory[key]
    if node then
        if ttl <= 0 then
            node.expires_at = 0
        else
            node.expires_at = os.time() + ttl
        end
        return true
    end

    local info = self._file_index[key]
    if info then
        if ttl <= 0 then
            info.expires_at = 0
        else
            info.expires_at = os.time() + ttl
        end
        return true
    end

    return false
end

------------------------------------------------------------------------------
-- 批量操作
------------------------------------------------------------------------------

--- 批量获取
-- @function mget
-- @tparam table keys 键列表
-- @treturn table 值映射
function XiYuanCache:mget(keys)
    local result = {}
    for _, key in ipairs(keys) do
        local value, found = self:get(key)
        if found then
            result[key] = value
        end
    end
    return result
end

--- 批量设置
-- @function mset
-- @tparam table items 键值对
-- @tparam[opt] integer ttl 过期时间
function XiYuanCache:mset(items, ttl)
    for key, value in pairs(items) do
        self:set(key, value, ttl)
    end
end

--- 批量删除
-- @function mdel
-- @tparam table keys 键列表
function XiYuanCache:mdel(keys)
    for _, key in ipairs(keys) do
        self:delete(key)
    end
end

------------------------------------------------------------------------------
-- 高级操作
------------------------------------------------------------------------------

--- 查找匹配键
-- @function keys
-- @tparam[opt] string pattern 模式 (Lua pattern)
-- @treturn table 匹配的键列表
function XiYuanCache:keys(pattern)
    local result = {}

    for key, _ in pairs(self._memory) do
        if not pattern or string.find(key, pattern) then
            table.insert(result, key)
        end
    end

    for key, info in pairs(self._file_index) do
        if not pattern or string.find(key, pattern) then
            if not result[key] then
                table.insert(result, key)
            end
        end
    end

    return result
end

--- 获取缓存信息
-- @function info
-- @tparam[opt] string key 缓存键
-- @treturn table|nil 缓存信息
function XiYuanCache:info(key)
    if key then
        local node = self._memory[key]
        if node then
            return {
                key = key,
                level = "memory",
                size = node.size,
                created_at = node.created_at,
                accessed_at = node.accessed_at,
                access_count = node.access_count,
                ttl = node.ttl,
                expires_at = node.expires_at,
            }
        end

        local info = self._file_index[key]
        if info then
            return {
                key = key,
                level = "file",
                size = info.size,
                created_at = info.created_at,
                expires_at = info.expires_at,
            }
        end

        return nil
    end

    -- 整体信息
    return {
        memory = {
            count = self._memory_count,
            size = self._memory_size,
            max_count = self._options.max_memory_items,
            max_size = self._options.max_memory_size,
        },
        file = {
            count = #self._file_index,
            size = self._file_size,
            max_size = self._options.file_cache_max,
            directory = self._options.file_cache_dir,
        },
        stats = self._stats,
    }
end

--- 获取命中率
-- @function hit_rate
-- @treturn number 命中率 (0-1)
function XiYuanCache:hit_rate()
    local total = self._stats.hits + self._stats.misses
    if total == 0 then
        return 0
    end
    return self._stats.hits / total
end

--- 重置统计
-- @function reset_stats
function XiYuanCache:reset_stats()
    self._stats = {
        hits = 0,
        misses = 0,
        evictions = 0,
        expirations = 0,
        writes = 0,
        reads = 0,
    }
end

------------------------------------------------------------------------------
-- 私有方法: 内存缓存
------------------------------------------------------------------------------

--- 设置内存缓存
function XiYuanCache:_set_memory(key, value, size, ttl)
    -- 检查是否需要淘汰
    while self._memory_count >= self._options.max_memory_items
        or self._memory_size + size > self._options.max_memory_size do
        if not self:_evict_memory() then
            break
        end
    end

    local now = os.time()
    local expires_at = ttl > 0 and (now + ttl) or 0

    -- 清理过期节点
    local old_node = self._memory[key]
    if old_node then
        self._memory_size = self._memory_size - old_node.size
    end

    -- 创建新节点
    local node = {
        key = key,
        value = value,
        size = size,
        created_at = old_node and old_node.created_at or now,
        accessed_at = now,
        access_count = old_node and old_node.access_count or 0,
        ttl = ttl,
        expires_at = expires_at,
    }

    self._memory[key] = node
    self._memory_size = self._memory_size + size
    self._memory_count = self._memory_count + (old_node and 0 or 1)

    -- 更新访问顺序
    self:_update_access_order(key)
end

--- 获取内存缓存
function XiYuanCache:_get_memory(key)
    local node = self._memory[key]
    if not node then
        return nil, false
    end

    -- 检查过期
    if node.expires_at > 0 and node.expires_at <= os.time() then
        self:_delete_memory(key)
        self._stats.expirations = self._stats.expirations + 1
        return nil, false
    end

    -- 更新访问信息
    node.accessed_at = os.time()
    node.access_count = node.access_count + 1
    self:_update_access_order(key)

    return node.value, true
end

--- 删除内存缓存
function XiYuanCache:_delete_memory(key)
    local node = self._memory[key]
    if node then
        self._memory_size = self._memory_size - node.size
        self._memory_count = self._memory_count - 1
        self._memory[key] = nil
        self:_remove_from_access_order(key)
    end
end

--- 淘汰内存缓存
function XiYuanCache:_evict_memory()
    local policy = self._options.eviction_policy

    if policy == EVICTION_POLICY.LRU then
        return self:_evict_lru()
    elseif policy == EVICTION_POLICY.LFU then
        return self:_evict_lfu()
    elseif policy == EVICTION_POLICY.FIFO then
        return self:_evict_fifo()
    else
        return self:_evict_lru()
    end
end

--- LRU 淘汰
function XiYuanCache:_evict_lru()
    if #self._memory_order == 0 then
        return false
    end

    -- 找到最久未使用的
    for i = 1, #self._memory_order do
        local key = self._memory_order[i]
        if self._memory[key] then
            self:_delete_memory(key)
            self._stats.evictions = self._stats.evictions + 1
            return true
        end
    end

    return false
end

--- LFU 淘汰
function XiYuanCache:_evict_lfu()
    local min_key = nil
    local min_count = math.huge

    for key, node in pairs(self._memory) do
        if node.access_count < min_count then
            min_count = node.access_count
            min_key = key
        end
    end

    if min_key then
        self:_delete_memory(min_key)
        self._stats.evictions = self._stats.evictions + 1
        return true
    end

    return false
end

--- FIFO 淘汰
function XiYuanCache:_evict_fifo()
    local oldest_key = nil
    local oldest_time = math.huge

    for key, node in pairs(self._memory) do
        if node.created_at < oldest_time then
            oldest_time = node.created_at
            oldest_key = key
        end
    end

    if oldest_key then
        self:_delete_memory(oldest_key)
        self._stats.evictions = self._stats.evictions + 1
        return true
    end

    return false
end

--- 更新访问顺序
function XiYuanCache:_update_access_order(key)
    self:_remove_from_access_order(key)
    table.insert(self._memory_order, key)
end

--- 从访问顺序中移除
function XiYuanCache:_remove_from_access_order(key)
    for i = #self._memory_order, 1, -1 do
        if self._memory_order[i] == key then
            table.remove(self._memory_order, i)
            break
        end
    end
end

------------------------------------------------------------------------------
-- 私有方法: 文件缓存
------------------------------------------------------------------------------

--- 初始化文件缓存
function XiYuanCache:_init_file_cache()
    local dir = self._options.file_cache_dir
    if dir and not self:_dir_exists(dir) then
        self:_mkdir(dir)
    end
end

--- 设置文件缓存
function XiYuanCache:_set_file(key, value, size, ttl)
    if size > self._options.max_file_size then
        return false
    end

    -- 检查大小限制
    while self._file_size + size > self._options.file_cache_max do
        if not self:_evict_file() then
            return false
        end
    end

    local filename = self:_key_to_filename(key)
    local filepath = self:_join_path(self._options.file_cache_dir, filename)
    local now = os.time()
    local expires_at = ttl > 0 and (now + ttl) or 0

    -- 序列化值
    local serialized, err = self:_serialize(value)
    if not serialized then
        return false
    end

    -- 写入文件
    local file, err = io.open(filepath, "wb")
    if not file then
        return false
    end

    file:write(serialized)
    file:close()

    -- 更新索引
    local old_info = self._file_index[key]
    if old_info then
        self._file_size = self._file_size - old_info.size
    end

    self._file_index[key] = {
        path = filepath,
        size = size,
        created_at = old_info and old_info.created_at or now,
        expires_at = expires_at,
    }

    self._file_size = self._file_size + size
    return true
end

--- 获取文件缓存
function XiYuanCache:_get_file(key)
    local info = self._file_index[key]
    if not info then
        return nil, false
    end

    -- 检查过期
    if info.expires_at > 0 and info.expires_at <= os.time() then
        self:_delete_file(key)
        self._stats.expirations = self._stats.expirations + 1
        return nil, false
    end

    -- 读取文件
    local file, err = io.open(info.path, "rb")
    if not file then
        self:_delete_file(key)
        return nil, false
    end

    local content = file:read("*all")
    file:close()

    -- 反序列化
    local value, err = self:_deserialize(content)
    if not value then
        self:_delete_file(key)
        return nil, false
    end

    return value, true
end

--- 删除文件缓存
function XiYuanCache:_delete_file(key)
    local info = self._file_index[key]
    if info then
        os.remove(info.path)
        self._file_size = self._file_size - info.size
        self._file_index[key] = nil
        return true
    end
    return false
end

--- 淘汰文件缓存
function XiYuanCache:_evict_file()
    local oldest_key = nil
    local oldest_time = math.huge

    for key, info in pairs(self._file_index) do
        if info.created_at < oldest_time then
            oldest_time = info.created_at
            oldest_key = key
        end
    end

    if oldest_key then
        local info = self._file_index[oldest_key]
        os.remove(info.path)
        self._file_size = self._file_size - info.size
        self._file_index[oldest_key] = nil
        self._stats.evictions = self._stats.evictions + 1
        return true
    end

    return false
end

--- 清空文件缓存
function XiYuanCache:_clear_file_cache()
    for key, info in pairs(self._file_index) do
        os.remove(info.path)
    end
    self._file_index = {}
    self._file_size = 0
end

------------------------------------------------------------------------------
-- 私有方法: 工具
------------------------------------------------------------------------------

--- 估算大小
function XiYuanCache:_estimate_size(value)
    local t = type(value)
    if t == "string" then
        return #value
    elseif t == "number" then
        return 8
    elseif t == "boolean" then
        return 1
    elseif t == "table" then
        local size = 0
        for k, v in pairs(value) do
            size = size + self:_estimate_size(k) + self:_estimate_size(v)
        end
        return size
    else
        return 0
    end
end

--- 序列化
function XiYuanCache:_serialize(value)
    local ok, result = pcall(function()
        -- 简单序列化：使用 Lua 格式
        -- TODO: 考虑使用更高效的序列化格式
        if type(value) == "string" then
            return string.format("S%s", value)
        elseif type(value) == "number" then
            return string.format("N%s", tostring(value))
        elseif type(value) == "boolean" then
            return string.format("B%s", value and "1" or "0")
        elseif type(value) == "table" then
            -- 简单 JSON 风格
            local parts = {}
            for k, v in pairs(value) do
                table.insert(parts, string.format("%q:%s", k, self:_serialize(v)))
            end
            return string.format("T{%s}", table.concat(parts, ","))
        else
            return nil, "unsupported type"
        end
    end)

    if ok then
        return result
    else
        return nil, result
    end
end

--- 反序列化
function XiYuanCache:_deserialize(str)
    local ok, result = pcall(function()
        if str:sub(1, 1) == "S" then
            return str:sub(2)
        elseif str:sub(1, 1) == "N" then
            return tonumber(str:sub(2))
        elseif str:sub(1, 1) == "B" then
            return str:sub(2) == "1"
        elseif str:sub(1, 1) == "T" then
            -- 简单解析
            local content = str:match("^T{(.*)}$")
            if not content or content == "" then
                return {}
            end
            local obj = {}
            for k, v in content:gmatch('"(.-)":(.-),?') do
                obj[k] = self:_deserialize(v)
            end
            return obj
        else
            return nil
        end
    end)

    if ok then
        return result
    else
        return nil, result
    end
end

--- 键转文件名
function XiYuanCache:_key_to_filename(key)
    -- 使用 MD5 风格哈希（简化版）
    local hash = 0
    for i = 1, #key do
        hash = (hash * 31 + string.byte(key, i)) % 2147483647
    end
    return string.format("%08x.dat", hash)
end

--- 连接路径
function XiYuanCache:_join_path(...)
    local parts = {...}
    return table.concat(parts, "/")
end

--- 目录是否存在
function XiYuanCache:_dir_exists(path)
    local f = io.open(path, "r")
    if f then
        f:close()
        return true
    end
    return false
end

--- 创建目录
function XiYuanCache:_mkdir(path)
    os.execute(string.format("mkdir -p %q", path))
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanCache.new,

    -- 常量
    LEVEL = CACHE_LEVEL,
    EVICTION = EVICTION_POLICY,
}
