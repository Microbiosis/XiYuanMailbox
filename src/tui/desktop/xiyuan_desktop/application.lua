--[[
  xiyuan_desktop/application.lua - Desktop 应用主类

  提供桌面应用的生命周期管理、窗口管理、事件分发
]]

local Application = {}
Application.__index = Application

-- 应用状态
local APP_STATE = {
    CREATED = "created",
    INITIALIZING = "initializing",
    RUNNING = "running",
    PAUSED = "paused",
    STOPPING = "stopping",
    STOPPED = "stopped",
}

-- 创建应用
function Application.new(config)
    local self = setmetatable({}, Application)

    -- 基本信息
    self.name = config.name or "Xiyuan Mailbox"
    self.version = config.version or "2.0.0"
    self.author = config.author or "Xiyuan Team"
    self.description = config.description or "汐源邮箱"

    -- 状态
    self.state = APP_STATE.CREATED
    self.windows = {}
    self.active_window = nil
    self.focused_widget = nil

    -- 资源
    self.theme = nil
    self.config = config.config or {}
    self.storage = nil
    self.event_bus = nil

    -- 生命周期回调
    self.on_init = config.on_init
    self.on_start = config.on_start
    self.on_pause = config.on_pause
    self.on_resume = config.on_resume
    self.on_stop = config.on_stop
    self.on_quit = config.on_quit

    -- 事件
    self.events = {}

    return self
end

-- 初始化
function Application:initialize()
    if self.state ~= APP_STATE.CREATED then
        return false, "应用已在初始化状态"
    end

    self.state = APP_STATE.INITIALIZING

    -- 初始化主题
    self:_init_theme()

    -- 初始化存储
    self:_init_storage()

    -- 初始化事件总线
    self:_init_event_bus()

    -- 初始化回调
    if self.on_init then
        local ok, err = self.on_init(self)
        if not ok then
            return false, err
        end
    end

    self.state = APP_STATE.CREATED
    return true
end

-- 初始化主题
function Application:_init_theme()
    local theme_name = self.config.theme or "proton"
    local Theme = require("xiyuan_desktop.theme")

    local theme_manager = Theme.create_manager({ theme = theme_name })
    self.theme = theme_manager:get_theme()
    self.theme_manager = theme_manager
end

-- 初始化存储
function Application:_init_storage()
    local Storage = require("xiyuan_desktop.storage")
    self.storage = Storage.new({
        data_dir = self.config.data_dir or "~/.xiyuan/data",
    })
end

-- 初始化事件总线
function Application:_init_event_bus()
    local EventBus = require("xiyuan_desktop.event_bus")
    self.event_bus = EventBus.new()
end

-- 启动应用
function Application:start()
    if self.state ~= APP_STATE.CREATED and self.state ~= APP_STATE.PAUSED then
        return false, "应用无法启动"
    end

    self.state = APP_STATE.RUNNING

    -- 启动回调
    if self.on_start then
        self:on_start(self)
    end

    -- 触发事件
    self:emit("application_started")

    return true
end

-- 暂停应用
function Application:pause()
    if self.state ~= APP_STATE.RUNNING then
        return false, "应用未运行"
    end

    self.state = APP_STATE.PAUSED

    if self.on_pause then
        self:on_pause(self)
    end

    self:emit("application_paused")
    return true
end

-- 恢复应用
function Application:resume()
    if self.state ~= APP_STATE.PAUSED then
        return false, "应用未暂停"
    end

    self.state = APP_STATE.RUNNING

    if self.on_resume then
        self:on_resume(self)
    end

    self:emit("application_resumed")
    return true
end

-- 停止应用
function Application:stop()
    if self.state == APP_STATE.STOPPING or self.state == APP_STATE.STOPPED then
        return false, "应用已停止"
    end

    self.state = APP_STATE.STOPPING

    -- 关闭所有窗口
    for _, window in ipairs(self.windows) do
        window:close()
    end

    if self.on_stop then
        self:on_stop(self)
    end

    self:emit("application_stopping")
    self.state = APP_STATE.STOPPED
    return true
end

-- 退出应用
function Application:quit(exit_code)
    self:stop()

    if self.on_quit then
        self:on_quit(self, exit_code or 0)
    end

    self:emit("application_quit", exit_code or 0)

    -- 实际退出
    os.exit(exit_code or 0)
