--[[
    UI 适配层 / UI Adapter Layer

    统一 UI 接口，支持 CLI/TUI/GUI 三种模式
    Unified UI interface, supporting CLI/TUI/GUI modes

    @module xiyuan.ui.adapter
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- UI 模式
_M.MODE = {
    CLI = "cli",
    TUI = "tui",
    GUI = "gui"
}

-- 默认配置
local DEFAULT_CONFIG = {
    mode = _M.MODE.CLI,
    theme = "light",
    color = true,
    width = 80,
    height = 24
}

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------

local current_mode = DEFAULT_CONFIG.mode
local current_theme = DEFAULT_CONFIG.theme
local config = {}

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------

--[[
    初始化 UI 适配层

    @param options table 配置选项
        - mode: string 模式 (cli/tui/gui)
        - theme: string 主题 (light/dark)
        - color: boolean 是否启用颜色
    @return boolean 是否成功
]]
function _M.init(options)
    options = options or {}
    config = {
        mode = options.mode or DEFAULT_CONFIG.mode,
        theme = options.theme or DEFAULT_CONFIG.theme,
        color = options.color ~= false and DEFAULT_CONFIG.color
    }
    current_mode = config.mode
    current_theme = config.theme
    return true
end

--------------------------------------------------------------------------------
-- 模式切换
--------------------------------------------------------------------------------

--[[
    设置 UI 模式

    @param mode string 模式 (cli/tui/gui)
    @return boolean 是否成功
]]
function _M.set_mode(mode)
    if mode == _M.MODE.CLI or mode == _M.MODE.TUI or mode == _M.MODE.GUI then
        current_mode = mode
        config.mode = mode
        return true
    end
    return false
end

--[[
    获取当前模式

    @return string 当前模式
]]
function _M.get_mode()
    return current_mode
end

--[[
    获取模式名称

    @param mode string 模式代码
    @return string 模式名称
]]
function _M.get_mode_name(mode)
    mode = mode or current_mode
    local names = {
        [_M.MODE.CLI] = "命令行",
        [_M.MODE.TUI] = "终端用户界面",
        [_M.MODE.GUI] = "图形用户界面"
    }
    return names[mode] or "未知"
end

--------------------------------------------------------------------------------
-- 主题
--------------------------------------------------------------------------------

--[[
    设置主题

    @param theme string 主题 (light/dark)
    @return boolean 是否成功
]]
function _M.set_theme(theme)
    if theme == "light" or theme == "dark" then
        current_theme = theme
        config.theme = theme
        return true
    end
    return false
end

--[[
    获取当前主题

    @return string 当前主题
]]
function _M.get_theme()
    return current_theme
end

--[[
    切换主题

    @return string 新主题
]]
function _M.toggle_theme()
    if current_theme == "light" then
        current_theme = "dark"
    else
        current_theme = "light"
    end
    config.theme = current_theme
    return current_theme
end

--------------------------------------------------------------------------------
-- 输出
--------------------------------------------------------------------------------

--[[
    输出文本
    根据当前模式选择合适的输出方式

    @param text string 文本
    @param options table 选项
        - style: string 样式 (bold/italic)
        - color: string 颜色 (red/green/blue/yellow)
    @return boolean 是否成功
]]
function _M.print(text, options)
    options = options or {}

    if current_mode == _M.MODE.CLI then
        -- CLI 模式：简单打印
        if options.color and config.color then
            text = _M.colorize(text, options.color, options.style)
        end
        print(text)
    elseif current_mode == _M.MODE.TUI then
        -- TUI 模式：格式化输出
        if options.color and config.color then
            text = _M.colorize(text, options.color, options.style)
        end
        print(text)
    else
        -- GUI 模式：返回 HTML 或其他格式
        print(text)
    end

    return true
end

--[[
    颜色化文本

    @param text string 文本
    @param color string 颜色
    @param style string|nil 样式
    @return string 颜色化后的文本
]]
function _M.colorize(text, color, style)
    if not config.color then
        return text
    end

    local colors = {
        red = 31,
        green = 32,
        yellow = 33,
        blue = 34,
        magenta = 35,
        cyan = 36,
        white = 37
    }

    local codes = {}
    local c = colors[color] or 37
    table.insert(codes, tostring(c))

    if style == "bold" then
        table.insert(codes, "1")
    elseif style == "italic" then
        table.insert(codes, "3")
    elseif style == "underline" then
        table.insert(codes, "4")
    end

    return "\27[" .. table.concat(codes, ";") .. "m" .. text .. "\27[0m"
end

--[[
    输出错误

    @param text string 错误文本
]]
function _M.error(text)
    _M.print("[错误] " .. text, {color = "red"})
end

--[[
    输出警告

    @param text string 警告文本
]]
function _M.warning(text)
    _M.print("[警告] " .. text, {color = "yellow"})
end

--[[
    输出成功

    @param text string 成功文本
]]
function _M.success(text)
    _M.print("[成功] " .. text, {color = "green"})
end

--[[
    输出信息

    @param text string 信息文本
]]
function _M.info(text)
    _M.print("[信息] " .. text, {color = "cyan"})
end

--------------------------------------------------------------------------------
-- 组件渲染
--------------------------------------------------------------------------------

--[[
    渲染侧边栏

    @param folders table 文件夹列表
    @param current string 当前文件夹
    @return string 渲染结果
]]
function _M.sidebar(folders, current)
    if current_mode == _M.MODE.CLI then
        local lines = {"=== 文件夹 ==="}
        for _, folder in ipairs(folders) do
            local marker = folder.id == current and ">" or " "
            table.insert(lines, marker .. " " .. folder.name)
        end
        return table.concat(lines, "\n")
    end
    return ""
end

--[[
    渲染邮件列表

    @param emails table 邮件列表
    @param page number 当前页
    @return string 渲染结果
]]
function _M.email_list(emails, page)
    if current_mode == _M.MODE.CLI then
        local lines = {"=== 邮件列表 ==="}
        for i, email in ipairs(emails) do
            local date = email.date or ""
            local from = email.from or "Unknown"
            local subject = email.subject or "(无主题)"
            table.insert(lines, string.format("%d. [%s] %s - %s", i, date, from, subject))
        end
        return table.concat(lines, "\n")
    end
    return ""
end

--[[
    渲染邮件内容

    @param email table 邮件对象
    @return string 渲染结果
]]
function _M.email_view(email)
    if current_mode == _M.MODE.CLI then
        local lines = {
            "=== 邮件内容 ===",
            "发件人: " .. (email.from or "Unknown"),
            "收件人: " .. (email.to or "Unknown"),
            "主题: " .. (email.subject or "(无主题)"),
            "日期: " .. (email.date or "Unknown"),
            "",
            email.body or ""
        }
        return table.concat(lines, "\n")
    end
    return ""
end

--[[
    渲染进度条

    @param current number 当前值
    @param total number 总值
    @param width number 宽度
    @return string 渲染结果
]]
function _M.progress(current, total, width)
    width = width or 40
    local percent = total > 0 and (current / total) or 0
    local filled = math.floor(percent * width)
    local empty = width - filled
    return "[" .. string.rep("=", filled) .. string.rep(" ", empty) .. "] " .. math.floor(percent * 100) .. "%"
end

--[[
    渲染表格

    @param data table 数据
    @param headers table 表头
    @return string 渲染结果
]]
function _M.table(data, headers)
    if not headers or #headers == 0 then
        return ""
    end

    -- 计算列宽
    local widths = {}
    for i, h in ipairs(headers) do
        widths[i] = #h
    end

    for _, row in ipairs(data) do
        for i, cell in ipairs(row) do
            widths[i] = math.max(widths[i], #tostring(cell))
        end
    end

    -- 构建表头
    local parts = {}
    for i, h in ipairs(headers) do
        table.insert(parts, string.format("%-" .. widths[i] .. "s", h))
    end
    local header_line = table.concat(parts, " | ")

    -- 分隔线
    local sep_parts = {}
    for i, w in ipairs(widths) do
        table.insert(sep_parts, string.rep("-", w))
    end
    local sep_line = table.concat(sep_parts, "-+-")

    -- 数据行
    local data_lines = {}
    for _, row in ipairs(data) do
        local cells = {}
        for i, cell in ipairs(row) do
            table.insert(cells, string.format("%-" .. widths[i] .. "s", tostring(cell)))
        end
        table.insert(data_lines, table.concat(cells, " | "))
    end

    return header_line .. "\n" .. sep_line .. "\n" .. table.concat(data_lines, "\n")
end

--------------------------------------------------------------------------------
-- 输入
--------------------------------------------------------------------------------

--[[
    读取用户输入

    @param prompt string 提示文本
    @return string 用户输入
]]
function _M.input(prompt)
    if prompt then
        io.write(prompt .. ": ")
        io.flush()
    end
    return io.read("*line")
end

--[[
    确认操作

    @param message string 确认消息
    @return boolean 用户选择
]]
function _M.confirm(message)
    io.write(message .. " (y/n): ")
    io.flush()
    local answer = io.read("*line"):lower()
    return answer == "y" or answer == "yes"
end

--[[
    选择菜单项

    @param title string 标题
    @param items table 选项列表
    @return number|nil 选择的索引
    @return any|nil 选择的项
]]
function _M.select(title, items)
    print(title)
    for i, item in ipairs(items) do
        local name = type(item) == "table" and item.name or tostring(item)
        print(string.format("  %d. %s", i, name))
    end
    print("  0. 取消")

    while true do
        io.write("请选择: ")
        io.flush()
        local choice = io.read("*line")
        local num = tonumber(choice)

        if num == 0 then
            return nil, nil
        elseif num and num >= 1 and num <= #items then
            return num, items[num]
        else
            print("无效选择，请重试")
        end
    end
end

--------------------------------------------------------------------------------
-- 配置
--------------------------------------------------------------------------------

--[[
    获取配置

    @return table 当前配置
]]
function _M.get_config()
    return {
        mode = current_mode,
        theme = current_theme,
        color = config.color
    }
end

--[[
    获取主题配置

    @return table 主题配置
]]
function _M.get_theme_config()
    if current_theme == "dark" then
        return {
            bg = "#1e1e1e",
            fg = "#d4d4d4",
            accent = "#569cd6",
            error = "#f44747",
            success = "#608b4e",
            warning = "#dcdcaa"
        }
    else
        return {
            bg = "#ffffff",
            fg = "#000000",
            accent = "#0066cc",
            error = "#cc0000",
            success = "#008800",
            warning = "#cc6600"
        }
    end
end

--------------------------------------------------------------------------------
-- 模块导出
--------------------------------------------------------------------------------

return _M
