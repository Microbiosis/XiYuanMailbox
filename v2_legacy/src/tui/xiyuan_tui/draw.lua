--[[
  xiyuan_tui.draw - TUI 绘图函数

  提供终端绘图原语：线条、方框、文本等
]]

local M = {}

-- 绘图缓存
local cache = {}
local dirty = true

-- 字符常量
M.CHARS = {
    -- 方框绘制字符 (ASCII 模式)
    BOX_ASCII = {
        horizontal = "-",
        vertical = "|",
        top_left = "+",
        top_right = "+",
        bottom_left = "+",
        bottom_right = "+",
        cross = "+",
        tee_up = "+",
        tee_down = "+",
        tee_left = "+",
        tee_right = "+",
    },

    -- 方框绘制字符 (Unicode 模式)
    BOX_UNICODE = {
        horizontal = "─",
        vertical = "│",
        top_left = "┌",
        top_right = "┐",
        bottom_left = "└",
        bottom_right = "┘",
        cross = "┼",
        tee_up = "┴",
        tee_down = "┬",
        tee_left = "┤",
        tee_right = "├",
    },

    -- 方框绘制字符 (粗线 Unicode 模式)
    BOX_BOLD = {
        horizontal = "━",
        vertical = "┃",
        top_left = "┏",
        top_right = "┓",
        bottom_left = "┗",
        bottom_right = "┛",
        cross = "╋",
        tee_up = "┻",
        tee_down = "┳",
        tee_left = "┫",
        tee_right = "┣",
    },

    -- 其他常用字符
    space = " ",
    bullet = "•",
    arrow_right = "→",
    arrow_left = "←",
    arrow_up = "↑",
    arrow_down = "↓",
    check = "✓",
    cross = "✗",
    ellipsis = "…",
    line = "─",
    dot = "·",
}

-- 当前使用的字符集
M.current_box = M.BOX_ASCII

-- 设置字符集
function M.set_box_style(style)
    if style == "unicode" then
        M.current_box = M.BOX_UNICODE
    elseif style == "bold" then
        M.current_box = M.BOX_BOLD
    else
        M.current_box = M.BOX_ASCII
    end
end

-- 自动检测字符集
function M.detect_box_style()
    local encoding = os.getenv("LANG") or ""

    if encoding:find("UTF-8") or encoding:find("utf8") then
        M.current_box = M.BOX_UNICODE
    else
        M.current_box = M.BOX_ASCII
    end
end

-- 绘制水平线
function M.hline(x, y, width, char)
    char = char or M.current_box.horizontal
    local line = string.rep(char, width)

    io.write(string.format("\027[%d;%dH%s", y, x, line))
end

-- 绘制垂直线
function M.vline(x, y, height, char)
    char = char or M.current_box.vertical

    for i = 0, height - 1 do
        io.write(string.format("\027[%d;%dH%s", y + i, x, char))
    end
end

-- 绘制方框
function M.box(x, y, width, height, style)
    style = style or M.current_box
    local hl = style.horizontal
    local vl = style.vertical
    local tl = style.top_left
    local tr = style.top_right
    local bl = style.bottom_left
    local br = style.bottom_right

    -- 顶部
    io.write(string.format("\027[%d;%dH%s", y, x, tl))
    if width > 2 then
        io.write(string.rep(hl, width - 2))
    end
    io.write(tr)

    -- 底部
    io.write(string.format("\027[%d;%dH%s", y + height - 1, x, bl))
    if width > 2 then
        io.write(string.rep(hl, width - 2))
    end
    io.write(br)

    -- 左右边框
    for i = 1, height - 2 do
        io.write(string.format("\027[%d;%dH%s", y + i, x, vl))
        io.write(string.format("\027[%d;%dH%s", y + i, x + width - 1, vl))
    end
end

