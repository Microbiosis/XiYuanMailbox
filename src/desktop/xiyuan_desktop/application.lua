---
--- 汐源邮箱桌面应用 - 应用主类
---

local xiyuan_desktop_app = {}
local _M = xiyuan_desktop_app

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_desktop_window = require("desktop.xiyuan_desktop.window")
local xiyuan_desktop_theme = require("desktop.xiyuan_desktop.theme.theme")
local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 应用类
-- ============================================

local Application = {}
Application.__index = Application

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Application)

    -- 应用配置
    self.name = options.name or "汐源邮箱"
    self.version = options.version or "2.0.0"
    self.title = options.title or "汐源邮箱"
    self.icon = options.icon or nil

    -- 窗口
    self.windows = {}
    self.main_window = nil

    -- 主题
    self.theme_name = options.theme or "proton"
    self.theme = xiyuan_desktop_theme.get(self.theme_name)

    -- 状态
    self.running = false
    self.quitting = false

    -- 日志
    self._log = xiyuan_log.get_logger("desktop")

    -- 事件
    self._event = xiyuan_event

    return self
end

-- ============================================
-- 生命周期
-- ============================================

function Application:run()
    if self.running then
        return false
    end

    self._log:info("启动桌面应用: %s", self.name)

    -- 初始化
    self:_init()

    -- 创建主窗口
    if not self.main_window then
        self.main_window = self:_create_main_window()
    end

    -- 启动事件
    self._event.emit("app:start", {app = self})

    -- 主循环
    self:_main_loop()

    return true
end

function Application:quit()
    if self.quitting then return end

    self.quitting = true
    self._log:info("退出应用...")

    -- 关闭所有窗口
    for _, window in ipairs(self.windows) do
        window:close()
    end

    -- 退出事件
    self._event.emit("app:quit", {app = self})

    self.running = false
end

function Application:_init()
    -- 子类重写
    self._log:debug("初始化应用...")
end

function Application:_main_loop()
    self.running = true

    while self.running and not self.quitting do
        -- 处理事件
        self:_process_events()

        -- 更新
        self:_update()

        -- 渲染
        self:_render()

        -- 休眠
        self:_sleep(0.016)  -- ~60 FPS
    end
end

function Application:_process_events()
    -- 原生 GUI 事件处理
    -- 子类实现或使用后端绑定
end

function Application:_update()
    -- 更新窗口
    for _, window in ipairs(self.windows) do
        if window.visible then
            window:update()
        end
    end

    -- 事件处理
    self._event.process()
end

function Application:_render()
    -- 渲染窗口
    for _, window in ipairs(self.windows) do
        if window.visible then
            window:render()
        end
    end
end

function Application:_sleep(seconds)
    -- 跨平台休眠实现
    local ok, socket = pcall(require, "socket")
    if ok and socket then
        socket.sleep(seconds)
    end
end

-- ============================================
-- 窗口管理
-- ============================================

function Application:_create_main_window()
    local window = xiyuan_desktop_window.create({
        title = self.title,
        width = 1200,
        height = 800,
        resizable = true,
        centered = true,
    })

    self:add_window(window)
    return window
end

function Application:add_window(window)
    if window then
        table.insert(self.windows, window)
        window.app = self
        self._event.emit("window:add", {window = window, app = self})
    end
end

function Application:remove_window(window)
    for i, w in ipairs(self.windows) do
        if w == window then
            table.remove(self.windows, i)
            window.app = nil
            self._event.emit("window:remove", {window = window, app = self})
            return true
        end
    end
    return false
end

function Application:get_window(id)
    for _, w in ipairs(self.windows) do
        if w.id == id then
            return w
        end
    end
    return nil
end

function Application:get_main_window()
    return self.main_window
end

function Application:get_active_window()
    for i = #self.windows, 1, -1 do
        local w = self.windows[i]
        if w.visible and w:focused() then
            return w
        end
    end
    return self.main_window
end

-- ============================================
-- 主题
-- ============================================

function Application:set_theme(name)
    self.theme_name = name
    self.theme = xiyuan_desktop_theme.get(name)

    -- 更新所有窗口
    for _, window in ipairs(self.windows) do
        window:set_theme(self.theme)
    end

    self._event.emit("app:theme_change", {app = self, theme = name})
end

function Application:get_theme()
    return self.theme
end

-- ============================================
-- 静态方法
-- ============================================

-- 当前应用实例（全局）
local _current_app = nil

function _M.get_current_app()
    return _current_app
end

function _M.set_current_app(app)
    _current_app = app
end

return _M
