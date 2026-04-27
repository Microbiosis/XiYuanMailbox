--[[
    Platform Abstraction Layer - Terminal Module
    平台抽象层 - 终端模块

    提供统一的跨平台终端操作 API

    @module xiyuan.platform.terminal
    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.platform

    Features:
    - 终端尺寸获取
    - 原始模式设置
    - TTY 检测
    - 环境变量操作
    - 光标控制
    - 颜色支持检测

    Usage:
    ```lua
    local terminal = require("xiyuan.platform.terminal")

    local size = terminal.get_size()
    print("终端尺寸:", size.width, size.height)

    if terminal.is_tty() then
        terminal.hide_cursor()
        -- ... 操作
        terminal.show_cursor()
    end
    ```
]]
local _M = {}
-- 引入平台模块
local platform = require("xiyuan.platform")
--============================================================================
-- 常量定义
--============================================================================
-- ANSI 转义码
local ANSI = {
    -- 移动光标
    MOVE_HOME = "\027[1G",
    MOVE_UP = "\027[%dA",
    MOVE_DOWN = "\027[%dB",
    MOVE_RIGHT = "\027[%dC",
    MOVE_LEFT = "\027[%dD",
    MOVE_TO = "\027[%d;%dH",

    -- 清除
    CLEAR_SCREEN = "\027[2J",
    CLEAR_LINE = "\027[2K",
    CLEAR_EOL = "\027[0K",

    -- 光标
    HIDE_CURSOR = "\027[?25l",
    SHOW_CURSOR = "\027[?25h",

    -- 颜色
    RESET = "\027[0m",
    BOLD = "\027[1m",
    DIM = "\027[2m",
    ITALIC = "\027[3m",
    UNDERLINE = "\027[4m",

    -- 前景色
    FG_BLACK = "\027[30m",
    FG_RED = "\027[31m",
    FG_GREEN = "\027[32m",
    FG_YELLOW = "\027[33m",
    FG_BLUE = "\027[34m",
    FG_MAGENTA = "\027[35m",
    FG_CYAN = "\027[36m",
    FG_WHITE = "\027[37m",
    FG_DEFAULT = "\027[39m",

    -- 背景色
    BG_BLACK = "\027[40m",
    BG_RED = "\027[41m",
    BG_GREEN = "\027[42m",
    BG_YELLOW = "\027[43m",
    BG_BLUE = "\027[44m",
    BG_MAGENTA = "\027[45m",
    BG_CYAN = "\027[46m",
    BG_WHITE = "\027[47m",
    BG_DEFAULT = "\027[49m",
}
--============================================================================
-- 终端检测
--============================================================================
--- 检测是否为 TTY
---@return boolean
local function check_tty()
    -- 检查标准输出是否为终端
    if not io.stdout then
        return false
    end

    -- Windows 检查
    if platform.is_windows() then
        -- Windows 下检查是否连接到 ConPTY/MSYS/Cygwin
        local env_msystem = os.getenv("MSYSTEM")
        local env_term = os.getenv("TERM")
        if env_msystem or (env_term and env_term ~= "") then
            return true
        end
        -- 尝试使用 Windows API 检测
        local ok = pcall(require, "ffi")
        if ok then
            local _ = pcall(require, "ffi.C")
            if _ then
                -- 简化的检测逻辑
                return true
            end
        end
        return false
    end

    -- Unix-like 检查
    local term = os.getenv("TERM")
    if term and term ~= "" and term ~= "dumb" then
        return true
    end

    -- 检查 isatty
    local handle = io.popen("test -t 1 && echo yes || echo no")
    if handle then
        local result = handle:read("*a"):match("%S+")
        handle:close()
        return result == "yes"
    end

    return false
end
-- 缓存 TTY 检测结果
local _is_tty = nil
--============================================================================
-- 公共 API - 终端检测
--============================================================================
--- 检查是否为 TTY 终端
---@return boolean
function _M.is_tty()
    if _is_tty == nil then
        _is_tty = check_tty()
    end
    return _is_tty