-- 绘制圆角方框
function M.rounded_box(x, y, width, height)
    local chars = M.CHARS

    -- 四个角 (使用特殊字符)
    local corners = {
        {"┌", "┐"},
        {"└", "┘"},
    }

    -- 顶部
    io.write(string.format("\027[%d;%dH┌", y, x))
    io.write(string.rep("─", width - 2))
    io.write("┐")

    -- 底部
    io.write(string.format("\027[%d;%dH└", y + height - 1, x))
    io.write(string.rep("─", width - 2))
    io.write("┘")

    -- 左右边框
    for i = 1, height - 2 do
        io.write(string.format("\027[%d;%dH│", y + i, x))
        io.write(string.format("\027[%d;%dH│", y + i, x + width - 1))
    end
end

-- 绘制双线方框
function M.double_box(x, y, width, height)
    -- 顶部
    io.write(string.format("\027[%d;%dH╔", y, x))
    io.write(string.rep("═", width - 2))
    io.write("╗")

    -- 底部
    io.write(string.format("\027[%d;%dH╚", y + height - 1, x))
    io.write(string.rep("═", width - 2))
    io.write("╝")

    -- 左右边框
    for i = 1, height - 2 do
        io.write(string.format("\027[%d;%dH║", y + i, x))
        io.write(string.format("\027[%d;%dH║", y + i, x + width - 1))
    end
end

-- 绘制文本 (清除原有内容)
function M.text(x, y, text, width)
    width = width or #text

    -- 移动光标
    io.write(string.format("\027[%d;%dH", y, x))

    -- 写入文本
    io.write(text)

    -- 清除剩余空间
    if #text < width then
        io.write(string.rep(" ", width - #text))
    end
end

-- 绘制居中文本
function M.centered_text(y, text, width)
    width = width or 80
    local x = math.floor((width - #text) / 2) + 1
    M.text(x, y, text)
end

-- 绘制右对齐文本
function M.right_text(x, y, text, width)
    width = width or 80
    local text_x = x + width - #text
    if text_x < x then text_x = x end
    M.text(text_x, y, text)
end

-- 绘制进度条
function M.progress_bar(x, y, width, progress, style)
    style = style or {}

    local filled_char = style.filled or "█"
    local empty_char = style.empty or "░"
    local show_text = style.text ~= false

    local filled = math.floor(width * math.max(0, math.min(1, progress)))
    local empty = width - filled

    -- 移动光标
    io.write(string.format("\027[%d;%dH", y, x))

    -- 绘制进度
    io.write(string.rep(filled_char, filled))
    io.write(string.rep(empty_char, empty))

    -- 绘制百分比
    if show_text then
        local percent = string.format("%3d%%", math.floor(progress * 100))
        local text_x = x + math.floor((width - #percent) / 2)
        io.write(string.format("\027[%d;%dH%s", y, text_x, percent))
    end
end

-- 绘制标题栏
function M.title_bar(x, y, width, title, style)
    style = style or {}

    local fg = style.fg or "37"  -- 白色
    local bg = style.bg or "44"  -- 蓝色背景
    local align = style.align or "center"

    -- 设置颜色
    io.write(string.format("\027[%s;%sm", fg, bg))

    -- 清空区域
    io.write(string.format("\027[%d;%dH", y, x))
    io.write(string.rep(" ", width))

    -- 写入标题
    local title_x = x
    if align == "center" then
        title_x = x + math.floor((width - #title) / 2)
    elseif align == "right" then
        title_x = x + width - #title - 1
    end

    io.write(string.format("\027[%d;%dH%s", y, title_x, title))

    -- 重置颜色
    io.write("\027[0m")
end

-- 绘制阴影
function M.shadow(x, y, width, height)
    -- 底部阴影
    io.write(string.format("\027[%d;%dH", y + height, x + 1))
    io.write(string.rep("\2591", width))

    -- 右侧阴影
    for i = 1, height do
        io.write(string.format("\027[%d;%dH\2592", y + i, x + width))
    end
end

-- 标记区域为脏
function M.mark_dirty(x, y, width, height)
    table.insert(cache, {x = x, y = y, width = width, height = height})
    dirty = true
end

-- 检查是否脏
function M.is_dirty()
    return dirty
end

-- 清除脏标记
function M.clear_dirty()
    cache = {}
    dirty = false
end

-- 刷新绘制
function M.refresh()
    io.flush()
    dirty = false
end

return M
