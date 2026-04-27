--[[
    Connection Pool Module
    连接池模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Manages IMAP/SMTP connection pool to improve performance
    管理 IMAP/SMTP 连接池，提高性能
]]
local _M = {}
--[[
    连接池类
]]
local ConnectionPool = {}
ConnectionPool.__index = ConnectionPool
--[[
    创建新的连接池
    @param options table 配置选项
        - factory: 连接工厂函数
        - max_size: 最大连接数
        - idle_timeout: 空闲超时时间 (秒)
        - validate: 验证函数 (可选)
    @return table 连接池对象
]]
function _M.new(options)
    local instance = setmetatable({}, ConnectionPool)

    instance.factory = options.factory or function() end
    instance.max_size = options.max_size or 10
    instance.idle_timeout = options.idle_timeout or 300
    instance.validate = options.validate or function(_) return true end
    instance.destroy = options.destroy or function(_) end

    instance.connections = {}
    instance.waiting = {}
    instance.size = 0

    return instance
end
--[[
    获取连接
    @param callback function 回调函数
]]
function _M.acquire(self, callback)
    -- 先尝试从空闲池获取
    local now = os.time()

    for i, conn in ipairs(self.connections) do
        if now - conn.last_used <= self.idle_timeout then
            if self.validate(conn.connection) then
                -- 使用这个连接
                conn.last_used = now
                callback(true, conn.connection)
                return
            else
                -- 验证失败，销毁
                self.destroy(conn.connection)
                table.remove(self.connections, i)
                self.size = self.size - 1
            end
        end
    end

    -- 没有可用连接，尝试创建新的
    if self.size < self.max_size then
        local success, connection = pcall(self.factory)

        if success and connection then
            self.size = self.size + 1

            -- Store connection info (not used but kept for future use)
            -- 存储连接信息（未使用但保留以备将来使用）
            -- local conn_info = {
            --     connection = connection,
            --     last_used = now
            -- }

            callback(true, connection)
            return
        else
            callback(false, connection)
            return
        end
    end

    -- 达到最大连接数，加入等待队列
    table.insert(self.waiting, callback)
end
--[[
    释放连接回池中
    @param connection table 连接对象
]]
function _M.release(self, connection)
    -- 检查是否有等待的请求
    if #self.waiting > 0 then
        local callback = table.remove(self.waiting, 1)
        callback(true, connection)
        return
    end

    -- 放回空闲池
    table.insert(self.connections, {
        connection = connection,
        last_used = os.time()
    })
end
--[[
    销毁连接
    @param connection table 连接对象
]]
function _M.remove(self, connection)
    self.destroy(connection)
    self.size = self.size - 1
end
--[[
    清空连接池
]]
function _M.clear(self)
    for _, conn_info in ipairs(self.connections) do
        self.destroy(conn_info.connection)
    end

    self.connections = {}
    self.waiting = {}
    self.size = 0
end
--[[
    清理过期连接
]]
function _M.cleanup(self)
    local now = os.time()
    local to_remove = {}

    for i, conn_info in ipairs(self.connections) do
        if now - conn_info.last_used > self.idle_timeout then
            table.insert(to_remove, i)
            self.destroy(conn_info.connection)
        end
    end

    -- 从后往前删除
    for i = #to_remove, 1, -1 do
        table.remove(self.connections, to_remove[i])
        self.size = self.size - 1
    end
end
--[[
    获取统计信息
    @return table 统计信息
]]
function _M.get_stats(self)
    return {
        total = self.size,
        idle = #self.connections,
        waiting = #self.waiting,
        max = self.max_size
    }
end
--[[
    创建 IMAP 连接池
    @param config table IMAP 配置
    @return table 连接池
]]
function _M.create_imap_pool(config)
    local imap_client = require("xiyuan.lib.net.imap.client")

    return _M.new({
        factory = function()
            local client = imap_client.new(config)
            local success = client:connect()
            if success then
                if config.username and config.password then
                    client:login(config.username, config.password)
                end
                return client
            end
            return nil, "连接失败"
        end,
        max_size = config.pool_size or 5,
        idle_timeout = config.pool_timeout or 60,
        validate = function(c)
            return c and c.is_connected and c:is_connected()
        end,
        destroy = function(c)
            if c then
                pcall(function() c:disconnect() end)
            end
        end
    })
end
--[[
    创建 SMTP 连接池
    @param config table SMTP 配置
    @return table 连接池
]]
function _M.create_smtp_pool(config)
    local smtp_client = require("xiyuan.lib.net.smtp.client")

    return _M.new({
        factory = function()
            local client = smtp_client.new(config)
            local success = client:connect()
            if success then
                return client
            end
            return nil, "连接失败"
        end,
        max_size = config.pool_size or 5,
        idle_timeout = config.pool_timeout or 60,
        validate = function(c)
            return c and c.connected
        end,
        destroy = function(c)
            if c then
                pcall(function() c:close() end)
            end
        end
    })
end
return _M