end
--- 获取终端类型
---@return string 终端类型: "xterm", "vt100", "dumb", "windows", "unknown"
function _M.get_type()
    if platform.is_windows() then
        if _M.is_tty() then
            return "windows"
        end
        return "dumb"
    end

    local term = os.getenv("TERM") or "unknown"

    -- 标准化终端类型
    if term:find("xterm") then
        return "xterm"
    elseif term:find("vt100") or term:find("vt220") then
        return "vt100"
    elseif term:find("linux") then
        return "linux"
    elseif term:find("screen") then
        return "screen"
    elseif term == "dumb" then
        return "dumb"
    end

    return term
end
--- 检查是否支持颜色
---@return boolean
function _M.has_colors()
    if not _M.is_tty() then
        return false
    end

    -- Windows 10+ 支持 ANSI
    if platform.is_windows() then
        local cmd = "reg query HKCU\\Console\\%SystemRoot%_System32_cmd.exe /v VirtualTerminalLevel 2>nul"
        local ok, result = pcall(io.popen, cmd)
        if ok and result and result:find("0x1") then
            return true
        end
        -- 检查 WT 或其他现代终端
        local term_program = os.getenv("TERM_PROGRAM")
        if term_program and (term_program:find("WindowsTerminal") or term_program:find("vscode")) then
            return true
        end
        return false
    end

    -- Unix-like 检查 TERM
    local term = os.getenv("TERM") or ""
    if term == "dumb" or term == "" then
        return false
    end

    -- 检查 256 色支持
    local colorterm = os.getenv("COLORTERM")
    if colorterm then
        return true
    end

    -- 检查 TERM 是否包含颜色支持
    if term:find("color") or term:find("256") then
        return true
    end

    return true  -- 大多数现代终端都支持
end
--- 检查颜色级别
---@return number 0=无, 8=基本, 256=256色, 16777216=真彩色
function _M.color_level()
    if not _M.has_colors() then
        return 0
    end

    -- Windows Terminal / VSCode 支持真彩色
    if platform.is_windows() then
        local term_program = os.getenv("TERM_PROGRAM")
        if term_program and (term_program:find("WindowsTerminal") or term_program:find("vscode")) then
            return 16777216
        end
        return 256
    end

    local term = os.getenv("TERM") or ""
    if term:find("truecolor") or term:find("24bit") then
        return 16777216
    elseif term:find("256") then
        return 256
    end

    return 8
end
--============================================================================
-- 公共 API - 终端尺寸
--============================================================================
--- 获取终端尺寸
---@return {width: number, height: number}
function _M.get_size()
    if platform.is_windows() then
        -- Windows 实现
        local ok = pcall(require, "ffi")
        if ok then
            local _ = pcall(require, "winapi")
            if _ then
                local _, console = pcall(require, "winapi.console")
                if _ then
                    local screen_buffer = console.get_console_screen_buffer_info()
                    if screen_buffer then
                        return {
                            width = screen_buffer.srWindow.Right - screen_buffer.srWindow.Left + 1,
                            height = screen_buffer.srWindow.Bottom - screen_buffer.srWindow.Top + 1
                        }
                    end
                end
            end
        end
        -- Fallback: 使用 stty (通过 io.popen)
        local handle = io.popen("tput cols 2>/dev/null && tput lines 2>/dev/null")
        if handle then
            local cols = tonumber(handle:read("*l"))
            local lines = tonumber(handle:read("*l"))
            handle:close()
            if cols and lines and cols > 0 and lines > 0 then
                return {width = cols, height = lines}
            end
        end
        return {width = 80, height = 24}
    else
        -- Unix-like 实现
        local handle = io.popen("stty size 2>/dev/null")
        if handle then
            local output = handle:read("*a")
            handle:close()
            local height, width = output:match("(%d+)%s+(%d+)")
            if height and width then
                return {
                    width = tonumber(width) or 80,
                    height = tonumber(height) or 24
                }
            end
        end

        -- Fallback: 使用 TIOCGWINSZ (通过 LuaJIT FFI 或外部命令)
        handle = io.popen("tput cols 2>/dev/null && tput lines 2>/dev/null")
        if handle then
            local cols = tonumber(handle:read("*l"))
            local lines = tonumber(handle:read("*l"))
            handle:close()
            if cols and lines then
                return {width = cols, height = lines}
            end
        end

        return {width = 80, height = 24}
    end
