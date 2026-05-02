--[[
XiYuanCacheOptimizer - 缓存优化器

汐源邮箱 - 潮汐之源，连接无限

提供缓存性能监控、预热、压缩等优化功能。
]]

local XiYuanCacheOptimizer = {}
XiYuanCacheOptimizer.__index = XiYuanCacheOptimizer
XiYuanCacheOptimizer.__name = "XiYuanCacheOptimizer"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 压缩级别
XiYuanCacheOptimizer.COMPRESSION = {
    NONE = 0,      -- 不压缩
    FAST = 1,      -- 快速压缩
    NORMAL = 2,    -- 正常压缩
    BEST = 3,      -- 最佳压缩
}

--- 预热策略
XiYuanCacheOptimizer.WARMUP = {
    LAZY = "lazy",         -- 懒加载
    EAGER = "eager",       -- 积极预热
    ADAPTIVE = "adaptive", -- 自适应
}

--- 统计指标
XiYuanCacheOptimizer.METRICS = {
    HITS = "hits",
    MISSES = "misses",
    EVICTIONS = "evictions",
    LATENCY = "latency",
    THROUGHPUT = "throughput",
    MEMORY = "memory",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建缓存优化器实例 @en Create new instance
---@param config table 配置 @en Create new instance
---@return XiYuanCacheOptimizer @en Create new instance
--- 初始化缓存优化器 @en Initialize cache optimizer
function XiYuanCacheOptimizer.new(config)
    config = config or {}

    local self = setmetatable({}, XiYuanCacheOptimizer)

    -- 配置
    self._compression = config.compression or XiYuanCacheOptimizer.COMPRESSION.NONE
    self._warmup_strategy = config.warmup or XiYuanCacheOptimizer.WARMUP.LAZY
    self._max_prefetch = config.max_prefetch or 100
    self._compression_threshold = config.compression_threshold or 1024  -- 超过此大小的数据才压缩

    -- 统计数据
    self._stats = {
        total_hits = 0,
        total_misses = 0,
        total_evictions = 0,
        total_bytes_saved = 0,
        compression_count = 0,
        prefetch_count = 0,
        avg_latency = 0,
        total_requests = 0,
    }

    -- 延迟统计
    self._latency_samples = {}
    self._max_latency_samples = 100

    -- 热点分析
    self._hotspot_threshold = config.hotspot_threshold or 10  -- 访问次数阈值
    self._hotspots = {}

    -- 预热队列
    self._prefetch_queue = {}

    return self
end

------------------------------------------------------------------------------
-- 统计分析
------------------------------------------------------------------------------

--- 记录缓存命中
--- 记录命中 @en Record cache hit
function XiYuanCacheOptimizer:record_hit(key)
    self._stats.total_hits = self._stats.total_hits + 1
    self._stats.total_requests = self._stats.total_requests + 1

    -- 记录热点
    self._hotspots[key] = (self._hotspots[key] or 0) + 1
end

--- 记录缓存未命中
--- 记录未命中 @en Record cache miss
function XiYuanCacheOptimizer:record_miss()
    self._stats.total_misses = self._stats.total_misses + 1
    self._stats.total_requests = self._stats.total_requests + 1
end

--- 记录淘汰
--- 记录驱逐 @en Record eviction
function XiYuanCacheOptimizer:record_eviction()
    self._stats.total_evictions = self._stats.total_evictions + 1
end

--- 记录压缩
---@param original_size number 原始大小
---@param compressed_size number 压缩后大小
--- 记录压缩 @en Record compression
function XiYuanCacheOptimizer:record_compression(original_size, compressed_size)
    self._stats.compression_count = self._stats.compression_count + 1
    self._stats.total_bytes_saved = self._stats.total_bytes_saved + (original_size - compressed_size)
end

--- 记录预取
--- 记录预取 @en Record prefetch
function XiYuanCacheOptimizer:record_prefetch()
    self._stats.prefetch_count = self._stats.prefetch_count + 1
end

--- 记录延迟
---@param latency number 延迟（毫秒）
--- 记录延迟 @en Record latency
function XiYuanCacheOptimizer:record_latency(latency)
    table.insert(self._latency_samples, latency)

    -- 保持样本数量
    while #self._latency_samples > self._max_latency_samples do
        table.remove(self._latency_samples, 1)
    end

    -- 计算平均延迟
    local sum = 0
    for _, v in ipairs(self._latency_samples) do
        sum = sum + v
    end
    self._stats.avg_latency = sum / #self._latency_samples
end

------------------------------------------------------------------------------
-- 性能分析
------------------------------------------------------------------------------

--- 获取命中率
---@return number 命中率 (0-1)
--- 获取命中率 @en Get hit rate
function XiYuanCacheOptimizer:get_hit_rate()
    local total = self._stats.total_hits + self._stats.total_misses
    if total == 0 then
        return 0
    end
    return self._stats.total_hits / total
end

--- 获取热点键列表
---@param limit number 返回数量限制
---@return table[] 热点键列表
--- 获取热点 @en Get hot spots
function XiYuanCacheOptimizer:get_hotspots(limit)
    limit = limit or 10

    local sorted = {}
    for k, v in pairs(self._hotspots) do
        table.insert(sorted, {key = k, count = v})
    end

    table.sort(sorted, function(a, b)
        return a.count > b.count
    end)

    local result = {}
    for i = 1, math.min(limit, #sorted) do
        table.insert(result, sorted[i])
    end

    return result
end

--- 获取性能统计
---@return table 统计信息
--- 获取统计 @en Get statistics
function XiYuanCacheOptimizer:get_stats()
    return {
        hit_rate = self:get_hit_rate(),
        total_hits = self._stats.total_hits,
        total_misses = self._stats.total_misses,
        total_evictions = self._stats.total_evictions,
        total_bytes_saved = self._stats.total_bytes_saved,
        compression_count = self._stats.compression_count,
        prefetch_count = self._stats.prefetch_count,
        avg_latency_ms = self._stats.avg_latency,
        total_requests = self._stats.total_requests,
        hotspot_count = #self:get_hotspots(),
    }
end

--- 重置统计数据
function XiYuanCacheOptimizer:reset_stats()
    self._stats = {
        total_hits = 0,
        total_misses = 0,
        total_evictions = 0,
        total_bytes_saved = 0,
        compression_count = 0,
        prefetch_count = 0,
        avg_latency = 0,
        total_requests = 0,
    }
    self._latency_samples = {}
end

------------------------------------------------------------------------------
-- 压缩功能
------------------------------------------------------------------------------

--- 压缩数据 @en Compress
---@param data string 原始数据
---@return string 压缩后的数据
function XiYuanCacheOptimizer:compress(data)
    if self._compression == XiYuanCacheOptimizer.COMPRESSION.NONE then
        return data
    end

    if #data < self._compression_threshold then
        return data
    end

    -- 简单的 RLE 压缩实现
    if self._compression >= XiYuanCacheOptimizer.COMPRESSION.FAST then
        return self:_rle_compress(data)
    end

    return data
end

--- 解压数据
---@param data string 压缩数据 @en Decompress
---@param original_size number 原始大小
---@return string 解压后的数据
function XiYuanCacheOptimizer:decompress(data, original_size)
    if #data == original_size then
        return data
    end

    return self:_rle_decompress(data)
end

--- RLE 压缩
function XiYuanCacheOptimizer:_rle_compress(data)
    local result = {}
    local i = 1
    local len = #data

    while i <= len do
        local char = data:sub(i, i)
        local count = 1

        while i + count <= len and data:sub(i + count, i + count) == char and count < 255 do
            count = count + 1
        end

        if count > 2 then
            table.insert(result, string.format("\255%02X%s", count, char))
        else
            for j = 1, count do
                table.insert(result, char)
            end
        end

        i = i + count
    end

    return table.concat(result)
end

--- RLE 解压
function XiYuanCacheOptimizer:_rle_decompress(data)
    local result = {}
    local i = 1
    local len = #data

    while i <= len do
        if data:sub(i, i) == "\255" and i + 2 <= len then
            local count = tonumber(data:sub(i + 1, i + 2), 16) or 1
            local char = data:sub(i + 3, i + 3)
            result[#result + 1] = string.rep(char, count)
            i = i + 3
        else
            result[#result + 1] = data:sub(i, i)
            i = i + 1
        end
    end

    return table.concat(result)
end

------------------------------------------------------------------------------
-- 预热功能
------------------------------------------------------------------------------

--- 添加预热项
---@param key string 缓存键
---@param loader function 加载函数
function XiYuanCacheOptimizer:add_prefetch(key, loader)
    if #self._prefetch_queue >= self._max_prefetch then
        return false
    end

    table.insert(self._prefetch_queue, {
        key = key,
        loader = loader,
        priority = 1,
    })

    return true
end

--- 执行预热
---@param cache table 缓存实例
---@param count number 预热数量
---@return number 实际预热数量
function XiYuanCacheOptimizer:warmup(cache, count)
    count = math.min(count or 10, #self._prefetch_queue)

    local warmed = 0

    for i = 1, count do
        local item = table.remove(self._prefetch_queue, 1)
        if item and item.loader then
            local ok, value = pcall(item.loader)
            if ok and value ~= nil then
                cache:set(item.key, value)
                warmed = warmed + 1
                self:record_prefetch()
            end
        end
    end

    return warmed
end

--- 根据热点预热
---@param cache table 缓存实例
---@param max_count number 最大数量
function XiYuanCacheOptimizer:warmup_hotspots(cache, max_count)
    max_count = max_count or 20
    local hotspots = self:get_hotspots(max_count)

    for _, item in ipairs(hotspots) do
        if item.count >= self._hotspot_threshold then
            -- 热点预热
            cache:touch(item.key)  -- 更新访问时间
        end
    end
end

------------------------------------------------------------------------------
-- 批量操作优化
------------------------------------------------------------------------------

--- 批量获取优化
---@param cache table 缓存实例
---@param keys string[] 键列表
---@return table<string, any> 结果映射
function XiYuanCacheOptimizer:batch_get(cache, keys)
    local start_time = os.clock()
    local results = {}

    for _, key in ipairs(keys) do
        local value = cache:get(key)
        if value ~= nil then
            results[key] = value
            self:record_hit(key)
        else
            self:record_miss()
        end
    end

    local latency = (os.clock() - start_time) * 1000
    self:record_latency(latency)

    return results
end

--- 批量设置优化
---@param cache table 缓存实例
---@param items table<string, any> 键值对
function XiYuanCacheOptimizer:batch_set(cache, items)
    local start_time = os.clock()

    for key, value in pairs(items) do
        cache:set(key, value)
    end

    local latency = (os.clock() - start_time) * 1000
    self:record_latency(latency)
end

--- 批量删除优化
---@param cache table 缓存实例
---@param keys string[] 键列表
function XiYuanCacheOptimizer:batch_delete(cache, keys)
    local start_time = os.clock()

    for _, key in ipairs(keys) do
        cache:delete(key)
    end

    local latency = (os.clock() - start_time) * 1000
    self:record_latency(latency)
end

------------------------------------------------------------------------------
-- 推荐系统
------------------------------------------------------------------------------

--- 获取优化建议
---@param cache table 缓存实例
---@return table[] 建议列表
function XiYuanCacheOptimizer:get_recommendations(cache)
    local recommendations = {}
    local stats = self:get_stats()

    -- 命中率建议
    if stats.hit_rate < 0.5 then
        table.insert(recommendations, {
            type = "hit_rate",
            priority = "high",
            message = "缓存命中率较低 ("
                .. string.format("%.1f%%", stats.hit_rate * 100)
                .. ")，建议增加缓存容量或优化缓存策略",
        })
    end

    -- 淘汰率建议
    if stats.total_evictions > stats.total_hits * 0.5 then
        table.insert(recommendations, {
            type = "eviction",
            priority = "high",
            message = "淘汰率较高，建议增加最大缓存条目数",
        })
    end

    -- 延迟建议
    if stats.avg_latency_ms > 10 then
        table.insert(recommendations, {
            type = "latency",
            priority = "medium",
            message = "平均延迟较高 ("
                .. string.format("%.2fms", stats.avg_latency_ms)
                .. ")，建议启用压缩或增加内存配额",
        })
    end

    -- 预热建议
    if stats.total_misses > stats.total_hits * 2 then
        table.insert(recommendations, {
            type = "warmup",
            priority = "medium",
            message = "未命中率较高，建议增加预热策略",
        })
    end

    return recommendations
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

--- 估算数据大小
---@param value any 任意值
---@return number 大小（字节）
function XiYuanCacheOptimizer:estimate_size(value)
    if type(value) == "string" then
        return #value
    elseif type(value) == "number" then
        return 8
    elseif type(value) == "boolean" then
        return 1
    elseif type(value) == "table" then
        local size = 0
        for k, v in pairs(value) do
            size = size + self:estimate_size(k) + self:estimate_size(v)
        end
        return size
    else
        return 0
    end
end

return XiYuanCacheOptimizer
