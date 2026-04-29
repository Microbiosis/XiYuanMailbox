---
--- 汐源邮箱 TUI 主入口
---

local xiyuan_tui = {}
local _M = xiyuan_tui

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TUI"
_M._DESCRIPTION = "汐源邮箱终端用户界面"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_event = require("xiyuan.xiyuan_event")
local xiyuan_log = require("xiyuan.xiyuan_log")

-- ============================================
-- 主 TUI 类
-- ============================================

local TUI = {}
TUI.__index = TUI

--- 创建 TUI 实例
function _M.create(options)
    options = options or {}

    local self = setmetatable({}, TUI)

    self.options = {
        title = options.title or "汐源邮箱",
        width = options.width or 120,
        height = options.height or 40,
        theme = options.theme or "dark",
        autosave = options.autosave or true,
        autosave_interval = options.autosave_interval or 300,
    }

    self._log = xiyuan_log.get_logger("tui")
    self._event = xiyuan_event

    self._screen = nil
    self._root_window = nil
    self._active_window = nil
    self._running = false
    self._paused = false

    return self
end

-- ============================================
-- 生命周期
-- ============================================

--- 初始化
function TUI:initialize()
    self._log:info("初始化 TUI...")

    -- 创建根窗口
    self._root_window = self:_create_root_window()

    -- 初始化完成事件
    self._event.emit("tui:ready", {tui = self})

    self._log:info("TUI 初始化完成")
    return true
end

--- 运行 TUI
function TUI:run()
    if self._running then
        return false
    end

    self._running = true
    self._log:info("启动 TUI 主循环...")

    -- 启动事件
    self._event.emit("tui:start", {tui = self})

    -- 主循环（使用原生 curses）
    self:_main_loop()

    return true
end

--- 停止 TUI
function TUI:stop()
    if not self._running then
        return false
    end

    self._log:info("停止 TUI...")
    self._running = false

    -- 停止事件
    self._event.emit("tui:stop", {tui = self})

    return true
end

--- 暂停 TUI
function TUI:pause()
    if self._paused then return end
    self._paused = true
    self._event.emit("tui:pause", {tui = self})
end

--- 恢复 TUI
function TUI:resume()
    if not self._paused then return end
    self._paused = false
    self._event.emit("tui:resume", {tui = self})
end

-- ============================================
-- 主循环
-- ============================================

function TUI:_main_loop()
    while self._running do
        if self._paused then
            -- 暂停时降低 CPU 占用
            self:_sleep(0.1)
        else
            -- 处理输入
            self:_handle_input()

            -- 渲染
            self:_render()

            -- 事件循环
            self._event.process()
        end
    end
end

function TUI:_handle_input()
    -- 使用 curses 获取输入
    local ch = self:_getch()

    if ch == -1 then
        return
    end

    local key = self:_parse_key(ch)

    -- 分发到活动窗口
    if self._active_window then
        local handled = self._active_window:handle_input(ch, key)
        if handled then
            self:_refresh()
            return
        end
    end

    -- 全局快捷键
    if key == "ctrl-c" or key == "ctrl-q" then
        self:stop()
    elseif key == "ctrl-z" or key == "ctrl-s" then
        self:_save_state()
    end
end

function TUI:_render()
    if self._root_window then
        self._root_window:render()
    end
    self:_refresh()
end

-- ============================================
-- 窗口管理
-- ============================================

function TUI:_create_root_window()
    local Window = require("tui.xiyuan_tui.window")
    local root = Window.create({
        title = self.options.title,
        x = 0,
        y = 0,
        width = self.options.width,
        height = self.options.height,
    })
    self._active_window = root
    return root
end

--- 获取根窗口
function TUI:get_root_window()
    return self._root_window
end

--- 获取活动窗口
function TUI:get_active_window()
    return self._active_window
end

--- 设置活动窗口
function TUI:set_active_window(window)
    if window then
        self._active_window = window
    end
end