end
--- 获取终端宽度
---@return number
function _M.get_width()
    return _M.get_size().width
end
--- 获取终端高度
---@return number
function _M.get_height()
    return _M.get_size().height
end
--============================================================================
-- 公共 API - 环境变量
--============================================================================
--- 获取环境变量
---@param name string 变量名
---@return string|nil 值
function _M.get_env(name)
    return os.getenv(name)
end
--- 设置环境变量
---@param name string 变量名
---@param value string|nil 值 (nil 表示删除)
---@return boolean 是否成功
function _M.set_env(name, value)
    if platform.is_windows() then
        if value then
            return os.execute('setx ' .. name .. ' "' .. value .. '" > nul 2>&1') == 0
        else
            return os.execute('reg delete HKCU\\Environment /v ' .. name .. ' > nul 2>&1') == 0
        end
    else
        if value then
            return os.execute('export ' .. name .. '="' .. value .. '"') == 0
        else
            return os.execute('unset ' .. name) == 0
        end
    end
end
--- 获取 HOME 目录
---@return string|nil
function _M.get_home()
    return os.getenv("HOME") or os.getenv("USERPROFILE")
end
--- 获取临时目录
---@return string
function _M.get_temp()
    if platform.is_windows() then
        return os.getenv("TEMP") or os.getenv("TMP") or "C:\\Temp"
    else
        return os.getenv("TMPDIR") or "/tmp"
    end
end
--============================================================================
-- 公共 API - 光标控制
--============================================================================
--- 移动光标到指定位置
---@param x number 列 (1 开始)
---@param y number 行 (1 开始)
function _M.move_cursor(x, y)
    if _M.is_tty() then
        io.write(string.format("\027[%d;%dH", y, x))
        io.flush()
    end
end
--- 移动光标向上
---@param n number 行数 (默认 1)
function _M.move_up(n)
    n = n or 1
    if _M.is_tty() and n > 0 then
        io.write(string.format("\027[%dA", n))
        io.flush()
    end
end
--- 移动光标向下
---@param n number 行数 (默认 1)
function _M.move_down(n)
    n = n or 1
    if _M.is_tty() and n > 0 then
        io.write(string.format("\027[%dB", n))
        io.flush()
    end
end
--- 移动光标向左
---@param n number 列数 (默认 1)
function _M.move_left(n)
    n = n or 1
    if _M.is_tty() and n > 0 then
        io.write(string.format("\027[%dD", n))
        io.flush()
    end
end
--- 移动光标向右
---@param n number 列数 (默认 1)
function _M.move_right(n)
    n = n or 1
    if _M.is_tty() and n > 0 then
        io.write(string.format("\027[%dC", n))
        io.flush()
    end
end
--- 隐藏光标
function _M.hide_cursor()
    if _M.is_tty() then
        io.write(ANSI.HIDE_CURSOR)
        io.flush()
    end
end
--- 显示光标
function _M.show_cursor()
    if _M.is_tty() then
        io.write(ANSI.SHOW_CURSOR)
        io.flush()
    end
end
--- 保存光标位置
function _M.save_cursor()
    if _M.is_tty() then
        io.write("\027[s")
        io.flush()
    end
end
--- 恢复光标位置
function _M.restore_cursor()
    if _M.is_tty() then
        io.write("\027[u")
        io.flush()
    end
end
--============================================================================
-- 公共 API - 清除
--============================================================================
--- 清屏
function _M.clear()
    if _M.is_tty() then
        io.write(ANSI.CLEAR_SCREEN)
        io.write(ANSI.MOVE_HOME)
        io.flush()
    end
end
--- 清除当前行
function _M.clear_line()
    if _M.is_tty() then
        io.write(ANSI.CLEAR_LINE)
        io.flush()
    end
end
--- 清除到行尾
function _M.clear_eol()
    if _M.is_tty() then
        io.write(ANSI.CLEAR_EOL)
        io.flush()
    end
