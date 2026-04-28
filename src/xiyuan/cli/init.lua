--[[
    XiYuan Mail - TUI/CLI Core
    汐源邮箱 - 文本用户界面核心

    Provides a simple and elegant command-line interface
    提供简洁优雅的命令行界面

    Features:
    - ANSI color output
    - Interactive prompts
    - Table formatting
    - Progress indicators
    - Error handling
]]
local _M = {}

-- ============================================================================
-- ANSI Color Codes
-- ============================================================================
_M.colors = {
    reset = "\27[0m",
    bold = "\27[1m",
    dim = "\27[2m",
    italic = "\27[3m",
    underline = "\27[4m",

    -- Foreground colors
    black = "\27[30m",
    red = "\27[31m",
    green = "\27[32m",
    yellow = "\27[33m",
    blue = "\27[34m",
    magenta = "\27[35m",
    cyan = "\27[36m",
    white = "\27[37m",

    -- Bright foreground
    bright_black = "\27[90m",
    bright_red = "\27[91m",
    bright_green = "\27[92m",
    bright_yellow = "\27[93m",
    bright_blue = "\27[94m",
    bright_magenta = "\27[95m",
    bright_cyan = "\27[96m",
    bright_white = "\27[97m",

    -- Background colors
    bg_black = "\27[40m",
    bg_red = "\27[41m",
    bg_green = "\27[42m",
    bg_yellow = "\27[43m",
    bg_blue = "\27[44m",
    bg_magenta = "\27[45m",
    bg_cyan = "\27[46m",
    bg_white = "\27[47m",
}

-- Color shortcuts
_M.c = _M.colors

-- ============================================================================
-- Output Functions
-- ============================================================================

--- Print a success message
--- @param msg string Message
function _M.success(msg)
    print(_M.c.green .. "[OK] " .. _M.c.reset .. msg)
end

--- Print an error message
--- @param msg string Message
function _M.error(msg)
    print(_M.c.red .. "[ERROR] " .. _M.c.reset .. msg)
end

--- Print a warning message
--- @param msg string Message
function _M.warning(msg)
    print(_M.c.yellow .. "[WARN] " .. _M.c.reset .. msg)
end

--- Print an info message
--- @param msg string Message
function _M.info(msg)
    print(_M.c.cyan .. "[INFO] " .. _M.c.reset .. msg)
end

--- Print a step message
--- @param msg string Message
function _M.step(msg)
    print(_M.c.blue .. "[*] " .. _M.c.reset .. msg)
end

-- ============================================================================
-- Table Formatting
-- ============================================================================

--- Format a table as a simple table
--- @param data table Array of rows (each row is a table)
--- @param headers table|nil Optional headers
function _M.table(data, headers)
    if not data or #data == 0 then
        print(_M.c.dim .. "(empty)" .. _M.c.reset)
        return
    end

    -- Calculate column widths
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

    -- Print headers
    if headers then
        local parts = {}
        for i, h in ipairs(headers) do
            table.insert(parts, string.format("%-" .. widths[i] .. "s", h))
        end
        print(_M.c.bold .. table.concat(parts, "  ") .. _M.c.reset)
        -- Separator
        local sep = {}
        for i, w in ipairs(widths) do
            table.insert(sep, string.rep("-", w))
        end
        print(_M.c.dim .. table.concat(sep, "  ") .. _M.c.reset)
    end

    -- Print rows
    for _, row in ipairs(data) do
        local parts = {}
        for i, cell in ipairs(row) do
            table.insert(parts, string.format("%-" .. widths[i] .. "s", tostring(cell)))
        end
        print(table.concat(parts, "  "))
    end
end

-- ============================================================================
-- Separator Lines
-- ============================================================================

--- Print a horizontal line
--- @param char string|nil Character to use (default: -)
--- @param len number|nil Length (default: terminal width or 50)
function _M.sep(char, len)
    char = char or "-"
    len = len or 50
    print(_M.c.dim .. string.rep(char, len) .. _M.c.reset)
end

--- Print a double line
function _M.sep2()
    _M.sep("=", 50)
end

-- ============================================================================
-- Key-Value Display
-- ============================================================================

--- Print key-value pairs
--- @param items table Key-value pairs {key = value, ...}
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
-- Interactive Prompts
-- ============================================================================

--- Prompt for input
--- @param prompt string Prompt text
--- @param default string|nil Default value
--- @return string User input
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

--- Prompt for password (hidden input)
--- @param prompt string Prompt text
--- @return string Password
function _M.password(prompt)
    io.write(_M.c.cyan .. prompt .. _M.c.reset .. ": ")
    io.flush()

    -- Try to disable echo (Unix only)
    local mode = nil
    if os.execute("stty -echo 2>/dev/null") then
        mode = io.popen("stty -g", "r")
    end

    local line = io.read("*line")

    if mode then
        os.execute("stty echo")
    end

    print()  -- New line after hidden input
    return line or ""
end

--- Prompt for confirmation (y/n)
--- @param prompt string Prompt text
--- @param default boolean|nil Default value (true = yes, false = no, nil = no default)
--- @return boolean User's choice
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

    return line == "y" or line == "yes" or line == "是"
end

--- Prompt for selection from a list
--- @param prompt string Prompt text
--- @param items table Array of items
--- @param default number|nil Default index
--- @return number Selected index
--- @return string Selected item
function _M.select(prompt, items, default)
    print(_M.c.bold .. prompt .. _M.c.reset)
    print("")

    for i, item in ipairs(items) do
        local marker = _M.c.cyan .. tostring(i)" .. _M.c.reset
        if i == default then
            marker = _M.c.green .. tostring(i) .. "*" .. _M.c.reset
        end
        print(string.format("  %s  %s", marker, item))
    end

    print("")

    local choice = _M.input("Enter number", default and tostring(default))
    local idx = tonumber(choice) or (default or 1)
    idx = math.max(1, math.min(#items, idx))

    return idx, items[idx]
end

-- ============================================================================
-- Spinner / Progress
-- ============================================================================

local spinner_frames = {"|", "/", "-", "\\"}
local spinner_idx = 0
local spinner_running = false

--- Start a spinner
--- @param msg string Initial message
function _M.spinner_start(msg)
    spinner_running = true
    spinner_idx = 0
    io.write(_M.c.cyan .. msg .. " " .. _M.c.reset)
    io.flush()
end

--- Update spinner frame
function _M.spinner_update()
    if not spinner_running then return end
    spinner_idx = (spinner_idx % #spinner_frames) + 1
    io.write("\b" .. spinner_frames[spinner_idx])
    io.flush()
end

--- Stop spinner with success
--- @param msg string Completion message
function _M.spinner_done(msg)
    if not spinner_running then return end
    spinner_running = false
    io.write("\b")
    _M.success(msg)
end

--- Stop spinner with error
--- @param msg string Error message
function _M.spinner_fail(msg)
    if not spinner_running then return end
    spinner_running = false
    io.write("\b")
    _M.error(msg)
end

-- ============================================================================
-- Bar Chart
-- ============================================================================

--- Print a simple bar chart
--- @param data table Array of {label, value, max} or just {label, value}
--- @param max_width number|nil Maximum bar width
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
-- Exit Functions
-- ============================================================================

--- Exit with success
--- @param code number|nil Exit code (default: 0)
function _M.exit(code)
    os.exit(code or 0)
end

--- Exit with error
--- @param msg string|nil Error message
--- @param code number|nil Exit code (default: 1)
function _M.exit_error(msg, code)
    if msg then
        _M.error(msg)
    end
    os.exit(code or 1)
end

-- ============================================================================
-- Utility
-- ============================================================================

--- Clear terminal screen
function _M.clear()
    io.write("\27[2J\27[H")
    io.flush()
end

--- Get terminal size
--- @return number width
--- @return number height
function _M.term_size()
    local w = tonumber(os.getenv("COLUMNS")) or 80
    local h = tonumber(os.getenv("LINES")) or 24
    return w, h
end

--- Truncate string with ellipsis
--- @param str string String to truncate
--- @param max_len number Maximum length
--- @return string Truncated string
function _M.truncate(str, max_len)
    str = tostring(str)
    if #str <= max_len then
        return str
    end
    return str:sub(1, max_len - 3) .. "..."
end

return _M