--- 创建新窗口
function TUI:create_window(options)
    local Window = require("tui.xiyuan_tui.window")
    local window = Window.create(options)

    if self._root_window then
        self._root_window:add_child(window)
    end

    return window
end

--- 关闭窗口
function TUI:close_window(window)
    if not window then return end

    local parent = window:get_parent()
    if parent then
        parent:remove_child(window)
    end

    if self._active_window == window then
        self._active_window = self._root_window
    end
end

-- ============================================
-- 状态保存
-- ============================================

function TUI:_save_state()
    self._log:debug("保存 TUI 状态...")
    self._event.emit("tui:save", {tui = self})
end

function TUI:load_state(state)
    self._log:debug("加载 TUI 状态...")
    -- 子类实现
end

-- ============================================
-- 输入处理（原生 curses）
-- ============================================

function TUI:_getch()
    -- 优先使用原生 curses
    local ok, curses = pcall(require, "curses")
    if ok and curses then
        return curses.getch()
    end

    -- 回退到 LuaSocket 或 Lua 5.4 io
    local ok2, socket = pcall(require, "socket")
    if ok2 and socket then
        local stdio = socket.stdin()
        stdio:settimeout(0.01)
        local ch = stdin:receive(1)
        if ch then
            return string.byte(ch)
        end
        return -1
    end

    return -1
end

function TUI:_parse_key(ch)
    if ch == 27 then return "escape"
    elseif ch == 10 or ch == 13 then return "enter"
    elseif ch == 127 or ch == 8 then return "backspace"
    elseif ch == 9 then return "tab"
    elseif ch == 1 then return "ctrl-a"
    elseif ch == 2 then return "ctrl-b"
    elseif ch == 3 then return "ctrl-c"
    elseif ch == 4 then return "ctrl-d"
    elseif ch == 5 then return "ctrl-e"
    elseif ch == 6 then return "ctrl-f"
    elseif ch == 7 then return "ctrl-g"
    elseif ch == 8 then return "ctrl-h"
    elseif ch == 11 then return "ctrl-k"
    elseif ch == 12 then return "ctrl-l"
    elseif ch == 19 then return "ctrl-s"
    elseif ch == 20 then return "ctrl-t"
    elseif ch == 21 then return "ctrl-u"
    elseif ch == 22 then return "ctrl-v"
    elseif ch == 23 then return "ctrl-w"
    elseif ch == 24 then return "ctrl-x"
    elseif ch == 25 then return "ctrl-y"
    elseif ch == 26 then return "ctrl-z"
    elseif ch == 259 then return "up"
    elseif ch == 258 then return "down"
    elseif ch == 260 then return "left"
    elseif ch == 261 then return "right"
    elseif ch == 262 then return "home"
    elseif ch == 263 then return "delete"
    elseif ch == 264 then return "end"
    elseif ch == 265 then return "pageup"
    elseif ch == 266 then return "pagedown"
    elseif ch == 268 then return "insert"
    elseif ch == 269 then return "f1"
    elseif ch == 270 then return "f2"
    elseif ch == 271 then return "f3"
    elseif ch == 272 then return "f4"
    elseif ch == 273 then return "f5"
    elseif ch == 274 then return "f6"
    elseif ch == 275 then return "f7"
    elseif ch == 276 then return "f8"
    elseif ch == 277 then return "f9"
    elseif ch == 278 then return "f10"
    elseif ch == 279 then return "f11"
    elseif ch == 280 then return "f12"
    end

    -- 可打印字符
    if ch >= 32 and ch <= 126 then
        return string.char(ch)
    end

    return "unknown"
end

function TUI:_refresh()
    -- 刷新屏幕
    local ok, curses = pcall(require, "curses")
    if ok and curses then
        curses.refresh()
    end
end

function TUI:_sleep(seconds)
    local ok, socket = pcall(require, "socket")
    if ok and socket then
        socket.sleep(seconds)
    end
end

return _M
