--[[
    UI 适配层 / UI Adapter Layer

    统一 UI 接口，支持 CLI/TUI/GUI 三种模式
    Unified UI interface, supporting CLI/TUI/GUI modes

    使用方式 / Usage:
        local ui = require("xiyuan.ui")

        -- 初始化
        ui.init({mode = "cli"})

        -- 输出
        ui.print("Hello")
        ui.success("Done")
        ui.error("Failed")
        ui.warning("Careful")
        ui.info("Info")

        -- 交互
        local name = ui.input("Name:")
        local ok = ui.confirm("Delete?")
        local idx, item = ui.select("Choose:", {"A", "B", "C"})

        -- 表格
        ui.table({{"A", 1}, {"B", 2}}, {"Name", "Value"})

        -- 进度
        ui.spinner_start("Loading...")
        ui.spinner_update()
        ui.spinner_done("Done")

        -- 主题
        ui.set_theme("dark")
        ui.toggle_theme()

    @module xiyuan.ui
    @version 1.0
]]

local _M = {}

--------------------------------------------------------------------------------
-- 版本信息
--------------------------------------------------------------------------------

_M._VERSION = "1.0"
_M._DESCRIPTION = "XiYuan Mail UI Adapter Layer"

--------------------------------------------------------------------------------
-- 常量
--------------------------------------------------------------------------------

-- UI 模式
_M.MODE = {
    CLI = "cli",    -- 命令行模式
    TUI = "tui",    -- 终端用户界面
    GUI = "gui"     -- 图形用户界面
}

-- 颜色定义
_M.COLOR = {
    RESET = 0,
    BLACK = 30,
    RED = 31,
    GREEN = 32,
    YELLOW = 33,
    BLUE = 34,
    MAGENTA = 35,
    CYAN = 36,
    WHITE = 37
}

-- 样式定义
_M.STYLE = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    ITALIC = 3,
    UNDERLINE = 4
}

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------

local current_mode = _M.MODE.CLI
local current_theme = "light"
local initialized = false
local cli_module = nil
local gui_module = nil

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
    options.mode = options.mode or _M.MODE.CLI
    options.theme = options.theme or "light"
    options.color = options.color ~= false

    -- 加载 CLI 模块
    cli_module = require("xiyuan.cli")

    -- 根据模式加载对应模块
    if options.mode == _M.MODE.GUI then
        gui_module = require("xiyuan.gui")
    end

    current_mode = options.mode
    current_theme = options.theme
    initialized = true

    return true
end

--------------------------------------------------------------------------------
-- 模式管理
--------------------------------------------------------------------------------

--[[
    设置 UI 模式

    @param mode string 模式 (cli/tui/gui)
    @return boolean 是否成功
]]
function _M.set_mode(mode)
    if mode == _M.MODE.CLI or mode == _M.MODE.TUI or mode == _M.MODE.GUI then
        current_mode = mode
        if mode == _M.MODE.GUI and not gui_module then
            gui_module = require("xiyuan.gui")
        end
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

    @param mode string|nil 模式代码
    @return string 模式名称
]]
function _M.get_mode_name(mode)
    mode = mode or current_mode
    local names = {
        [_M.MODE.CLI] = "命令行 (CLI)",
        [_M.MODE.TUI] = "终端界面 (TUI)",
        [_M.MODE.GUI] = "图形界面 (GUI)"
    }
    return names[mode] or "未知"
end

--------------------------------------------------------------------------------
-- 主题管理
--------------------------------------------------------------------------------

--[[
    设置主题

    @param theme string 主题 (light/dark)
    @return boolean 是否成功
]]
function _M.set_theme(theme)
    if theme == "light" or theme == "dark" then
        current_theme = theme
        if gui_module then
            gui_module.set_theme(theme)
        end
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
    if gui_module then
        gui_module.toggle_theme()
    end
    return current_theme
end

--------------------------------------------------------------------------------
-- 颜色化
--------------------------------------------------------------------------------

--[[
    颜色化文本（ANSI）

    @param text string 文本
    @param fg string|nil 前景色 (red/green/blue/yellow/magenta/cyan/white/black)
    @param bg string|nil 背景色
    @param style string|nil 样式 (normal/bold/dim/italic/underline)
    @return string 颜色化后的文本
]]
function _M.colorize(text, fg, bg, style)
    if not cli_module then
        return text
    end

    -- 颜色代码映射
    local colors = {
        black = 30, red = 31, green = 32, yellow = 33,
        blue = 34, magenta = 35, cyan = 36, white = 37
    }

    -- 样式代码映射
    local styles = {
        normal = 0, bold = 1, dim = 2, italic = 3, underline = 4
    }

    local codes = {}

    -- 前景色
    if fg and colors[fg] then
        table.insert(codes, tostring(colors[fg]))
    end

    -- 背景色
    if bg and colors[bg] then
        table.insert(codes, tostring(colors[bg] + 10))
    end

    -- 样式
    if style and styles[style] then
        table.insert(codes, tostring(styles[style]))
    end

    if #codes == 0 then
        return text
    end

    return "\27[" .. table.concat(codes, ";") .. "m" .. text .. "\27[0m"
