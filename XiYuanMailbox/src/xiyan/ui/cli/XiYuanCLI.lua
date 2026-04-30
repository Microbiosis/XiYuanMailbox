--[[
XiYuanCLI.lua - XiYuan Mailbox 命令行界面

汐源邮箱 - 潮汐之源，连接无限

命令行界面，提供交互式和非交互式命令接口。
]]

local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanCLI = {}
XiYuanCLI.__index = XiYuanCLI

-- 命令类型
XiYuanCLI.COMMAND_TYPE = {
    INTERACTIVE = "interactive",
    NON_INTERACTIVE = "non_interactive",
    BATCH = "batch",
}

-- 颜色代码
XiYuanCLI.COLORS = {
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

    BG_BLACK = "\27[40m",
    BG_RED = "\27[41m",
    BG_GREEN = "\27[42m",
    BG_YELLOW = "\27[43m",
    BG_BLUE = "\27[44m",
    BG_MAGENTA = "\27[45m",
    BG_CYAN = "\27[46m",
    BG_WHITE = "\27[47m",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 CLI 实例
-- @tparam table options 配置选项
-- @treturn XiYuanCLI CLI 实例
function XiYuanCLI.new(options)
    local self = setmetatable({}, XiYuanCLI)

    options = options or {}

    -- 配置
    self._program_name = options.program_name or "xiyan"
    self._version = options.version or "3.1.0"
    self._prompt = options.prompt or "xiyan> "
    self._color_enabled = options.color_enabled ~= false

    -- 命令注册
    self._commands = {}
    self._command_aliases = {}

    -- 输出缓冲
    self._output_buffer = {}

    -- 状态
    self._running = false
    self._history = {}
    self._max_history = 100

    -- 注册内置命令
    self:_register_builtin_commands()

    return self
end

------------------------------------------------------------------------------
-- 命令注册
------------------------------------------------------------------------------

--- 注册命令
-- @tparam string name 命令名称
-- @tparam table|function command 命令定义或回调函数
-- @tparam string alias 别名
function XiYuanCLI:register_command(name, command, alias)
    -- 支持函数作为命令
    if type(command) == "function" then
        command = {
            callback = command,
            description = "",
            aliases = {},
        }
    end
    self._commands[name] = command
    if alias then
        self._command_aliases[alias] = name
    end
end

--- 注销命令
-- @tparam string name 命令名称
function XiYuanCLI:unregister_command(name)
    self._commands[name] = nil
end

--- 获取命令
-- @tparam string name 命令名称
-- @treturn table|nil 命令定义
function XiYuanCLI:get_command(name)
    -- 检查别名
    local resolved = self._command_aliases[name] or name
    return self._commands[resolved]
end

--- 列出所有命令
-- @treturn table 命令列表
function XiYuanCLI:list_commands()
    local list = {}
    for name, cmd in pairs(self._commands) do
        table.insert(list, {
            name = name,
            description = cmd.description or "",
            aliases = cmd.aliases or {},
        })
    end

    table.sort(list, function(a, b)
        return a.name < b.name
    end)

    return list
end

------------------------------------------------------------------------------
-- 内置命令
------------------------------------------------------------------------------

--- 注册内置命令
-- @local
function XiYuanCLI:_register_builtin_commands()
    -- 帮助命令
    self:register_command("help", {
        description = "显示帮助信息",
        aliases = { "?" },
        usage = "help [command]",
        execute = function(args, cli)
            if #args == 0 then
                return cli:show_help()
            else
                return cli:show_command_help(args[1])
            end
        end,
    })

    -- 退出命令
    self:register_command("exit", {
        description = "退出程序",
        aliases = { "quit", "q" },
        execute = function(args, cli)
            cli._running = false
            return "Goodbye!"
        end,
    })

    -- 版本命令
    self:register_command("version", {
        description = "显示版本信息",
        aliases = { "ver", "v" },
        execute = function(args, cli)
            return cli:format_output("info", cli._program_name .. " v" .. cli._version)
        end,
    })

    -- 清屏命令
    self:register_command("clear", {
        description = "清屏",
        aliases = { "cls" },
        execute = function(args, cli)
            return cli:clear_screen()
        end,
    })

    -- 历史命令
    self:register_command("history", {
        description = "显示命令历史",
        aliases = { "hist" },
        execute = function(args, cli)
            return cli:show_history()
        end,
    })

    -- 设置命令
    self:register_command("set", {
        description = "设置选项",
        usage = "set <key> [value]",
        execute = function(args, cli)
            if #args == 0 then
                return "Usage: set <key> [value]"
            end

            local key = args[1]
            local value = args[2]

            if value then
                cli._settings = cli._settings or {}
                cli._settings[key] = value
                return cli:format_output("success", "Set " .. key .. " = " .. value)
            else
                local current = cli._settings and cli._settings[key]
                return key .. " = " .. tostring(current)
            end
        end,
    })

    -- 回显命令
    self:register_command("echo", {
        description = "输出文本",
        usage = "echo <text>",
        execute = function(args, cli)
            return table.concat(args, " ")
        end,
    })
end

------------------------------------------------------------------------------
-- 输出
------------------------------------------------------------------------------

--- 输出格式化
-- @tparam string level 级别 (info, success, warning, error)
-- @tparam string message 消息
-- @treturn string 格式化后的输出
function XiYuanCLI:format_output(level, message)
    if not self._color_enabled then
        return message
    end

    local color = XiYuanCLI.COLORS

    local colors = {
        info = color.CYAN,
        success = color.GREEN,
        warning = color.YELLOW,
        error = color.RED,
        bold = color.BOLD,
        dim = color.DIM,
    }

    return colors[level] .. message .. color.RESET
end

--- 打印输出
-- @tparam string message 消息
-- @param ... 格式化参数
function XiYuanCLI:print(message, ...)
    if ... then
        message = string.format(message, ...)
    end
    print(message)
    table.insert(self._output_buffer, message)
end

--- 打印带颜色的输出
-- @tparam string level 级别
-- @tparam string message 消息
function XiYuanCLI:print_color(level, message)
    self:print(self:format_output(level, message))
end

--- 清屏
-- @treturn string 清屏控制序列
function XiYuanCLI:clear_screen()
    return "\27[2J\27[H"
end

--- 打印分隔线
-- @tparam string char 字符
function XiYuanCLI:print_line(char)
    char = char or "-"
    self:print(string.rep(char, 60))
end

--- 打印表格
-- @tparam table headers 表头
-- @tparam table rows 行数据
function XiYuanCLI:print_table(headers, rows)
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
-- 帮助
------------------------------------------------------------------------------

--- 显示帮助
-- @treturn string 帮助文本
function XiYuanCLI:show_help()
    local lines = {}

    table.insert(lines, self:format_output("bold", "Available Commands:"))
    table.insert(lines, "")

    local commands = self:list_commands()
    for _, cmd in ipairs(commands) do
        local line = string.format("  %-15s %s", cmd.name, cmd.description)
        if #cmd.aliases > 0 then
            line = line .. " (alias: " .. table.concat(cmd.aliases, ", ") .. ")"
        end
        table.insert(lines, line)
    end

    table.insert(lines, "")
    table.insert(lines, "Type 'help <command>' for more information about a command.")

    return table.concat(lines, "\n")
end

--- 显示命令帮助
-- @tparam string command_name 命令名称
-- @treturn string 帮助文本
function XiYuanCLI:show_command_help(command_name)
    local command = self:get_command(command_name)
    if not command then
        return self:format_output("error", "Unknown command: " .. command_name)
    end

    local lines = {}
    table.insert(lines, self:format_output("bold", command_name))

    if command.description then
        table.insert(lines, "  Description: " .. command.description)
    end

    if command.usage then
        table.insert(lines, "  Usage: " .. command.usage)
    end

    if command.aliases and #command.aliases > 0 then
        table.insert(lines, "  Aliases: " .. table.concat(command.aliases, ", "))
    end

    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- 历史
------------------------------------------------------------------------------

--- 添加到历史
-- @tparam string command 命令
function XiYuanCLI:add_history(command)
    if command and command ~= "" then
        -- 避免重复
        if self._history[#self._history] ~= command then
            table.insert(self._history, command)

            -- 限制历史长度
            while #self._history > self._max_history do
                table.remove(self._history, 1)
            end
        end
    end
end

--- 显示历史
-- @treturn string 历史文本
function XiYuanCLI:show_history()
    local lines = {}

    for i, cmd in ipairs(self._history) do
        table.insert(lines, string.format("  %4d  %s", i, cmd))
    end

    if #lines == 0 then
        return "No command history."
    end

    return table.concat(lines, "\n")
end

--- 获取历史命令
-- @tparam number index 索引
-- @treturn string|nil 命令
function XiYuanCLI:get_history(index)
    return self._history[index]
end

------------------------------------------------------------------------------
-- 命令执行
------------------------------------------------------------------------------

--- 解析命令
-- @tparam string input 输入
-- @treturn table 解析结果
function XiYuanCLI:parse_command(input)
    input = XiYuanStrings.trim(input)
    if input == "" then
        return { name = "", args = {} }
    end

    -- 简单解析 (不考虑引号)
    local parts = {}
    for part in input:gmatch("%S+") do
        table.insert(parts, part)
    end

    local name = parts[1]
    local args = {}
    for i = 2, #parts do
        table.insert(args, parts[i])
    end

    return { name = name, args = args }
end

--- 执行命令
-- @tparam string input 输入
-- @treturn string 执行结果
function XiYuanCLI:execute(input)
    -- 解析命令
    local parsed = self:parse_command(input)
    if parsed.name == "" then
        return ""
    end

    -- 添加到历史
    self:add_history(input)

    -- 查找命令
    local command = self:get_command(parsed.name)
    if not command then
        return self:format_output("error", "Unknown command: " .. parsed.name)
    end

    -- 检查是否需要参数
    if command.min_args and #parsed.args < command.min_args then
        return self:format_output("error", "Missing arguments. Usage: " .. (command.usage or parsed.name))
    end

    -- 执行命令
    local ok, result = pcall(command.execute, parsed.args, self)

    if not ok then
        return self:format_output("error", "Command error: " .. tostring(result))
    end

    return result or ""
end

--- 执行非交互式命令
-- @tparam string command 命令字符串
-- @treturn string 执行结果
function XiYuanCLI:execute_non_interactive(command)
    return self:execute(command)
end

--- 执行批处理文件
-- @tparam string filepath 文件路径
-- @treturn table 执行结果
function XiYuanCLI:execute_batch(filepath)
    local results = {}
    local errors = {}

    local file = io.open(filepath, "r")
    if not file then
        return nil, "Cannot open file: " .. filepath
    end

    local line_num = 0
    for line_content in file:lines() do
        line_num = line_num + 1

        -- 跳过注释和空行
        local ln = XiYuanStrings.trim(line_content)
        if ln ~= "" and ln:sub(1, 1) ~= "#" then
            local result = self:execute(ln)
            table.insert(results, {
                line = line_num,
                command = ln,
                result = result,
            })

            if result:match("^" .. XiYuanCLI.COLORS.RED) then
                table.insert(errors, line_num)
            end
        end
    end

    file:close()

    return {
        results = results,
        errors = errors,
        total = line_num,
        failed = #errors,
    }
end

------------------------------------------------------------------------------
-- 交互模式
------------------------------------------------------------------------------

--- 运行交互模式
function XiYuanCLI:run()
    self._running = true

    self:print(self:format_output("info", self._program_name .. " v" .. self._version))
    self:print(self:format_output("dim", "Type 'help' for available commands."))
    self:print("")

    while self._running do
        io.write(self._prompt)
        local input = io.read()

        if input then
            local result = self:execute(input)
            if result and result ~= "" then
                print(result)
            end
        else
            -- EOF
            self._running = false
            print("")
        end
    end
end

--- 停止交互模式
function XiYuanCLI:stop()
    self._running = false
end

------------------------------------------------------------------------------
-- 主程序入口
------------------------------------------------------------------------------

--- 主程序入口
-- @tparam table args 命令行参数
function XiYuanCLI.main(args)
    local cli = XiYuanCLI.new({
        program_name = "XiYuan CLI",
        version = "3.1.0",
    })

    -- 如果有参数，执行非交互式
    if #args > 0 then
        local command = table.concat(args, " ")
        local result = cli:execute(command)
        if result then
            print(result)
        end
    else
        -- 交互模式
        cli:run()
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanCLI
