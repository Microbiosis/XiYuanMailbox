--[[
    GUI Window Manager / GUI 窗口管理器
    Multi-window management with layering and focus control
    多窗口管理，支持层级和焦点控制

    Author: Microbiosis (明微)
    Version: 2.0.0  -- Refactored for simplicity
]]
local _M = {}
-- 引入基础模块 / Import core modules
local Event = require("xiyuan.ui.core.event")
--============================================
-- 窗口层级 / Window Levels
--============================================
_M.WindowLevel = {
    DESKTOP = 0,
    NORMAL = 100,
    FLOAT = 200,
    DIALOG = 300,
    POPUP = 400,
    TOOLTIP = 500,
    NOTIFICATION = 550,
}
_M.WindowState = {
    NORMAL = "normal",
    MINIMIZED = "minimized",
    MAXIMIZED = "maximized",
    FULLSCREEN = "fullscreen",
}
--============================================
-- 内部状态 / Internal State
--============================================
local windows = {}           -- windowId -> window
local windowOrder = {}       -- Z轴顺序
local windowByLevel = {}     -- level -> {windowIds}
local focusedWindow = nil
local activeWindow = nil
local mainWindow = nil
local screenW = 80
local screenH = 24
local messageQueue = {}
--============================================
-- 工具函数 / Utilities
--============================================
local function remove(arr, val)
    for i, v in ipairs(arr) do
        if v == val then table.remove(arr, i); return true end
    end
    return false
end
local function tbl_count(t)
    local count = 0
    for _ in pairs(t) do count = count + 1 end
    return count
end
local function tbl_keys(t)
    local keys = {}
    for k in pairs(t) do
        table.insert(keys, k)
    end
    return keys
end
local function ensureLevel(level)
    if not windowByLevel[level] then
        windowByLevel[level] = {}
    end
end
local function shouldCloseOnEscape(win)
    return win and win.level >= _M.WindowLevel.DIALOG and win.flags.closable
end
--============================================
-- 窗口管理器创建 / Window Manager Factory
--============================================
function _M.new()
    local manager = {
        windows = windows,
        order = windowOrder,
    }
    setmetatable(manager, { __index = _M.WindowManager })
    Event.enable_events(manager)
    manager:_bindGlobalEvents()
    return manager
end
_M.WindowManager = setmetatable({}, { __index = {}})
--============================================
-- 全局事件绑定 / Global Event Binding
--============================================
function _M.WindowManager:_bindGlobalEvents()
    Event.on(self, Event.EventType.CLICK, function(event)
        local target = self:getWindowAtPosition(event.pos.x, event.pos.y)
        if target and target ~= activeWindow then
            self:setActiveWindow(target.id)
        end
    end)

    Event.on(self, Event.EventType.KEY_PRESS, function(event)
        if (event.key == "escape" or event.key == "esc") and shouldCloseOnEscape(activeWindow) then
            self:closeWindow(activeWindow.id)
        end
    end)
end
--============================================
-- 窗口注册管理 / Window Registration
--============================================
--- 注册窗口 / Register window
function _M.register(window)
    if not window then return nil end

    local windowId = window.id or ("window_" .. #windows + 1)
    window.id = windowId
    window.level = window.level or _M.WindowLevel.NORMAL

    windows[windowId] = window
    ensureLevel(window.level)
    table.insert(windowByLevel[window.level], windowId)
    table.insert(windowOrder, windowId)

    if not mainWindow then
        mainWindow = windowId
        window.isMain = true
    end

    _M._bindWindowEvents(window)

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_registered", {
        windowId = windowId,
        window = window,
    })

    return windowId
end
--- 注销窗口 / Unregister window
function _M.unregister(windowId)
    local window = windows[windowId]
    if not window then return false end
    if windowId == mainWindow then return false end

    if focusedWindow == windowId then focusedWindow = nil end
    if activeWindow == windowId then
        activeWindow = _M._findTopmostWindow()
    end

    remove(windowOrder, windowId)
    if windowByLevel[window.level] then
        remove(windowByLevel[window.level], windowId)
    end

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_unregistered", {
        windowId = windowId,
    })

    windows[windowId] = nil
    return true
end
--- 获取窗口 / Get window
function _M.getWindow(windowId) return windows[windowId] end
--- 获取所有窗口 / Get all windows
function _M.getAllWindows()
    local result = {}
    for _, id in ipairs(windowOrder) do
        result[#result + 1] = windows[id]
    end
    return result
end
--- 获取窗口数量 / Get window count
function _M.getWindowCount() return tbl_count(windows) end
--============================================
-- 窗口层级管理 / Window Level Management
--============================================
--- 设置窗口层级 / Set window level
function _M.setWindowLevel(windowId, level)
    local window = windows[windowId]
    if not window then return false end

    local oldLevel = window.level

    if windowByLevel[oldLevel] then
        remove(windowByLevel[oldLevel], windowId)
    end

    window.level = level
    ensureLevel(level)
    table.insert(windowByLevel[level], windowId)
    _M._reorderZAxis()

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_level_changed", {
        windowId = windowId,
        oldLevel = oldLevel,
        newLevel = level,
    })

    return true
