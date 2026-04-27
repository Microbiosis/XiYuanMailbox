--[[
    Connection Pool
    连接池

    Manage connection pooling for SMTP/IMAP connections
    管理 SMTP/IMAP 连接池

    Author: Microbiosis (明微)
    @version 1.0
]]
local _M = {}
-- Connection states / 连接状态
_M.State = { IDLE = "idle", ACTIVE = "active", CLOSED = "closed" }
-- Internal state / 内部状态
local pools = {}       -- host -> { connections }
local connections = {} -- connId -> connection
local initialized = false
local config = { max_per_host = 10, idle_timeout = 300 }
-- Generate unique ID / 生成唯一ID
local function genId()
    return tostring(os.time()) .. "_" .. tostring(math.random(10000, 99999))
end
--[[
    Initialize module
    初始化模块
    @param opts table|nil
]]
function _M.init(opts)
    if opts then config = opts end
    initialized = true
end
--[[
    Configure module
    配置模块
    @param opts table
]]
function _M.configure(opts)
    if opts then for k, v in pairs(opts) do config[k] = v end end
end
--[[
    Check if initialized
    检查是否已初始化
    @return boolean
]]
function _M.isInitialized()
    return initialized
end
--[[
    Create a connection
    创建连接
    @param connType string "smtp" or "imap"
    @param host string Host address
    @param opts table|nil Connection options
    @return string connId, table connection
]]
function _M.createConnection(connType, host, opts)
    opts = opts or {}
    local id = genId()

    local conn = {
        id = id,
        type = connType,
        host = host,
        port = opts.port or (connType == "smtp" and 25 or 143),
        state = _M.State.ACTIVE,
        created_at = os.time(),
        last_used = os.time(),
        user_id = opts.user_id,
        data = opts.data or {}
    }

    connections[id] = conn
    pools[host] = pools[host] or {}
    table.insert(pools[host], conn)

    return id, conn
end
--[[
    Get a connection from pool
    从池中获取连接
    @param connType string
    @param host string
    @param userId string|nil
    @return string|nil connId, table|nil connection
]]
function _M.getConnection(connType, host, userId)
    local pool = pools[host]
    if not pool then return nil, "No connections for host" end

    -- Find idle connection / 查找空闲连接
    for _, conn in ipairs(pool) do
        if conn.type == connType and conn.state == _M.State.IDLE then
            if not userId or conn.user_id == userId then
                conn.state = _M.State.ACTIVE
                conn.last_used = os.time()
                return conn.id, conn
            end
        end
    end

    return nil, "No available connection"
end
--[[
    Release connection back to pool
    释放连接回池
    @param connId string
    @return boolean
]]
function _M.releaseConnection(connId)
    local conn = connections[connId]
    if not conn then return false, "Connection not found" end

    conn.state = _M.State.IDLE
    conn.last_used = os.time()
    return true
end
--[[
    Close a connection
    关闭连接
    @param connId string
    @return boolean
]]
function _M.closeConnection(connId)
    local conn = connections[connId]
    if not conn then return false, "Connection not found" end

    conn.state = _M.State.CLOSED
    connections[connId] = nil

    -- Remove from pool / 从池中移除
    local pool = pools[conn.host]
    if pool then
        for i, c in ipairs(pool) do
            if c.id == connId then table.remove(pool, i) break end
        end
    end

    return true
end
--[[
    Release all connections for a user
    释放用户的所有连接
    @param userId string
]]
function _M.releaseUserConnections(userId)
    for _, conn in pairs(connections) do
        if conn.user_id == userId and conn.state == _M.State.ACTIVE then
            conn.state = _M.State.IDLE
        end
    end
end
--[[
    Close all connections for a host
    关闭主机的所有连接
    @param host string
]]
function _M.closeHostConnections(host)
    local pool = pools[host]
    if pool then
        for _, conn in ipairs(pool) do
            connections[conn.id] = nil
        end
        pools[host] = {}
    end
end
--[[
    Cleanup idle connections
    清理空闲连接
    @return number closed count
]]
function _M.cleanupIdleConnections()
    local closed = 0
    local now = os.time()

    for id, conn in pairs(connections) do
        if conn.state == _M.State.IDLE and (now - conn.last_used) > config.idle_timeout then
            _M.closeConnection(id)
            closed = closed + 1
        end
    end

    return closed
end
--[[
    Close all connections
    关闭所有连接
]]
function _M.closeAllConnections()
    connections = {}
    pools = {}
end
--[[
    Get connection info
    获取连接信息
    @param connId string
    @return table|nil
]]
function _M.getConnectionInfo(connId)
    return connections[connId]
end
--[[
    Get all connections
    获取所有连接
    @return table
]]
function _M.getAllConnections()
    local result = {}
    for _, conn in pairs(connections) do
        table.insert(result, conn)
    end
    return result
end
--[[
    Get connection counts
    获取连接计数
    @return table
]]
function _M.getCounts()
    local counts = { total = 0, active = 0, idle = 0 }
    for _, conn in pairs(connections) do
        counts.total = counts.total + 1
        if conn.state == _M.State.ACTIVE then counts.active = counts.active + 1
        elseif conn.state == _M.State.IDLE then counts.idle = counts.idle + 1 end
    end
    return counts
end
--[[
    Get statistics
    获取统计
    @return table
]]
function _M.getStats()
    return _M.getCounts()
end
--[[
    Get pool status
    获取池状态
    @return table
]]
function _M.getPoolStatus()
    local status = { hosts = {} }
    for host, pool in pairs(pools) do
        status.hosts[host] = #pool
    end
    return status
end
return _M
