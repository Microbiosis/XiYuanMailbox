--[[
XiYuanConnectionPool - 连接池管理

汐源邮箱 - 潮汐之源，连接无限

提供网络连接、数据库连接池的管理和复用功能。
]]

local setmetatable = setmetatable
local XiYuanConnectionPool = {}
XiYuanConnectionPool.__index = XiYuanConnectionPool
XiYuanConnectionPool.__name = "XiYuanConnectionPool"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 连接状态
XiYuanConnectionPool.STATUS = {
    IDLE = "idle",           -- 空闲
    ACTIVE = "active",       -- 活跃
    CLOSING = "closing",     -- 关闭中
    CLOSED = "closed",        -- 已关闭
}

--- 健康检查策略
XiYuanConnectionPool.HEALTH_CHECK = {
    NONE = 0,                -- 不检查
    BEFORE_USE = 1,          -- 使用前检查
    PERIODIC = 2,            -- 定期检查
    BOTH = 3,                -- 两者都检查
}

--- 负载均衡策略
XiYuanConnectionPool.BALANCE = {
    ROUND_ROBIN = "round_robin",  -- 轮询
    LEAST_LOADED = "least_loaded", -- 最小负载
    RANDOM = "random",            -- 随机
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class PooledConnection
---@field id string 连接ID
---@field connection any 实际连接对象
---@field status string 连接状态
---@field created_at number 创建时间
---@field last_used_at number 最后使用时间
---@field use_count number 使用次数
---@field healthy boolean 健康状态

---@class PoolConfig
---@field min_size number 最小连接数
---@field max_size number 最大连接数
---@field acquire_timeout number 获取连接超时（秒）
---@field idle_timeout number 空闲超时（秒）
---@field max_lifetime number 最大生命周期（秒）
---@field health_check number 健康检查策略
---@field health_check_interval number 健康检查间隔（秒）
---@field on_create function 创建连接的工厂函数
---@field on_close function 关闭连接的处理函数
---@field on_health_check function 健康检查函数

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------ @en Create new instance

--- 创建连接池实例 @en Create new instance
---@param config PoolConfig 配置 @en Create new instance
---@return XiYuanConnectionPool @en Create new instance
function XiYuanConnectionPool.new(config)
    if not config.on_create then
        error("XiYuanConnectionPool: on_create is required")
    end

    local self = setmetatable({}, XiYuanConnectionPool)

    -- 配置
    self._config = {
        min_size = config.min_size or 1,
        max_size = config.max_size or 10,
        acquire_timeout = config.acquire_timeout or 30,
        idle_timeout = config.idle_timeout or 300,
        max_lifetime = config.max_lifetime or 3600,
        health_check = config.health_check or XiYuanConnectionPool.HEALTH_CHECK.NONE,
        health_check_interval = config.health_check_interval or 60,
        on_create = config.on_create,
        on_close = config.on_close or function(conn) end,
        on_health_check = config.on_health_check or function(conn) return true end,
        balance = config.balance or XiYuanConnectionPool.BALANCE.ROUND_ROBIN,
    }

    -- 连接管理
    self._connections = {}
    self._idle_connections = {}
    self._active_connections = {}
    self._connection_counter = 0

    -- 统计
    self._stats = {
        total_acquired = 0,
        total_released = 0,
        total_created = 0,
        total_closed = 0,
        total_health_checks = 0,
        total_health_failures = 0,
        current_size = 0,
        idle_size = 0,
        active_size = 0,
        wait_count = 0,
        wait_time = 0,
    }

    -- 状态
    self._status = XiYuanConnectionPool.STATUS.IDLE
    self._closed = false

    -- 轮询索引
    self._round_robin_index = 0

    -- 初始化最小连接数
    self:_initialize_min_connections()

    return self
end

------------------------------------------------------------------------------
-- 连接管理
------------------------------------------------------------------------------

--- 初始化最小连接数
function XiYuanConnectionPool:_initialize_min_connections()
    for i = 1, self._config.min_size do
        local ok, conn = pcall(self._config.on_create)
        if ok then
            self._connection_counter = self._connection_counter + 1
            local pooled_conn = {
                id = tostring(self._connection_counter),
                connection = conn,
                status = XiYuanConnectionPool.STATUS.IDLE,
                created_at = os.time(),
                last_used_at = os.time(),
                use_count = 0,
                healthy = true,
            }
            self._connections[pooled_conn.id] = pooled_conn
            table.insert(self._idle_connections, pooled_conn.id)
            self._stats.total_created = self._stats.total_created + 1
        end
    end
    self._stats.current_size = #self._idle_connections
    self._stats.idle_size = self._stats.current_size
end

--- 获取连接
---@param timeout number 超时时间（秒）
---@return any|nil 连接对象
---@return string|nil 错误信息
function XiYuanConnectionPool:acquire(timeout)
    if self._closed then
        return nil, "pool is closed"
    end

    timeout = timeout or self._config.acquire_timeout
    local deadline = os.time() + timeout

    while os.time() < deadline do
        -- 尝试获取空闲连接
        local conn_id = self:_get_next_idle_connection()
        if conn_id then
            local pooled_conn = self._connections[conn_id]
            if pooled_conn then
                -- 健康检查
                if self._config.health_check >= XiYuanConnectionPool.HEALTH_CHECK.BEFORE_USE then
                    local ok, healthy = pcall(self._config.on_health_check, pooled_conn.connection)
                    if not ok or not healthy then
                        self:_close_connection(pooled_conn)
                        self._stats.total_health_failures = self._stats.total_health_failures + 1
                        goto continue
                    end
                    self._stats.total_health_checks = self._stats.total_health_checks + 1
                end

                -- 检查生命周期
                if os.time() - pooled_conn.created_at > self._config.max_lifetime then
                    self:_close_connection(pooled_conn)
                    goto continue
                end

                -- 标记为活跃
                pooled_conn.status = XiYuanConnectionPool.STATUS.ACTIVE
                pooled_conn.last_used_at = os.time()
                pooled_conn.use_count = pooled_conn.use_count + 1

                -- 从空闲列表移除
                for i, cid in ipairs(self._idle_connections) do
                    if cid == conn_id then
                        table.remove(self._idle_connections, i)
                        break
                    end
                end

                self._active_connections[conn_id] = pooled_conn
                self._stats.total_acquired = self._stats.total_acquired + 1
                self._stats.idle_size = #self._idle_connections
                self._stats.active_size = #self._active_connections

                return pooled_conn.connection
            end
        end

        -- 尝试创建新连接
        if #self._connections < self._config.max_size then
            local ok, conn = pcall(self._config.on_create)
            if ok then
                self._connection_counter = self._connection_counter + 1
                local pooled_conn = {
                    id = tostring(self._connection_counter),
                    connection = conn,
                    status = XiYuanConnectionPool.STATUS.ACTIVE,
                    created_at = os.time(),
                    last_used_at = os.time(),
                    use_count = 1,
                    healthy = true,
                }
                self._connections[pooled_conn.id] = pooled_conn
                self._active_connections[pooled_conn.id] = pooled_conn
                self._stats.total_created = self._stats.total_created + 1
                self._stats.total_acquired = self._stats.total_acquired + 1
                self._stats.current_size = #self._connections
                self._stats.active_size = #self._active_connections

                return pooled_conn.connection
            end
        end

        ::continue::
        -- 等待后重试
        self._stats.wait_count = self._stats.wait_count + 1
    end

    return nil, "timeout waiting for connection"
end

--- 释放连接
---@param connection any 连接对象
---@return boolean 是否成功
function XiYuanConnectionPool:release(connection)
    if not connection then
        return false
    end

    -- 找到对应的连接
    for id, pooled_conn in pairs(self._connections) do
        if pooled_conn.connection == connection then
            -- 检查空闲超时
            if os.time() - pooled_conn.last_used_at > self._config.idle_timeout then
                self:_close_connection(pooled_conn)
                return true
            end

            -- 标记为空闲
            pooled_conn.status = XiYuanConnectionPool.STATUS.IDLE

            -- 从活跃列表移除
            self._active_connections[id] = nil

            -- 添加到空闲列表
            table.insert(self._idle_connections, id)

            self._stats.total_released = self._stats.total_released + 1
            self._stats.idle_size = #self._idle_connections
            self._stats.active_size = #self._active_connections

            return true
        end
    end

    return false
end

--- 关闭连接
---@param pooled_conn PooledConnection 连接对象
function XiYuanConnectionPool:_close_connection(pooled_conn)
    pooled_conn.status = XiYuanConnectionPool.STATUS.CLOSED

    -- 从所有列表移除
    self._connections[pooled_conn.id] = nil
    self._active_connections[pooled_conn.id] = nil
    for i, cid in ipairs(self._idle_connections) do
        if cid == pooled_conn.id then
            table.remove(self._idle_connections, i)
            break
        end
    end

    -- 关闭实际连接
    pcall(self._config.on_close, pooled_conn.connection)

    self._stats.total_closed = self._stats.total_closed + 1
    self._stats.current_size = #self._connections
    self._stats.idle_size = #self._idle_connections
    self._stats.active_size = #self._active_connections
end

--- 获取下一个空闲连接
function XiYuanConnectionPool:_get_next_idle_connection()
    if #self._idle_connections == 0 then
        return nil
    end

    local balance = self._config.balance

    if balance == XiYuanConnectionPool.BALANCE.ROUND_ROBIN then
        self._round_robin_index = (self._round_robin_index % #self._idle_connections) + 1
        return self._idle_connections[self._round_robin_index]

    elseif balance == XiYuanConnectionPool.BALANCE.LEAST_LOADED then
        local best_id = nil
        local best_score = math.huge

        for _, conn_id in ipairs(self._idle_connections) do
            local conn = self._connections[conn_id]
            if conn then
                -- 考虑使用次数和创建时间
                local score = conn.use_count * 0.7 + (os.time() - conn.created_at) * 0.3
                if score < best_score then
                    best_score = score
                    best_id = conn_id
                end
            end
        end

        return best_id

    else  -- RANDOM
        local idx = math.random(1, #self._idle_connections)
        return self._idle_connections[idx]
    end
end

------------------------------------------------------------------------------
-- 健康检查
------------------------------------------------------------------------------

--- 执行健康检查
---@return number 检查的连接数
---@return number 失败的连接数
function XiYuanConnectionPool:health_check()
    local checked = 0
    local failed = 0

    for id, pooled_conn in pairs(self._connections) do
        if pooled_conn.status ~= XiYuanConnectionPool.STATUS.CLOSED then
            local ok, healthy = pcall(self._config.on_health_check, pooled_conn.connection)
            checked = checked + 1

            if not ok or not healthy then
                pooled_conn.healthy = false
                failed = failed + 1
                self:_close_connection(pooled_conn)
            else
                pooled_conn.healthy = true
            end
        end
    end

    self._stats.total_health_checks = self._stats.total_health_checks + checked
    self._stats.total_health_failures = self._stats.total_health_failures + failed

    return checked, failed
end

--- 清理空闲连接
---@return number 清理的连接数
function XiYuanConnectionPool:cleanup_idle()
    local cleaned = 0
    local min_size = self._config.min_size
    local now = os.time()

    -- 从最旧的开始清理
    table.sort(self._idle_connections, function(a, b)
        local conn_a = self._connections[a]
        local conn_b = self._connections[b]
        return (conn_a and conn_a.last_used_at or 0) < (conn_b and conn_b.last_used_at or 0)
    end)

    while #self._idle_connections > min_size do
        local conn_id = self._idle_connections[1]
        local pooled_conn = self._connections[conn_id]

        if pooled_conn and now - pooled_conn.last_used_at > self._config.idle_timeout then
            self:_close_connection(pooled_conn)
            cleaned = cleaned + 1
        else
            break
        end
    end

    return cleaned
end

------------------------------------------------------------------------------ @en Close
-- 连接池控制 @en Close
------------------------------------------------------------------------------ @en Close

--- 关闭连接池 @en Close
function XiYuanConnectionPool:close()
    if self._closed then
        return
    end

    self._status = XiYuanConnectionPool.STATUS.CLOSING

    -- 关闭所有活跃连接
    for id, pooled_conn in pairs(self._active_connections) do
        self:_close_connection(pooled_conn)
    end

    -- 关闭所有空闲连接
    for _, conn_id in ipairs(self._idle_connections) do
        local pooled_conn = self._connections[conn_id]
        if pooled_conn then
            self:_close_connection(pooled_conn)
        end
    end

    self._closed = true
    self._status = XiYuanConnectionPool.STATUS.CLOSED
end

--- 预热连接池
---@param count number 预热数量
---@return boolean 是否成功
function XiYuanConnectionPool:prewarm(count)
    count = math.min(count, self._config.max_size - #self._connections)

    for i = 1, count do
        local ok, conn = pcall(self._config.on_create)
        if ok then
            self._connection_counter = self._connection_counter + 1
            local pooled_conn = {
                id = tostring(self._connection_counter),
                connection = conn,
                status = XiYuanConnectionPool.STATUS.IDLE,
                created_at = os.time(),
                last_used_at = os.time(),
                use_count = 0,
                healthy = true,
            }
            self._connections[pooled_conn.id] = pooled_conn
            table.insert(self._idle_connections, pooled_conn.id)
            self._stats.total_created = self._stats.total_created + 1
        end
    end

    self._stats.current_size = #self._connections
    self._stats.idle_size = #self._idle_connections

    return true
end

------------------------------------------------------------------------------
-- 统计和监控
------------------------------------------------------------------------------

--- 获取统计信息
---@return table 统计信息
function XiYuanConnectionPool:get_stats()
    return {
        current_size = #self._connections,
        idle_size = #self._idle_connections,
        active_size = #self._active_connections,
        total_created = self._stats.total_created,
        total_closed = self._stats.total_closed,
        total_acquired = self._stats.total_acquired,
        total_released = self._stats.total_released,
        total_health_checks = self._stats.total_health_checks,
        total_health_failures = self._stats.total_health_failures,
        wait_count = self._stats.wait_count,
        max_size = self._config.max_size,
        min_size = self._config.min_size,
        avg_use_count = self:_calculate_avg_use_count(),
        avg_idle_time = self:_calculate_avg_idle_time(),
    }
end

--- 计算平均使用次数
function XiYuanConnectionPool:_calculate_avg_use_count()
    if #self._connections == 0 then
        return 0
    end

    local sum = 0
    for _, conn in pairs(self._connections) do
        sum = sum + conn.use_count
    end

    return sum / #self._connections
end

--- 计算平均空闲时间
function XiYuanConnectionPool:_calculate_avg_idle_time()
    if #self._idle_connections == 0 then
        return 0
    end

    local sum = 0
    local now = os.time()

    for _, conn_id in ipairs(self._idle_connections) do
        local conn = self._connections[conn_id]
        if conn then
            sum = sum + (now - conn.last_used_at)
        end
    end

    return sum / #self._idle_connections
end

--- 获取连接状态
---@param connection any 连接对象
---@return string|nil 状态
function XiYuanConnectionPool:get_connection_status(connection)
    for id, pooled_conn in pairs(self._connections) do
        if pooled_conn.connection == connection then
            return pooled_conn.status
        end
    end
    return nil
end

--- 获取连接信息
---@param connection any 连接对象
---@return table|nil 连接信息
function XiYuanConnectionPool:get_connection_info(connection)
    for id, pooled_conn in pairs(self._connections) do
        if pooled_conn.connection == connection then
            return {
                id = pooled_conn.id,
                status = pooled_conn.status,
                created_at = pooled_conn.created_at,
                last_used_at = pooled_conn.last_used_at,
                use_count = pooled_conn.use_count,
                healthy = pooled_conn.healthy,
            }
        end
    end
    return nil
end

return XiYuanConnectionPool