end
--============================================================================
-- 公共 API - 原始模式
--============================================================================
--- 保存终端属性
---@return string|nil 保存的数据 (用于恢复)
function _M.save_state()
    if platform.is_windows() then
        -- Windows 下暂不支持
        return nil
    else
        local handle = io.popen("stty -g 2>/dev/null")
        if handle then
            local state = handle:read("*l")
            handle:close()
            return state
        end
        return nil
    end
end
--- 恢复终端属性
---@param state string 保存的状态
---@return boolean 是否成功
function _M.restore_state(state)
    if not state then
        return false
    end

    if platform.is_windows() then
        return false
    else
        return os.execute("stty '" .. state .. "'") == 0
    end
end
--- 设置原始模式
---@return string|nil 保存的状态 (用于恢复)
function _M.set_raw()
    if platform.is_windows() then
        -- Windows 下暂不支持
        return nil
    else
        os.execute("stty raw -echo 2>/dev/null")
        return _M.save_state()
    end
end
--- 恢复cooked模式
---@param state string 保存的状态
function _M.set_cooked(state)
    if state then
        _M.restore_state(state)
        -- luacheck: ignore 542
    elseif platform.is_windows() then
        -- Windows 下暂不支持，仍保持原始状态
    else
        os.execute("stty cooked 2>/dev/null")
    end
end
--============================================================================
-- 公共 API - 颜色输出
--============================================================================
--- 获取颜色输出句柄
---@param fg string|nil 前景色
---@param bg string|nil 背景色
---@param style string|nil 样式 (bold, dim, italic, underline)
---@return string ANSI 转义序列
function _M.color(fg, bg, style)
    local codes = {}

    if style then
        if style == "bold" then
            table.insert(codes, ANSI.BOLD)
        elseif style == "dim" then
            table.insert(codes, ANSI.DIM)
        elseif style == "italic" then
            table.insert(codes, ANSI.ITALIC)
        elseif style == "underline" then
            table.insert(codes, ANSI.UNDERLINE)
        end
    end

    if fg then
        local fg_map = {
            black = ANSI.FG_BLACK,
            red = ANSI.FG_RED,
            green = ANSI.FG_GREEN,
            yellow = ANSI.FG_YELLOW,
            blue = ANSI.FG_BLUE,
            magenta = ANSI.FG_MAGENTA,
            cyan = ANSI.FG_CYAN,
            white = ANSI.FG_WHITE,
            default = ANSI.FG_DEFAULT,
        }
        if fg_map[fg] then
            table.insert(codes, fg_map[fg])
        end
    end

    if bg then
        local bg_map = {
            black = ANSI.BG_BLACK,
            red = ANSI.BG_RED,
            green = ANSI.BG_GREEN,
            yellow = ANSI.BG_YELLOW,
            blue = ANSI.BG_BLUE,
            magenta = ANSI.BG_MAGENTA,
            cyan = ANSI.BG_CYAN,
            white = ANSI.BG_WHITE,
            default = ANSI.BG_DEFAULT,
        }
        if bg_map[bg] then
            table.insert(codes, bg_map[bg])
        end
    end

    return table.concat(codes)
end
--- 重置颜色
---@return string
function _M.reset_color()
    return ANSI.RESET
end
--- 带颜色打印
---@param text string 文本
---@param fg string|nil 前景色
---@param bg string|nil 背景色
---@param style string|nil 样式
function _M.cprint(text, fg, bg, style)
    if _M.has_colors() then
        io.write(_M.color(fg, bg, style) .. text .. ANSI.RESET)
    else
        io.write(text)
    end
    io.flush()
end
--============================================================================
-- 公共 API - 其他
--============================================================================
--- 蜂鸣
function _M.beep()
    if _M.is_tty() then
        io.write("\007")
        io.flush()
    end
end
--- 滚动屏幕一行
function _M.scroll_up()
    if _M.is_tty() then
        io.write("\027[S")
        io.flush()
    end
end
--- 获取 ANSI 常量
---@return table
function _M.ansi()
    return ANSI
end
--============================================================================
-- 模块导出
--============================================================================
return _M