end

-- 创建窗口
function Application:create_window(config)
    local Window = require("xiyuan_desktop.window")
    local window = Window.new(config)
    window.application = self

    table.insert(self.windows, window)

    -- 如果是第一个窗口，设为活跃窗口
    if not self.active_window and #self.windows == 1 then
        self.active_window = window
    end

    self:emit("window_created", window)

    return window
end

-- 关闭窗口
function Application:close_window(window)
    for i, w in ipairs(self.windows) do
        if w == window then
            window:close()
            table.remove(self.windows, i)

            -- 如果关闭的是活跃窗口，切换到下一个
            if self.active_window == window then
                self.active_window = self.windows[1]
                if self.active_window then
                    self.active_window:focus()
                end
            end

            self:emit("window_closed", window)
            return true
        end
    end
    return false
end

-- 获取窗口
function Application:get_window(id)
    for _, window in ipairs(self.windows) do
        if window.id == id then
            return window
        end
    end
    return nil
end

-- 获取所有窗口
function Application:get_windows()
    return self.windows
end

-- 获取活跃窗口
function Application:get_active_window()
    return self.active_window
end

-- 设置活跃窗口
function Application:set_active_window(window)
    if self.active_window then
        self.active_window:blur()
    end

    self.active_window = window

    if window then
        window:focus()
    end

    self:emit("active_window_changed", window)
end

-- 切换窗口
function Application:switch_window(direction)
    if #self.windows <= 1 then
        return
    end

    local current_index = 1
    for i, window in ipairs(self.windows) do
        if window == self.active_window then
            current_index = i
            break
        end
    end

    local next_index
    if direction == "next" then
        next_index = current_index % #self.windows + 1
    else
        next_index = (current_index - 2 + #self.windows) % #self.windows + 1
    end

    self:set_active_window(self.windows[next_index])
end

-- 设置焦点组件
function Application:set_focused_widget(widget)
    local old = self.focused_widget
    self.focused_widget = widget

    if old and old ~= widget then
        old:on_blur()
    end

    if widget then
        widget:on_focus()
    end

    self:emit("focus_changed", widget, old)
end

-- 获取焦点组件
function Application:get_focused_widget()
    return self.focused_widget
end

-- 事件：注册
function Application:on(event, callback)
    if not self.events[event] then
        self.events[event] = {}
    end
    table.insert(self.events[event], callback)
end

-- 事件：触发
function Application:emit(event, ...)
    if self.events[event] then
        for _, callback in ipairs(self.events[event]) do
            callback(self, ...)
        end
    end
end

-- 事件：注销
function Application:off(event, callback)
    if self.events[event] then
        for i, cb in ipairs(self.events[event]) do
            if cb == callback then
                table.remove(self.events[event], i)
                return true
            end
        end
    end
    return false
end

-- 获取状态
function Application:get_state()
    return self.state
end

-- 获取应用信息
function Application:get_info()
    return {
        name = self.name,
        version = self.version,
        author = self.author,
        description = self.description,
        state = self.state,
        window_count = #self.windows,
        active_window = self.active_window and self.active_window.id or nil,
    }
end

-- 主事件循环
function Application:run()
    -- 确保已初始化
    if self.state == APP_STATE.CREATED then
        local ok, err = self:initialize()
        if not ok then
            return false, err
        end
    end

    -- 启动
    self:start()

    -- 主循环
    while self.state == APP_STATE.RUNNING do
        -- 处理事件
        self:_process_events()

        -- 更新窗口
        self:_update()

        -- 渲染
        self:_render()

        -- 休眠（减少 CPU 占用）
        os.execute("sleep 0.016")  -- ~60 FPS
    end

    return true
end

-- 处理事件
function Application:_process_events()
    -- 在 GUI 模式下，这里会处理系统事件
    -- TUI 模式下由 Input 模块处理
end

-- 更新
function Application:_update()
    for _, window in ipairs(self.windows) do
        window:update()
    end
end

-- 渲染
function Application:_render()
    for _, window in ipairs(self.windows) do
        window:render()
    end
end

Application.STATE = APP_STATE

return Application
