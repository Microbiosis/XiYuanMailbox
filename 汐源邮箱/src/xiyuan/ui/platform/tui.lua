--[[
    GUI Terminal UI Platform
    GUI 终端UI平台

    Terminal-based TUI implementation, supports ANSI colors and Unicode characters
    基于终端的TUI实现，支持ANSI颜色和Unicode字符
    Inspired by termfx's double-buffered rendering, LCUI's dirty rectangle optimization
    借鉴 termfx 的双缓冲渲染、LCUI 的脏矩形优化

    Lua 5.5 Upgrade:
    - 使用内置位运算操作符 (&, |, ~, <<, >>)
    - 使用 utf8 库处理 Unicode
    - 使用 table.create 高效创建表
    - 使用 goto 语句简化控制流
]]
local _M = {}
-- 引入核心模块
--============================================
-- 终端配置
--============================================
_M.terminal = {
    width = 80,
    height = 24,
    colors = 256,
}
--============================================
-- UTF-8 支持 (使用 Lua 5.5+ 内置库)
--============================================
-- utf8 库在 Lua 5.3+ 中内置，无需手动实现
--============================================
-- 中文字符宽度计算 (WCUCS宽度)
--============================================
--[[
    获取字符显示宽度
    中文、全角字符宽度为2，半角字符宽度为1
    @param char string 字符
    @return number 字符宽度
]]
function _M.charWidth(char)
    local byte = string.byte(char)

    -- ASCII 控制字符
    if byte < 32 then
        return 0
    end

    -- ASCII 可显示字符
    if byte < 128 then
        return 1
    end

    -- 使用 Lua 5.3+ utf8 库获取码点
    local codepoint = utf8.codepoint(char, 1, #char)

    -- CJK 统一汉字 (U+4E00 - U+9FFF)
    if codepoint >= 0x4E00 and codepoint <= 0x9FFF then
        return 2
    end

    -- CJK 标点 (U+3000 - U+303F)
    if codepoint >= 0x3000 and codepoint <= 0x303F then
        return 2
    end

    -- 全角 ASCII 变体 (U+FF00 - U+FFEF)
    if codepoint >= 0xFF00 and codepoint <= 0xFFEF then
        return 2
    end

    -- Emoji 等宽字符 (使用 utf8.len 判断)
    local char_len = #char
    if char_len >= 3 then
        return 2  -- 大多数 Emoji 宽度为2
    end

    -- 其他双字节 UTF-8
    if char_len >= 2 then
        return 2
    end

    return 1
end
--[[
    计算字符串显示宽度
    @param text string 文本
    @return number 显示宽度
]]
function _M.textWidth(text)
    if not text then return 0 end

    local width = 0

    -- 使用 Lua 5.3+ utf8 库遍历
    for _, codepoint in utf8.codes(text) do
        local char
        -- 获取对应字符
        if codepoint < 0x80 then
            char = string.char(codepoint)
        elseif codepoint < 0x800 then
            char = string.char(
                0xC0 | (codepoint >> 6),
                0x80 | (codepoint & 0x3F)
            )
        elseif codepoint < 0x10000 then
            char = string.char(
                0xE0 | (codepoint >> 12),
                0x80 | ((codepoint >> 6) & 0x3F),
                0x80 | (codepoint & 0x3F)
            )
        else
            char = string.char(
                0xF0 | (codepoint >> 18),
                0x80 | ((codepoint >> 12) & 0x3F),
                0x80 | ((codepoint >> 6) & 0x3F),
                0x80 | (codepoint & 0x3F)
            )
        end
        width = width + _M.charWidth(char)
    end

    return width
end
--[[
    截断文本到指定宽度
    @param text string 文本
    @param maxWidth number 最大宽度
    @param ellipsis string 省略符（可选）
    @return string 截断后的文本
]]
function _M.truncateText(text, maxWidth, ellipsis)
    if not text then return "" end
    if maxWidth <= 0 then return "" end

    ellipsis = ellipsis or "…"
    local ellipsisWidth = _M.textWidth(ellipsis)
    maxWidth = math.max(0, maxWidth - ellipsisWidth)

    local width = 0
    local result = {}
    local position = 1
    local text_len = #text

    while position <= text_len do
        -- 获取下一个 UTF-8 字符
        local byte = string.byte(text, position)
        local charLen = 1
        local char

        if byte < 0x80 then
            char = text:sub(position, position)
        elseif byte < 0xE0 then
            char = text:sub(position, position + 1)
            charLen = 2
        elseif byte < 0xF0 then
            char = text:sub(position, position + 2)
            charLen = 3
        else
            char = text:sub(position, position + 3)
            charLen = 4
        end

        local charW = _M.charWidth(char)

        if width + charW > maxWidth then
            break
        end

        table.insert(result, char)
        width = width + charW
        position = position + charLen
    end

    -- 如果文本被截断，添加省略号
    if _M.textWidth(text) > maxWidth + ellipsisWidth then
        table.insert(result, ellipsis)
    end

    return table.concat(result)
end
--[[
    居中文本
    @param text string 文本
    @param width number 总宽度
    @param fillChar string 填充字符（可选）
    @return string 居中后的文本
]]
function _M.centerText(text, width, fillChar)
    if not text then text = "" end
    fillChar = fillChar or " "

    local textWidth = _M.textWidth(text)
    if textWidth >= width then
        return text
    end

    local padding = width - textWidth
    local leftPad = padding // 2  -- 使用整数除法 //
    local rightPad = padding - leftPad

    return string.rep(fillChar, leftPad) .. text .. string.rep(fillChar, rightPad)
end
--[[
    左对齐文本
    @param text string 文本
    @param width number 总宽度
    @param fillChar string 填充字符（可选）
    @return string 左对齐后的文本
]]
function _M.alignLeft(text, width, fillChar)
    if not text then text = "" end
    fillChar = fillChar or " "

    local textWidth = _M.textWidth(text)
    if textWidth >= width then
        return text
    end

    return text .. string.rep(fillChar, width - textWidth)
end
--[[
    右对齐文本
    @param text string 文本
    @param width number 总宽度
    @param fillChar string 填充字符（可选）
    @return string 右对齐后的文本
]]
function _M.alignRight(text, width, fillChar)
    if not text then text = "" end
    fillChar = fillChar or " "

    local textWidth = _M.textWidth(text)
    if textWidth >= width then
        return text
    end

    return string.rep(fillChar, width - textWidth) .. text
end
--============================================
-- 颜色处理
--============================================
-- ANSI 颜色代码
local ANSI_COLORS = {
    black = 0, red = 1, green = 2, yellow = 3,
    blue = 4, magenta = 5, cyan = 6, white = 7,
    default = 9
}
local ANSI_BRIGHT = {
    black = 60, red = 61, green = 62, yellow = 63,
    blue = 64, magenta = 65, cyan = 66, white = 67
}
--[[
    获取 ANSI 颜色代码
    @param fg string 前景色
    @param bg string 背景色
    @param bright boolean 是否高亮
    @return string ANSI 转义序列
]]
function _M.color(fg, bg, bright)
    local code = {}

    if fg then
        local color_code = bright and ANSI_BRIGHT[fg] or (30 + ANSI_COLORS[fg])
        if color_code then
            table.insert(code, tostring(color_code))
        end
    end

    if bg then
        local color_code = bright and (ANSI_BRIGHT[bg] + 10) or (40 + ANSI_COLORS[bg])
        if color_code then
            table.insert(code, tostring(color_code))
        end
    end

    if #code > 0 then
        return "\27[" .. table.concat(code, ";") .. "m"
    end

    return ""
end
--[[
    重置 ANSI 属性
    @return string ANSI 转义序列
]]
function _M.reset()
    return "\27[0m"
end
--[[
    获取加粗文本
    @return string ANSI 转义序列
]]
function _M.bold()
    return "\27[1m"
end
--[[
    获取下划线文本
    @return string ANSI 转义序列
]]
function _M.underline()
    return "\27[4m"
end
--============================================
-- 屏幕缓冲
--============================================
-- 使用 table.create 高效创建
local screen_buffer = {}
local dirty_rects = {}
--[[
    初始化屏幕缓冲区
    @param width number 宽度
    @param height number 高度
]]
function _M.initScreen(width, height)
    _M.terminal.width = width or 80
    _M.terminal.height = height or 24

    screen_buffer = {}
    dirty_rects = {}

    for i = 1, _M.terminal.height do
        screen_buffer[i] = string.rep(" ", _M.terminal.width)
    end
end
--[[
    设置指定位置的字符
    @param x number X坐标
    @param y number Y坐标
    @param char string 字符
    @param color string 颜色
]]
function _M.setChar(x, y, char,_)
    if x < 1 or x > _M.terminal.width or y < 1 or y > _M.terminal.height then
        return
    end

    local line = screen_buffer[y]
    local prefix = line:sub(1, x - 1)
    local suffix = line:sub(x + #char)
    local new_line = prefix .. char .. suffix

    if new_line ~= line then
        screen_buffer[y] = new_line

        -- 标记脏矩形
        table.insert(dirty_rects, {x = x, y = y, w = #char, h = 1})
    end
end
--[[
    绘制文本
    @param x number X坐标
    @param y number Y坐标
    @param text string 文本
    @param fg string 前景色
    @param bg string 背景色
    @param bold boolean 是否加粗
]]
function _M.drawText(x, y, text, fg, bg, bold)
    if not text then return end

    local color_code = ""
    if fg or bg then
        color_code = _M.color(fg, bg, bold)
    end

    local display_text = text
    local text_width = _M.textWidth(text)

    if x + text_width - 1 > _M.terminal.width then
        display_text = _M.truncateText(text, _M.terminal.width - x + 1)
    end

    local line = screen_buffer[y] or ""
    local prefix = line:sub(1, x - 1)
    local suffix = line:sub(x + #display_text)

    screen_buffer[y] = prefix .. display_text .. suffix

    -- 标记脏矩形
    table.insert(dirty_rects, {
        x = x, y = y,
        w = #display_text, h = 1,
        color = color_code
    })
end
--[[
    绘制框
    @param x number X坐标
    @param y number Y坐标
    @param width number 宽度
    @param height number 高度
    @param title string 标题（可选）
    @param borderColor string 边框颜色（可选）
]]
function _M.drawBox(x, y, width, height, title, _)

    -- 绘制边框
    local horizontal = "─"
    local vertical = "│"
    local top_left = "┌"
    local top_right = "┐"
    local bottom_left = "└"
    local bottom_right = "┘"

    -- 顶部边框
    local top = top_left .. string.rep(horizontal, width - 2) .. top_right
    if title then
        local title_text = " " .. title .. " "
        local title_width = _M.textWidth(title_text)
        if title_width < width - 2 then
            top = top_left .. title_text .. string.rep(horizontal, width - 2 - title_width) .. top_right
        end
    end
    _M.setChar(x, y, top)

    -- 侧面边框
    for i = 1, height - 2 do
        _M.setChar(x, y + i, vertical)
        _M.setChar(x + width - 1, y + i, vertical)
    end

    -- 底部边框
    local bottom = bottom_left .. string.rep(horizontal, width - 2) .. bottom_right
    _M.setChar(x, y + height - 1, bottom)
end
--[[
    刷新屏幕
    @param force boolean 是否强制刷新
]]
function _M.refresh(force)
    if force then
        -- 强制刷新整个屏幕
        io.write("\27[2J")
        io.write("\27[H")
        for i = 1, _M.terminal.height do
            print(screen_buffer[i] or "")
        end
    else
        -- 增量刷新（仅刷新脏区域）
        for _, rect in ipairs(dirty_rects) do
            io.write(string.format("\27[%d;%dH", rect.y, rect.x))
            local line = screen_buffer[rect.y] or ""
            local text = line:sub(rect.x, rect.x + rect.w - 1)
            if rect.color then
                io.write(rect.color .. text .. _M.reset())
            else
                io.write(text)
            end
        end
    end

    io.flush()
    dirty_rects = {}
end
--[[
    清除屏幕
]]
function _M.clear()
    screen_buffer = {}
    dirty_rects = {}

    for i = 1, _M.terminal.height do
        screen_buffer[i] = string.rep(" ", _M.terminal.width)
    end
end
--============================================
-- 键盘输入
--============================================
--[[
    获取单个按键
    @return string 按键字符
    @return string 按键名称
]]
function _M.getKey()
    local key = io.read(1)
    if not key then return nil, nil end

    -- 处理转义序列
    if key == "\27" then
    -- [REFACTOR: deep nesting detected, depth=6]
        local next1 = io.read(1)
        if next1 == "[" then
        -- [REFACTOR: deep nesting detected, depth=5]
            local next2 = io.read(1)
            if next2 == "A" then return nil, "UP" end
            if next2 == "B" then return nil, "DOWN" end
            if next2 == "C" then return nil, "RIGHT" end
            if next2 == "D" then return nil, "LEFT" end
        end
        return nil, "ESC"
    end

    if key == "\n" then return nil, "ENTER" end
    if key == "\t" then return nil, "TAB" end
    if key == "\127" or key == "\8" then return nil, "BACKSPACE" end

    return key, "CHAR"
end
--[[
    获取一行输入
    @param maxLength number 最大长度
    @return string 输入内容
]]
function _M.getLine(maxLength)
    maxLength = maxLength or _M.terminal.width - 10
    local input = ""

    while true do
    -- [REFACTOR: deep nesting detected, depth=4]
        local key, name = _M.getKey()

        if name == "ENTER" then
            print()
            return input
        elseif name == "BACKSPACE" then
            if #input > 0 then
                input = input:sub(1, -2)
                io.write("\8 \8")
                io.flush()
            end
        elseif name == "CHAR" and key then
            local char_width = _M.textWidth(key)
            if _M.textWidth(input) + char_width < maxLength then
                input = input .. key
                io.write(key)
                io.flush()
            end
        end
    end
end
return _M