end
--- 获取窗口层级 / Get window level
function _M.getWindowLevel(windowId)
    local window = windows[windowId]
    return window and window.level
end
--- 置顶窗口 / Bring to front
function _M.bringToFront(windowId)
    local window = windows[windowId]
    if not window then return end

    remove(windowOrder, windowId)
    table.insert(windowOrder, windowId)

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_zorder_changed", {
        windowId = windowId,
        order = "front",
    })
end
--- 置底窗口 / Send to back
function _M.sendToBack(windowId)
    local window = windows[windowId]
    if not window then return end

    remove(windowOrder, windowId)
    local idx = (windowId == mainWindow) and 1 or 2
    table.insert(windowOrder, idx, windowId)

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_zorder_changed", {
        windowId = windowId,
        order = "back",
    })
end
--============================================
-- 焦点管理 / Focus Management
--============================================
--- 设置焦点窗口 / Set focused window
function _M.setFocusedWindow(windowId)
    if windowId and not windows[windowId] then return false end

    local old = focusedWindow
    focusedWindow = windowId

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_focus_changed", {
        oldWindowId = old,
        newWindowId = windowId,
    })

    return true
end
--- 获取焦点窗口 / Get focused window
function _M.getFocusedWindow()
    return focusedWindow and windows[focusedWindow] or nil
end
--- 获取焦点窗口ID / Get focused window ID
function _M.getFocusedWindowId() return focusedWindow end
--============================================
-- 活动窗口管理 / Active Window Management
--============================================
local function activateWindowInternal(windowId)
    local window = windows[windowId]
    if not window or not window.flags.visible then return end

    _M.bringToFront(windowId)
    _M.setFocusedWindow(windowId)

    if window.state == _M.WindowState.MINIMIZED then
        _M.restoreWindow(windowId)
    end
end
--- 设置活动窗口 / Set active window
function _M.setActiveWindow(windowId)
    if windowId and not windows[windowId] then return false end

    local old = activeWindow
    activeWindow = windowId

    if windowId then
        activateWindowInternal(windowId)
    end

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_active_changed", {
        oldWindowId = old,
        newWindowId = windowId,
    })

    return true
end
--- 获取活动窗口 / Get active window
function _M.getActiveWindow()
    return activeWindow and windows[activeWindow] or nil
end
--- 获取活动窗口ID / Get active window ID
function _M.getActiveWindowId() return activeWindow end
--============================================
-- 窗口状态管理 / Window State Management
--============================================
--- 最小化窗口 / Minimize window
function _M.minimizeWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    window.state = _M.WindowState.MINIMIZED
    window.prevState = window.state

    if activeWindow == windowId then
        activeWindow = _M._findTopmostVisibleWindow()
    end

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_minimized", {
        windowId = windowId,
    })

    return true
end
--- 最大化窗口 / Maximize window
function _M.maximizeWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    window.prevState = window.state
    window.state = _M.WindowState.MAXIMIZED

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_maximized", {
        windowId = windowId,
    })

    return true
end
--- 恢复窗口 / Restore window
function _M.restoreWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    if window.prevState == _M.WindowState.MINIMIZED then
        window.state = _M.WindowState.NORMAL
    else
        window.state = window.prevState or _M.WindowState.NORMAL
    end

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_restored", {
        windowId = windowId,
    })

    return true
end
--- 关闭窗口 / Close window
function _M.closeWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    -- 触发关闭前事件
    Event.emit(_M, Event.EventType.CUSTOM .. "_window_before_close", {
        windowId = windowId,
        window = window,
    })

    _M.unregister(windowId)

    -- 触发关闭后事件
    Event.emit(_M, Event.EventType.CUSTOM .. "_window_closed", {
        windowId = windowId,
    })

    return true
end
--- 显示窗口 / Show window
function _M.showWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    window.flags.visible = true
    _M.setActiveWindow(windowId)

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_shown", {
        windowId = windowId,
    })

    return true
end
--- 隐藏窗口 / Hide window
function _M.hideWindow(windowId)
    local window = windows[windowId]
    if not window then return false end

    window.flags.visible = false

    if activeWindow == windowId then
        activeWindow = _M._findTopmostVisibleWindow()
    end

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_hidden", {
        windowId = windowId,
    })

    return true
end
--- 设置窗口标题 / Set window title
function _M.setWindowTitle(windowId, title)
    local window = windows[windowId]
    if not window then return false end

    window.title = title

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_title_changed", {
        windowId = windowId,
        title = title,
    })

    return true
end
--============================================
-- 查找辅助函数 / Find Helpers
--============================================
--- 在位置查找窗口 / Find window at position
function _M.getWindowAtPosition(x, y)
    -- 从顶层到底层查找
    for i = #windowOrder, 1, -1 do
        local windowId = windowOrder[i]
        local window = windows[windowId]

        if window and window.flags.visible then
            if x >= window.x and x < window.x + (window.width or 0) and
               y >= window.y and y < window.y + (window.height or 0) then
                return window
            end
        end
    end
    return nil