end

--------------------------------------------------------------------------------
-- 输出方法
--------------------------------------------------------------------------------

--[[
    输出文本

    @param text string 文本
    @param options table|nil 选项
        - color: string 颜色
        - style: string 样式
        - bold: boolean 是否加粗
]]
function _M.print(text, options)
    options = options or {}
    text = tostring(text)

    if cli_module then
        if options.color then
            text = _M.colorize(text, options.color, nil, options.style)
        elseif options.bold then
            text = _M.colorize(text, nil, nil, "bold")
        end
        print(text)
    end
end

--[[
    输出成功消息

    @param text string 文本
]]
function _M.success(text)
    if cli_module then
        cli_module.success(text)
    else
        print("[OK] " .. text)
    end
end

--[[
    输出错误消息

    @param text string 文本
]]
function _M.error(text)
    if cli_module then
        cli_module.error(text)
    else
        print("[ERROR] " .. text)
    end
end

--[[
    输出警告消息

    @param text string 文本
]]
function _M.warning(text)
    if cli_module then
        cli_module.warning(text)
    else
        print("[WARN] " .. text)
    end
end

--[[
    输出信息消息

    @param text string 文本
]]
function _M.info(text)
    if cli_module then
        cli_module.info(text)
    else
        print("[INFO] " .. text)
    end
end

--[[
    输出步骤消息

    @param text string 文本
]]
function _M.step(text)
    if cli_module then
        cli_module.step(text)
    else
        print("[*] " .. text)
    end
end

--------------------------------------------------------------------------------
-- 分隔线
--------------------------------------------------------------------------------

--[[
    输出分隔线

    @param char string|nil 字符
    @param len number|nil 长度
]]
function _M.sep(char, len)
    if cli_module then
        cli_module.sep(char, len)
    else
        print(string.rep(char or "-", len or 50))
    end
end

--[[
    输出双分隔线
]]
function _M.sep2()
    if cli_module then
        cli_module.sep2()
    else
        print(string.rep("=", 50))
    end
end

--------------------------------------------------------------------------------
-- 键值显示
--------------------------------------------------------------------------------

--[[
    输出键值对

    @param items table {key = value}
]]
function _M.kv(items)
    if cli_module then
        cli_module.kv(items)
    else
        for k, v in pairs(items) do
            print(string.format("  %s: %s", k, v))
        end
    end
end

--------------------------------------------------------------------------------
-- 表格
--------------------------------------------------------------------------------

