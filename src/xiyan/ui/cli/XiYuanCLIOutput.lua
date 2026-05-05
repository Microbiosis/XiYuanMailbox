--[[
XiYuanCLIOutput.lua - XiYuan CLI 输出格式化模块

汐源邮箱 - 潮汐之源，连接无限

处理输出格式化、颜色、提示等。
]]

local table = table
local string = string
local ipairs = ipairs
local math = math

local XiYuanCLIOutput = {}
XiYuanCLIOutput.__index = XiYuanCLIOutput

-- ANSI 颜色代码（避免循环依赖，本地定义）
local COLORS = {
    RESET = "\27[0m",
    BOLD = "\27[1m",
    DIM = "\27[2m",
    BLACK = "\27[30m",
    RED = "\27[31m",
    GREEN = "\27[32m",
    YELLOW = "\27[33m",
    BLUE = "\27[34m",
    MAGENTA = "\27[35m",
    CYAN = "\27[36m",
    WHITE = "\27[37m",
}

--- 创建输出格式化模块
-- @tparam XiYuanCLI cli CLI 实例
-- @treturn XiYuanCLIOutput 输出格式化模块
function XiYuanCLIOutput.new(cli)
    local self = setmetatable({}, XiYuanCLIOutput)
    self._cli = cli
    self._output_buffer = cli._output_buffer
    return self
end

------------------------------------------------------------------------------
-- 输出格式化
------------------------------------------------------------------------------

function XiYuanCLIOutput:format_output(level, message)
    local cli = self._cli
    if not cli._color_enabled then
        return message
    end

    local colors = {
        info = COLORS.CYAN,
        success = COLORS.GREEN,
        warning = COLORS.YELLOW,
        error = COLORS.RED,
        bold = COLORS.BOLD,
        dim = COLORS.DIM,
    }

    return (colors[level] or "") .. message .. COLORS.RESET
end

function XiYuanCLIOutput:print(message, ...)
    local cli = self._cli
    if ... then
        message = string.format(message, ...)
    end
    print(message)
    table.insert(self._output_buffer, message)
    return true
end

function XiYuanCLIOutput:print_error(message)
    io.stderr:write("[ERROR] " .. message .. "\n")
    return true
end

function XiYuanCLIOutput:print_warning(message)
    print("[WARN] " .. message)
    return true
end

function XiYuanCLIOutput:print_success(message)
    print("[OK] " .. message)
    return true
end

function XiYuanCLIOutput:print_info(message)
    print("[INFO] " .. message)
    return true
end

function XiYuanCLIOutput:print_separator(char)
    char = char or "-"
    print(string.rep(char, 40))
    return true
end

function XiYuanCLIOutput:print_color(level, message)
    self:print(self:format_output(level, message))
end

function XiYuanCLIOutput:clear_screen()
    return "\27[2J\27[H"
end

function XiYuanCLIOutput:clear_output()
    self._output_buffer = {}
end

function XiYuanCLIOutput:init()
    -- 初始化输出缓冲区，检测终端颜色支持
    self._output_buffer = {}
    self._color_support = os.getenv("NO_COLOR") == nil
        and (os.getenv("TERM") and os.getenv("TERM") ~= "dumb")
end

function XiYuanCLIOutput:get_title()
    return self._cli._title or "XiYuan CLI"
end

function XiYuanCLIOutput:get_output_buffer()
    return self._output_buffer
end

function XiYuanCLIOutput:print_line(char)
    char = char or "-"
    self:print(string.rep(char, 60))
end

function XiYuanCLIOutput:print_table(headers, rows)
    -- 计算列宽
    local widths = {}
    for i, header in ipairs(headers) do
        widths[i] = #header
        for _, row in ipairs(rows) do
            widths[i] = math.max(widths[i], #tostring(row[i]))
        end
    end

    -- 打印表头
    local header_parts = {}
    for i, header in ipairs(headers) do
        table.insert(header_parts, string.format("%-" .. widths[i] .. "s", header))
    end
    self:print_color("bold", table.concat(header_parts, " | "))
    self:print_line("-")

    -- 打印行
    for _, row in ipairs(rows) do
        local row_parts = {}
        for i, cell in ipairs(row) do
            table.insert(row_parts, string.format("%-" .. widths[i] .. "s", tostring(cell)))
        end
        self:print(table.concat(row_parts, " | "))
    end
end

------------------------------------------------------------------------------
-- 提示和输入
------------------------------------------------------------------------------

function XiYuanCLIOutput:prompt(prompt_text)
    if prompt_text then
        io.write(prompt_text .. " ")
    end
    if self._cli._non_interactive then
        return ""
    end
    return io.read() or ""
end

function XiYuanCLIOutput:password_prompt(prompt_text)
    if prompt_text then
        io.write(prompt_text .. " ")
    end
    if self._cli._non_interactive then
        return ""
    end
    return io.read() or ""
end

function XiYuanCLIOutput:multi_select(prompt_text, options)
    if prompt_text then
        print(prompt_text)
    end
    if options and #options > 0 then
        return { options[1] }
    end
    return {}
end

function XiYuanCLIOutput:parse_args(args)
    local parsed = {
        options = {},
        arguments = {}
    }
    local i = 1
    while i <= #args do
        local arg = args[i]
        if arg:sub(1, 1) == "-" then
            local key = arg:sub(2)
            if args[i + 1] and args[i + 1]:sub(1, 1) ~= "-" then
                parsed.options[key] = args[i + 1]
                i = i + 1
            else
                parsed.options[key] = true
            end
        else
            table.insert(parsed.arguments, arg)
        end
        i = i + 1
    end
    return parsed
end

------------------------------------------------------------------------------
-- UI 组件
------------------------------------------------------------------------------

function XiYuanCLIOutput:confirm(message)
    local cli = self._cli
    if cli._test_mode then
        return false
    end
    if message then
        print(message .. " (y/N)")
    end
    local input = io.read()
    return input and (input:lower() == "y" or input:lower() == "yes")
end

function XiYuanCLIOutput:show_progress(current, total, message)
    if message then
        print(message)
    end
    return true
end

function XiYuanCLIOutput:show_spinner(message)
    if message then
        print(message)
    end
    return true
end

function XiYuanCLIOutput:select(prompt, options)
    if prompt then print(prompt) end
    if options and #options > 0 then
        return options[1]
    end
    return nil
end

function XiYuanCLIOutput:create_panel(title)
    return {
        type = "panel",
        title = title or "",
        children = {}
    }
end

function XiYuanCLIOutput:create_label(text)
    return {
        type = "label",
        text = text or ""
    }
end

------------------------------------------------------------------------------
-- 打印方法别名
------------------------------------------------------------------------------

function XiYuanCLIOutput:print_table(data, headers)
    if data then
        for _, row in ipairs(data) do
            if type(row) == "table" then
                print(table.concat(row, "\t"))
            else
                print(tostring(row))
            end
        end
    end
    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanCLIOutput
