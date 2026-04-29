--[[
    XiYuan Mail - CLI/TUI Core Module
    汐源邮箱 - 命令行/终端界面核心模块

    Provides a simple and elegant command-line interface.
    提供简洁优雅的命令行界面。

    Features:
    - ANSI color output / ANSI 彩色输出
    - Interactive prompts / 交互式提示
    - Table formatting / 表格格式化
    - Progress indicators / 进度指示器
    - Error handling / 错误处理

    Usage:
        local cli = require("xiyuan.cli")
        cli.success("Operation completed")
        cli.error("Something went wrong")
        cli.table(data, {"Name", "Value"})

    Author: Microbiosis
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- ANSI Color Codes / ANSI 颜色代码
-- ============================================================================
_M.colors = {
    -- Text styles / 文本样式
    reset = "\27[0m",            -- Reset / 重置
    bold = "\27[1m",             -- Bold / 粗体
    dim = "\27[2m",              -- Dim / 暗淡
    italic = "\27[3m",           -- Italic / 斜体
    underline = "\27[4m",        -- Underline / 下划线

    -- Foreground colors / 前景色
    black = "\27[30m",           -- Black / 黑色
    red = "\27[31m",             -- Red / 红色
    green = "\27[32m",           -- Green / 绿色
    yellow = "\27[33m",           -- Yellow / 黄色
    blue = "\27[34m",            -- Blue / 蓝色
    magenta = "\27[35m",         -- Magenta / 品红
    cyan = "\27[36m",            -- Cyan / 青色
    white = "\27[37m",           -- White / 白色

    -- Bright foreground / 亮色前景
    bright_black = "\27[90m",    -- Bright black / 亮黑
    bright_red = "\27[91m",      -- Bright red / 亮红
    bright_green = "\27[92m",    -- Bright green / 亮绿
    bright_yellow = "\27[93m",   -- Bright yellow / 亮黄
    bright_blue = "\27[94m",     -- Bright blue / 亮蓝
    bright_magenta = "\27[95m",  -- Bright magenta / 亮品红
    bright_cyan = "\27[96m",     -- Bright cyan / 亮青
    bright_white = "\27[97m",    -- Bright white / 亮白

    -- Background colors / 背景色
    bg_black = "\27[40m",        -- Black background / 黑色背景
    bg_red = "\27[41m",          -- Red background / 红色背景
    bg_green = "\27[42m",        -- Green background / 绿色背景
    bg_yellow = "\27[43m",       -- Yellow background / 黄色背景
    bg_blue = "\27[44m",        -- Blue background / 蓝色背景
    bg_magenta = "\27[45m",      -- Magenta background / 品红背景
    bg_cyan = "\27[46m",        -- Cyan background / 青色背景
    bg_white = "\27[47m",        -- White background / 白色背景
}

-- Color shortcuts / 颜色简写
_M.c = _M.colors

-- ============================================================================
-- Output Functions / 输出函数
-- ============================================================================

--- Print success message / 打印成功消息
--- @param msg string Message / 消息
function _M.success(msg)
    local text = type(msg) == "table" and tostring(msg) or msg
    print(_M.c.green .. "[OK] " .. _M.c.reset .. text)
end

--- Print error message / 打印错误消息
--- @param msg string Message / 消息
function _M.error(msg)
    local text = type(msg) == "table" and tostring(msg) or msg
    print(_M.c.red .. "[ERROR] " .. _M.c.reset .. text)
end

--- Print warning message / 打印警告消息
--- @param msg string Message / 消息
function _M.warning(msg)
    local text = type(msg) == "table" and tostring(msg) or msg
    print(_M.c.yellow .. "[WARN] " .. _M.c.reset .. text)
end

--- Print info message / 打印信息消息
--- @param msg string Message / 消息
function _M.info(msg)
    local text = type(msg) == "table" and tostring(msg) or msg
    print(_M.c.cyan .. "[INFO] " .. _M.c.reset .. text)
end

--- Print step message / 打印步骤消息
--- @param msg string Message / 消息
function _M.step(msg)
    local text = type(msg) == "table" and tostring(msg) or msg
    print(_M.c.blue .. "[*] " .. _M.c.reset .. text)
end

-- ============================================================================
-- Table Formatting / 表格格式化
-- ============================================================================

--- Format and print a table / 格式化和打印表格
--- @param data table Array of rows / 行数组
--- @param headers table|nil Optional headers / 可选表头
function _M.table(data, headers)
    if not data or #data == 0 then
        print(_M.c.dim .. "(empty / 空)" .. _M.c.reset)
        return
    end

    -- Calculate column widths / 计算列宽
    local widths = {}
    if headers then
        for i, h in ipairs(headers) do
            widths[i] = #tostring(h)
        end
    end

    for _, row in ipairs(data) do
        for i, cell in ipairs(row) do
            local len = #tostring(cell)
            widths[i] = math.max(widths[i] or 0, len)
        end
    end

    -- Print headers / 打印表头
    if headers then
        local parts = {}
        for i, h in ipairs(headers) do
            table.insert(parts, string.format("%-" .. widths[i] .. "s", h))
        end
        print(_M.c.bold .. table.concat(parts, "  ") .. _M.c.reset)
        -- Separator / 分隔线
        local sep = {}
        for i, w in ipairs(widths) do
            table.insert(sep, string.rep("-", w))
        end
        print(_M.c.dim .. table.concat(sep, "  ") .. _M.c.reset)
    end

    -- Print rows / 打印行
    for _, row in ipairs(data) do
        local parts = {}
        for i, cell in ipairs(row) do
            table.insert(parts, string.format("%-" .. widths[i] .. "s", tostring(cell)))
        end
        print(table.concat(parts, "  "))
    end
end

-- ============================================================================
-- Separator Lines / 分隔线
-- ============================================================================

--- Print horizontal line / 打印水平线
--- @param char string Character to use (default: -) / 使用的字符（默认：-）
--- @param len number Length (default: 50) / 长度（默认：50）
function _M.sep(char, len)
    char = char or "-"
    len = len or 50
    print(_M.c.dim .. string.rep(char, len) .. _M.c.reset)
end

--- Print double line / 打印双线
function _M.sep2()
    _M.sep("=", 50)
end

-- ============================================================================
-- Key-Value Display / 键值显示
-- ============================================================================

--- Print key-value pairs / 打印键值对
--- @param items table Key-value pairs {key = value} / 键值对
function _M.kv(items)
    local max_key = 0
    for k in pairs(items) do
        max_key = math.max(max_key, #tostring(k))
    end

    for k, v in pairs(items) do
        local key = _M.c.bold .. tostring(k) .. _M.c.reset
        local dots = _M.c.dim .. string.rep(".", max_key - #tostring(k)) .. _M.c.reset
        print(string.format("  %s %s %s", key, dots, v))
    end
end

-- ============================================================================
-- Interactive Prompts / 交互式提示
-- ============================================================================

--- Prompt for input / 提示输入
--- @param prompt string Prompt text / 提示文本
--- @param default string|nil Default value / 默认值
--- @return string User input / 用户输入
function _M.input(prompt, default)
    io.write(_M.c.cyan .. prompt .. _M.c.reset)
    if default then
        io.write(_M.c.dim .. " [" .. default .. "]" .. _M.c.reset)
    end
    io.write(": ")
    io.flush()

    local line = io.read("*line")
    if not line or line == "" then
        return default or ""
    end
    return line
end

--- Prompt for password (hidden input) / 密码提示（隐藏输入）
--- @param prompt string Prompt text / 提示文本
--- @return string Password / 密码
function _M.password(prompt)
    io.write(_M.c.cyan .. prompt .. _M.c.reset .. ": ")
    io.flush()

    -- Try to disable echo (Unix only) / 尝试禁用回显（仅 Unix）
    local mode = nil
    if os.execute("stty -echo 2>/dev/null") then
        mode = io.popen("stty -g", "r")
    end

    local line = io.read("*line")

    if mode then
        os.execute("stty echo")
    end

    print()  -- New line after hidden input / 隐藏输入后换行
    return line or ""
end

--- Prompt for confirmation (y/n) / 确认提示
--- @param prompt string Prompt text / 提示文本
--- @param default boolean|nil Default value (true=yes, false=no) / 默认值
--- @return boolean User's choice / 用户选择
function _M.confirm(prompt, default)
    local suffix = ""
    if default == true then
        suffix = _M.c.green .. " [Y/n]" .. _M.c.reset
    elseif default == false then
        suffix = _M.c.yellow .. " [y/N]" .. _M.c.reset
    else
        suffix = _M.c.cyan .. " [y/n]" .. _M.c.reset
    end

    io.write(_M.c.bold .. prompt .. _M.c.reset .. suffix .. ": ")
    io.flush()

    local line = io.read("*line")
    line = (line or ""):lower()

    if line == "" then
        return default == true
    end

    return line == "y" or line == "yes"
end

--- Prompt for selection from list / 从列表中选择提示
--- @param prompt string Prompt text / 提示文本
--- @param items table Array of items / 项目数组
--- @param default number|nil Default index / 默认索引
--- @return number Selected index / 选择的索引
--- @return string Selected item / 选择的项目
function _M.select(prompt, items, default)
    print(_M.c.bold .. prompt .. _M.c.reset)
    print("")

    for i, item in ipairs(items) do
        local marker = _M.c.cyan .. tostring(i) .. ". " .. _M.c.reset
        if i == default then
            marker = _M.c.green .. tostring(i) .. "* " .. _M.c.reset
        end
        print(string.format("  %s %s", marker, item))
    end

    print("")

    local choice = _M.input("Enter number / 输入编号", default and tostring(default))
    local idx = tonumber(choice) or (default or 1)
    idx = math.max(1, math.min(#items, idx))

    return idx, items[idx]
end

-- ============================================================================
-- Spinner / Progress / 旋转器 / 进度
-- ============================================================================

local spinner_frames = {"|", "/", "-", "\\"}  -- Animation frames / 动画帧
local spinner_idx = 0                         -- Current frame / 当前帧
local spinner_running = false                  -- Running state / 运行状态

--- Start a spinner / 启动旋转器
--- @param msg string Initial message / 初始消息
function _M.spinner_start(msg)
    spinner_running = true
    spinner_idx = 0
    io.write(_M.c.cyan .. msg .. " " .. _M.c.reset)
    io.flush()
end

--- Update spinner frame / 更新旋转器帧
function _M.spinner_update()
    if not spinner_running then return end
    spinner_idx = (spinner_idx % #spinner_frames) + 1
    io.write("\b" .. spinner_frames[spinner_idx])
    io.flush()
end

--- Stop spinner with success / 成功停止旋转器
--- @param msg string Completion message / 完成消息
function _M.spinner_done(msg)
    if not spinner_running then return end
    spinner_running = false
    io.write("\b")
    _M.success(msg)
end

--- Stop spinner with error / 错误停止旋转器
--- @param msg string Error message / 错误消息
function _M.spinner_fail(msg)
    if not spinner_running then return end
    spinner_running = false
    io.write("\b")
    _M.error(msg)
end

-- ============================================================================
-- Bar Chart / 柱状图
-- ============================================================================

--- Print a simple bar chart / 打印简单柱状图
--- @param data table Array of {label, value} / {标签, 值} 数组
--- @param max_width number|nil Maximum bar width / 最大条形宽度
function _M.bar(data, max_width)
    max_width = max_width or 30
    local max_val = 0

    for _, item in ipairs(data) do
        max_val = math.max(max_val, item.value)
    end

    for _, item in ipairs(data) do
        local ratio = item.value / max_val
        local bar_len = math.floor(ratio * max_width)
        local bar = _M.c.green .. string.rep("|", bar_len) .. _M.c.reset
        local label = string.format("%-20s", item.label)
        local value = string.format("%d", item.value)
        print(string.format("  %s  %s  %s", label, bar, value))
    end
end

-- ============================================================================
-- Exit Functions / 退出函数
-- ============================================================================

--- Exit with success / 成功退出
--- @param code number|nil Exit code (default: 0) / 退出码（默认：0）
function _M.exit(code)
    os.exit(code or 0)
end

--- Exit with error / 错误退出
--- @param msg string|nil Error message / 错误消息
--- @param code number|nil Exit code (default: 1) / 退出码（默认：1）
function _M.exit_error(msg, code)
    if msg then
        _M.error(msg)
    end
    os.exit(code or 1)
end

-- ============================================================================
-- Utility / 工具函数
-- ============================================================================

--- Clear terminal screen / 清屏
function _M.clear()
    io.write("\27[2J\27[H")
    io.flush()
end

--- Get terminal size / 获取终端大小
--- @return number width / 宽度
--- @return number height / 高度
function _M.term_size()
    local w = tonumber(os.getenv("COLUMNS")) or 80
    local h = tonumber(os.getenv("LINES")) or 24
    return w, h
end

--- Truncate string with ellipsis / 截断字符串并添加省略号
--- @param str string String to truncate / 要截断的字符串
--- @param max_len number Maximum length / 最大长度
--- @return string Truncated string / 截断后的字符串
function _M.truncate(str, max_len)
    str = tostring(str)
    if #str <= max_len then
        return str
    end
    return str:sub(1, max_len - 3) .. "..."
end

-- ============================================================================
-- Module Initialization / 模块初始化
-- ============================================================================

--- Initialize CLI module / 初始化 CLI 模块
--- @param config table Configuration / 配置
--- @return table CLI module / CLI 模块
function _M.init(config)
    -- Store config for future use / 存储配置以备后用
    return _M
end

return _M