end
--- 查找最顶层窗口 / Find topmost window
function _M._findTopmostWindow()
    for i = #windowOrder, 1, -1 do
        local windowId = windowOrder[i]
        local window = windows[windowId]
        if window and window.flags.visible then
            return windowId
        end
    end
    return mainWindow
end
--- 查找最顶层可见窗口 / Find topmost visible window
function _M._findTopmostVisibleWindow()
    return _M._findTopmostWindow()
end
--- 重新排序Z轴 / Reorder Z-axis
function _M._reorderZAxis()
    windowOrder = {}
    local levels = tbl_keys(windowByLevel)
    table.sort(levels)

    for _, level in ipairs(levels) do
        local ids = windowByLevel[level]
        if ids then
            for _, id in ipairs(ids) do
                if windows[id] then
                    windowOrder[#windowOrder + 1] = id
                end
            end
        end
    end
end
--============================================
-- 窗口事件绑定 / Window Event Binding
--============================================
function _M._bindWindowEvents(window)
    if window.onClose then
        Event.on(_M, Event.EventType.CUSTOM .. "_window_before_close", function(e)
            if e.windowId == window.id then
                pcall(window.onClose, window)
            end
        end)
    end
end
--============================================
-- 批量操作 / Batch Operations
--============================================
--- 关闭所有窗口 / Close all windows
function _M.closeAllWindows()
    for id in pairs(windows) do
        if id ~= mainWindow then
            _M.closeWindow(id)
        end
    end
end
--- 隐藏所有窗口 / Hide all windows
function _M.hideAllWindows()
    for id in pairs(windows) do
        _M.hideWindow(id)
    end
end
--- 显示所有窗口 / Show all windows
function _M.showAllWindows()
    for id in pairs(windows) do
        _M.showWindow(id)
    end
end
--- 最小化所有窗口 / Minimize all windows
function _M.minimizeAllWindows()
    for id in pairs(windows) do
        if windows[id].state ~= _M.WindowState.MINIMIZED then
            _M.minimizeWindow(id)
        end
    end
end
--- 最大化所有窗口 / Maximize all windows
function _M.maximizeAllWindows()
    for id in pairs(windows) do
        if windows[id].state == _M.WindowState.NORMAL then
            _M.maximizeWindow(id)
        end
    end
end
--- 恢复所有窗口 / Restore all windows
function _M.restoreAllWindows()
    for id in pairs(windows) do
        if windows[id].state ~= _M.WindowState.NORMAL then
            _M.restoreWindow(id)
        end
    end
end
--============================================
-- 窗口间通信 / Inter-Window Communication
--============================================
--- 发送消息 / Send message
function _M.sendMessage(fromId, toId, message)
    if not windows[fromId] or not windows[toId] then
        return false, "Window not found"
    end

    table.insert(messageQueue, {
        from = fromId,
        to = toId,
        message = message,
        timestamp = os.time(),
    })

    Event.emit(_M, Event.EventType.CUSTOM .. "_window_message", {
        from = fromId,
        to = toId,
        message = message,
    })

    return true
end
--- 获取消息 / Get messages for window
function _M.getMessages(windowId)
    local result = {}
    local remaining = {}

    for _, msg in ipairs(messageQueue) do
        if msg.to == windowId then
            result[#result + 1] = msg
        else
            remaining[#remaining + 1] = msg
        end
    end

    messageQueue = remaining
    return result
end
--- 清空消息 / Clear messages for window
function _M.clearMessages(windowId)
    local remaining = {}
    for _, msg in ipairs(messageQueue) do
        if msg.to ~= windowId then
            remaining[#remaining + 1] = msg
        end
    end
    messageQueue = remaining
end
--============================================
-- 屏幕管理 / Screen Management
--============================================
--- 设置屏幕大小 / Set screen size
function _M.setScreenSize(width, height)
    screenW = width
    screenH = height

    Event.emit(_M, Event.EventType.CUSTOM .. "_screen_size_changed", {
        width = width,
        height = height,
    })
end
--- 获取屏幕大小 / Get screen size
function _M.getScreenSize()
    return {width = screenW, height = screenH}
end
--============================================
-- 查询接口 / Query Interfaces
--============================================
--- 获取窗口统计 / Get window statistics
function _M.getStats()
    local stats = {
        total = tbl_count(windows),
        byLevel = {},
        byState = {},
        visible = 0,
    }

    for _, window in pairs(windows) do
        stats.byLevel[window.level] = (stats.byLevel[window.level] or 0) + 1
        stats.byState[window.state] = (stats.byState[window.state] or 0) + 1
        if window.flags.visible then stats.visible = stats.visible + 1 end
    end

    stats.focused = focusedWindow
    stats.active = activeWindow
    stats.main = mainWindow

    return stats
end
--- 获取窗口层级列表 / Get windows by level
function _M.getWindowsByLevel(level)
    return windowByLevel[level] or {}
end
--- 检查窗口是否存在 / Check if window exists
function _M.windowExists(windowId)
    return windows[windowId] ~= nil
end
return _M