--[[
    输出表格

    @param data table 行数组
    @param headers table|nil 表头
]]
function _M.table(data, headers)
    if cli_module then
        cli_module.table(data, headers)
    else
        -- 简单实现
        if headers then
            print(table.concat(headers, "  "))
            print(string.rep("-", #headers * 15))
        end
        for _, row in ipairs(data) do
            print(table.concat(row, "  "))
        end
    end
end

--------------------------------------------------------------------------------
-- 交互方法
--------------------------------------------------------------------------------

--[[
    提示输入

    @param prompt string 提示文本
    @param default string|nil 默认值
    @return string 用户输入
]]
function _M.input(prompt, default)
    if cli_module then
        return cli_module.input(prompt, default)
    else
        io.write(prompt .. ": ")
        if default then
            io.write("[" .. default .. "]")
        end
        io.write(" ")
        io.flush()
        local line = io.read("*line")
        return (line == "" and default) or line or default or ""
    end
end

--[[
    提示密码

    @param prompt string 提示文本
    @return string 密码
]]
function _M.password(prompt)
    if cli_module then
        return cli_module.password(prompt)
    else
        io.write(prompt .. ": ")
        io.flush()
        return io.read("*line") or ""
    end
end

--[[
    确认提示

    @param prompt string 提示文本
    @param default boolean|nil 默认值
    @return boolean 用户选择
]]
function _M.confirm(prompt, default)
    if cli_module then
        return cli_module.confirm(prompt, default)
    else
        local suffix = " [y/n]"
        if default == true then suffix = " [Y/n]" end
        if default == false then suffix = " [y/N]" end
        io.write(prompt .. suffix .. ": ")
        io.flush()
        local line = (io.read("*line") or ""):lower()
        if line == "" then return default or false end
        return line == "y" or line == "yes"
    end
end

--[[
    选择提示

    @param prompt string 提示文本
    @param items table 项目数组
    @param default number|nil 默认索引
    @return number 选择索引
    @return string 选择项
]]
function _M.select(prompt, items, default)
    if cli_module then
        return cli_module.select(prompt, items, default)
    else
        print(prompt)
        for i, item in ipairs(items) do
            local marker = (i == (default or 1)) and "*" or " "
            print(string.format("  %d%s %s", i, marker, item))
        end
        local choice = _M.input("Enter number", default and tostring(default))
        local idx = tonumber(choice) or (default or 1)
        idx = math.max(1, math.min(#items, idx))
        return idx, items[idx]
    end
end

--------------------------------------------------------------------------------
-- 进度
--------------------------------------------------------------------------------

--[[
    启动旋转器

    @param msg string 消息
]]
function _M.spinner_start(msg)
    if cli_module then
        cli_module.spinner_start(msg)
    else
        io.write(msg .. " ")
        io.flush()
    end
end

--[[
    更新旋转器
]]
function _M.spinner_update()
    if cli_module then
        cli_module.spinner_update()
    else
        io.write("|")
        io.flush()
    end
end

--[[
    成功停止旋转器

    @param msg string 消息
]]
function _M.spinner_done(msg)
    if cli_module then
        cli_module.spinner_done(msg)
    else
        print("[OK] " .. msg)
    end
end

--[[
    错误停止旋转器

    @param msg string 消息
]]
function _M.spinner_fail(msg)
    if cli_module then
        cli_module.spinner_fail(msg)
    else
        print("[ERROR] " .. msg)
    end
end

--------------------------------------------------------------------------------
-- 进度条
--------------------------------------------------------------------------------

--[[
    输出柱状图

    @param data table {label, value} 数组
    @param max_width number|nil 最大宽度
]]
function _M.bar(data, max_width)
    if cli_module then
        cli_module.bar(data, max_width)
    else
        max_width = max_width or 30
        local max_val = 0
        for _, item in ipairs(data) do
            max_val = math.max(max_val, item.value)
        end
        for _, item in ipairs(data) do
            local ratio = item.value / max_val
            local bar_len = math.floor(ratio * max_width)
            local bar = string.rep("|", bar_len)
            print(string.format("  %-20s  %s  %d", item.label, bar, item.value))
        end
    end
end

--------------------------------------------------------------------------------
-- 终端操作
--------------------------------------------------------------------------------

--[[
    清屏
]]
function _M.clear()
    if cli_module then
        cli_module.clear()
    else
        io.write("\27[2J\27[H")
        io.flush()
    end
end

--[[
    获取终端大小

    @return number 宽度
    @return number 高度
]]
function _M.term_size()
    if cli_module then
        return cli_module.term_size()
    else
        local w = tonumber(os.getenv("COLUMNS")) or 80
        local h = tonumber(os.getenv("LINES")) or 24
        return w, h
    end
end

--[[
    截断字符串

    @param str string 字符串
    @param max_len number 最大长度
    @return string 截断后的字符串
]]
function _M.truncate(str, max_len)
    str = tostring(str)
    if max_len < 4 then
        -- 太小，直接截断
        return str:sub(1, max_len)
    end
    if #str <= max_len then
        return str
    end
    return str:sub(1, max_len - 3) .. "..."
end

--------------------------------------------------------------------------------
-- 退出
--------------------------------------------------------------------------------

--[[
    成功退出

    @param code number|nil 退出码
]]
function _M.exit(code)
    if cli_module then
        cli_module.exit(code)
    else
        os.exit(code or 0)
    end
end

--[[
    错误退出

    @param msg string|nil 消息
    @param code number|nil 退出码
]]
function _M.exit_error(msg, code)
    if cli_module then
        cli_module.exit_error(msg, code)
    else
        if msg then
            _M.error(msg)
        end
        os.exit(code or 1)
    end
end

--------------------------------------------------------------------------------
-- GUI 渲染（仅 GUI 模式）
--------------------------------------------------------------------------------

--[[
    渲染 GUI HTML

    @return string HTML 内容
]]
function _M.render()
    if gui_module then
        return gui_module.render()
    end
    return ""
end

--[[
    加载演示数据

    @param folder string|nil 文件夹
    @param emails table|nil 邮件数据
]]
function _M.load_demo_data(folder, emails)
    if gui_module then
        gui_module.load_demo_data(folder, emails)
    end
end

--------------------------------------------------------------------------------
-- 模块初始化
--------------------------------------------------------------------------------

-- 确保在使用前已初始化
setmetatable(_M, {
    __index = function(t, k)
        if not initialized then
            _M.init({mode = _M.MODE.CLI})
        end
        return rawget(t, k)
    end
})

return _M
