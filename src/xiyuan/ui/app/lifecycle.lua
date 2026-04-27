--[[
    Lifecycle Module
    生命周期管理模块

    Provides application lifecycle management
    提供应用程序生命周期管理

    Lua 5.5 Features Used:
    - {) - 高效表创建
]]
local _M = {}
-- Lifecycle states / 生命周期状态
_M.LifecycleState = {
    CREATED = "created",
    INITIALIZING = "initializing",
    INITIALIZED = "initialized",
    RUNNING = "running",
    PAUSED = "paused",
    STOPPING = "stopping",
    STOPPED = "stopped"
}
-- Lifecycle events / 生命周期事件
_M.Events = {
    BEFORE_INIT = "before_init",
    AFTER_INIT = "after_init",
    BEFORE_RUN = "before_run",
    AFTER_RUN = "after_run",
    BEFORE_PAUSE = "before_pause",
    AFTER_PAUSE = "after_pause",
    BEFORE_RESUME = "before_resume",
    AFTER_RESUME = "after_resume",
    BEFORE_STOP = "before_stop",
    AFTER_STOP = "after_stop"
}
--[[
    LifecycleManager class
    LifecycleManager 类
]]
local LifecycleManager = {}
LifecycleManager.__index = LifecycleManager
_M.LifecycleManager = LifecycleManager
--[[
    Create new lifecycle manager
    创建新的生命周期管理器

    @param app table Application instance / 应用程序实例
    @return table LifecycleManager instance / LifecycleManager 实例
]]
function LifecycleManager.new(app)
    local manager = {
        app = app,
        state = _M.LifecycleState.CREATED,
        handlers = {},
        hooks = {},
        start_time = nil,
        init_duration = 0,
        run_duration = 0
    }

    setmetatable(manager, LifecycleManager)
    return manager
end
--[[
    Register event handler
    注册事件处理器

    @param event string Event name / 事件名称
    @param handler function Handler function / 处理函数
]]
function LifecycleManager:on(event, handler)
    if not self.hooks[event] then
        self.hooks[event] = {}
    end
    table.insert(self.hooks[event], handler)
end
--[[
    Emit event
    触发事件

    @param event string Event name / 事件名称
    @param ... any Event arguments / 事件参数
]]
function LifecycleManager:emit(event, ...)
    local handlers = self.hooks[event] or {}
    for _, handler in ipairs(handlers) do
        local ok, err = pcall(handler, self.app, ...)
        if not ok then
            -- Log error but continue / 记录错误但继续执行
            print("Lifecycle hook error in " .. event .. ": " .. err)
        end
    end
end
--[[
    Initialize application
    初始化应用程序

    @return boolean Success / 是否成功
    @return string|nil Error message / 错误消息
]]
function LifecycleManager:init()
    if self.state ~= _M.LifecycleState.CREATED and
       self.state ~= _M.LifecycleState.STOPPED then
        return false, "Cannot initialize from state: " .. self.state
    end

    self.state = _M.LifecycleState.INITIALIZING
    self:emit(_M.Events.BEFORE_INIT)

    local start = os.clock()

    -- Call app init method / 调用应用初始化方法
    if self.app.init then
        local ok, err = pcall(self.app.init, self.app)
        if not ok then
            self.state = _M.LifecycleState.CREATED
            return false, "Init failed: " .. err
        end
    end

    self.init_duration = os.clock() - start
    self.state = _M.LifecycleState.INITIALIZED
    self:emit(_M.Events.AFTER_INIT)

    return true
end
--[[
    Run application
    运行应用程序
]]
function LifecycleManager:run()
    if self.state ~= _M.LifecycleState.INITIALIZED and
       self.state ~= _M.LifecycleState.PAUSED then
        return false, "Cannot run from state: " .. self.state
    end

    self.state = _M.LifecycleState.RUNNING
    self.start_time = os.clock()
    self:emit(_M.Events.BEFORE_RUN)

    -- Call app run method / 调用应用运行方法
    if self.app.run then
        local ok, err = pcall(self.app.run, self.app)
        if not ok then
            self:emit(_M.Events.BEFORE_STOP)
            self.state = _M.LifecycleState.STOPPED
            self:emit(_M.Events.AFTER_STOP)
            return false, "Run failed: " .. err
        end
    end

    self.run_duration = os.clock() - self.start_time
    self:emit(_M.Events.AFTER_RUN)

    return true
end
--[[
    Pause application
    暂停应用程序
]]
function LifecycleManager:pause()
    if self.state ~= _M.LifecycleState.RUNNING then
        return false, "Cannot pause from state: " .. self.state
    end

    self:emit(_M.Events.BEFORE_PAUSE)

    if self.app.pause then
        local ok, err = pcall(self.app.pause, self.app)
        if not ok then
            return false, "Pause failed: " .. err
        end
    end

    self.state = _M.LifecycleState.PAUSED
    self:emit(_M.Events.AFTER_PAUSE)

    return true
end
--[[
    Resume application
    恢复应用程序
]]
function LifecycleManager:resume()
    if self.state ~= _M.LifecycleState.PAUSED then
        return false, "Cannot resume from state: " .. self.state
    end

    self:emit(_M.Events.BEFORE_RESUME)

    if self.app.resume then
        local ok, err = pcall(self.app.resume, self.app)
        if not ok then
            return false, "Resume failed: " .. err
        end
    end

    self.state = _M.LifecycleState.RUNNING
    self:emit(_M.Events.AFTER_RESUME)

    return true
end
--[[
    Stop application
    停止应用程序
]]
function LifecycleManager:stop()
    if self.state == _M.LifecycleState.STOPPING or
       self.state == _M.LifecycleState.STOPPED then
        return true
    end

    self.state = _M.LifecycleState.STOPPING
    self:emit(_M.Events.BEFORE_STOP)

    if self.app.shutdown then
        local ok, err = pcall(self.app.shutdown, self.app)
        if not ok then
            print("Shutdown warning: " .. err)
        end
    end

    self.state = _M.LifecycleState.STOPPED
    self:emit(_M.Events.AFTER_STOP)

    return true
end
--[[
    Get current state
    获取当前状态
]]
function LifecycleManager:get_state()
    return self.state
end
--[[
    Get lifecycle statistics
    获取生命周期统计信息
]]
function LifecycleManager:get_stats()
    return {
        state = self.state,
        start_time = self.start_time,
        init_duration = self.init_duration,
        run_duration = self.run_duration,
        total_time = self.run_duration + self.init_duration
    }
end
--[[
    Create common lifecycle hooks
    创建常用的生命周期钩子

    @param app table Application / 应用程序
    @return table Lifecycle manager / 生命周期管理器
]]
function _M.setup_standard_hooks(app)
    local manager = LifecycleManager.new(app)

    -- Logging hooks / 日志钩子
    manager:on(_M.Events.BEFORE_INIT, function()
        print("Initializing application...")
    end)

    manager:on(_M.Events.AFTER_INIT, function()
        print("Application initialized")
    end)

    manager:on(_M.Events.BEFORE_RUN, function()
        print("Starting application...")
    end)

    manager:on(_M.Events.BEFORE_STOP, function()
        print("Shutting down application...")
    end)

    manager:on(_M.Events.AFTER_STOP, function()
        local stats = manager:get_stats()
        print(string.format("Application stopped (total time: %.2fs)", stats.total_time))
    end)

    return manager
end
-- Module export / 模块导出
_M._VERSION = "1.0.0"
return _M
