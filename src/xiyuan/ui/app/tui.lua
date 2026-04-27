--[[
    TUI Module
    终端用户界面模块

    Provides terminal-based user interface
    提供基于终端的用户界面

    Lua 5.5 Features Used:
    - table.create() - 高效表创建
]]
local _M = {}
-- Screen buffer / 屏幕缓冲区
local Buffer = {}
_M.Buffer = Buffer
Buffer.__index = Buffer
--[[
    Create new screen buffer
    创建新的屏幕缓冲区

    @param width number Screen width / 屏幕宽度
    @param height number Screen height / 屏幕高度
    @return table Buffer instance / 缓冲区实例
]]
function _M.new_buffer(width, height)
    local buffer = {
        width = width or 80,
        height = height or 24,
        cells = {},
        cursor_x = 1,
        cursor_y = 1
    }

    -- Initialize cells / 初始化单元格
    for y = 1, height do
        buffer.cells[y] = {}
        for x = 1, width do
            buffer.cells[y][x] = {
                char = " ",
                fg = "white",
                bg = "black",
                bold = false,
                underline = false
            }
        end
    end

    setmetatable(buffer, Buffer)
    return buffer
end
--[[
    Clear buffer
    清除缓冲区
]]
function Buffer:clear()
    for y = 1, self.height do
        for x = 1, self.width do
            self.cells[y][x] = {
                char = " ",
                fg = "white",
                bg = "black",
                bold = false,
                underline = false
            }
        end
    end
end
--[[
    Set character at position
    在位置设置字符

    @param x number X coordinate / X 坐标
    @param y number Y coordinate / Y 坐标
    @param char string Character / 字符
    @param style table Style options / 样式选项
]]
function Buffer:set_char(x, y, char, style)
    style = style or {}
    if x >= 1 and x <= self.width and y >= 1 and y <= self.height then
        self.cells[y][x] = {
            char = char,
            fg = style.fg or "white",
            bg = style.bg or "black",
            bold = style.bold or false,
            underline = style.underline or false
        }
    end
end
--[[
    Write text at position
    在位置写入文本

    @param x number X coordinate / X 坐标
    @param y number Y coordinate / Y 坐标
    @param text string Text to write / 要写入的文本
    @param style table Style options / 样式选项
]]
function Buffer:write(x, y, text, style)
    for i = 1, #text do
        self:set_char(x + i - 1, y, text:sub(i, i), style)
    end
end
--[[
    Draw box at position
    在位置绘制框

    @param x number X coordinate / X 坐标
    @param y number Y coordinate / Y 坐标
    @param width number Box width / 框宽度
    @param height number Box height / 框高度
    @param style table Style options / 样式选项
]]
function Buffer:draw_box(x, y, width, height, style)
    style = style or {}

    -- Corners / 角落
    self:set_char(x, y, "+", style)
    self:set_char(x + width - 1, y, "+", style)
    self:set_char(x, y + height - 1, "+", style)
    self:set_char(x + width - 1, y + height - 1, "+", style)

    -- Top and bottom / 上下边
    for i = 2, width - 1 do
        self:set_char(x + i - 1, y, "-", style)
        self:set_char(x + i - 1, y + height - 1, "-", style)
    end

    -- Left and right / 左右边
    for i = 2, height - 1 do
        self:set_char(x, y + i - 1, "|", style)
        self:set_char(x + width - 1, y + i - 1, "|", style)
    end
end
--[[
    Render buffer to terminal
    将缓冲区渲染到终端

    @return string Rendered content / 渲染后的内容
]]
function Buffer:render()
    local output = {}

    for y = 1, self.height do
        local line = {}
        for x = 1, self.width do
            table.insert(line, self.cells[y][x].char)
        end
        table.insert(output, table.concat(line))
    end

    return table.concat(output, "\n")
end
--[[
    Initialize TUI
    初始化 TUI

    @param width number Screen width / 屏幕宽度
    @param height number Screen height / 屏幕高度
    @return table Buffer, Renderer / 缓冲区、渲染器
]]
function _M.init(width, height)
    local buffer = _M.new_buffer(width, height)
    local renderer = _M.create_renderer()
    return buffer, renderer
end
--[[
    Create renderer
    创建渲染器
]]
function _M.create_renderer()
    local renderer = {
        colors = {
            black = "30",
            red = "31",
            green = "32",
            yellow = "33",
            blue = "34",
            magenta = "35",
            cyan = "36",
            white = "37",
            default = "39"
        },
        bg_colors = {
            black = "40",
            red = "41",
            green = "42",
            yellow = "43",
            blue = "44",
            magenta = "45",
            cyan = "46",
            white = "47",
            default = "49"
        }
    }

    -- ANSI color codes / ANSI 颜色码
    function renderer.color(fg, bg, bold)
        local codes = {}
        if bold then table.insert(codes, "1") end
        table.insert(codes, renderer.colors[fg] or renderer.colors.default)
        if bg then table.insert(codes, renderer.bg_colors[bg] or renderer.bg_colors.default) end
        return "\027[" .. table.concat(codes, ";") .. "m"
    end

    function renderer.reset()
        return "\027[0m"
    end

    function renderer.clear()
        return "\027[2J\027[H"
    end

    function renderer.hide_cursor()
        return "\027[?25l"
    end

    function renderer.show_cursor()
        return "\027[?25h"
    end

    function renderer.move_cursor(x, y)
        return string.format("\027[%d;%dH", y, x)
    end

    return renderer
end
--[[
    Get terminal size
    获取终端大小
]]
function _M.get_terminal_size()
    local t = io.popen("stty size 2>/dev/null")
    if t then
        local output = t:read("*a")
        t:close()
        local height, width = output:match("(%d+)%s+(%d+)")
        if height and width then
            return tonumber(width), tonumber(height)
        end
    end
    return 80, 24  -- Default / 默认
end
--[[
    Enable raw mode for input
    启用原始输入模式
]]
function _M.enable_raw_mode()
    os.execute("stty raw -echo 2>/dev/null")
end
--[[
    Disable raw mode
    禁用原始输入模式
]]
function _M.disable_raw_mode()
    os.execute("stty -raw echo 2>/dev/null")
end
-- Module export / 模块导出
_M._VERSION = "1.0.0"
_M.Buffer = Buffer
return _M
