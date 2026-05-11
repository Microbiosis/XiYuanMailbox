--[[
XiYuanCLICommands.lua - XiYuan CLI 命令管理模块

汐源邮箱 - 潮汐之源，连接无限

处理命令的注册、执行、历史管理和事件。
]]

local table = table
local string = string
local ipairs = ipairs
local pairs = pairs

local XiYuanStrings = require("xiyan.core.XiYuanStrings")

local XiYuanCLICommands = {}
XiYuanCLICommands.__index = XiYuanCLICommands

-- ANSI 颜色代码（本地定义，避免循环依赖）
local COLORS = {
    RESET = "\27[0m",   BOLD = "\27[1m",    DIM = "\27[2m",
    RED = "\27[31m",    GREEN = "\27[32m",  YELLOW = "\27[33m",
    BLUE = "\27[34m",   CYAN = "\27[36m",   WHITE = "\27[37m",
}

--- 创建命令管理模块
-- @tparam XiYuanCLI cli CLI 实例
-- @treturn XiYuanCLICommands 命令管理模块
function XiYuanCLICommands.new(cli)
    local self = setmetatable({}, XiYuanCLICommands)
    self._cli = cli
    self._commands = cli._commands
    self._command_aliases = cli._command_aliases
    self._history = cli._history or {}
    cli._history = self._history
    return self
end

------------------------------------------------------------------------------
-- 命令注册
------------------------------------------------------------------------------

function XiYuanCLICommands:register_command(name, command, alias)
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
    return true
end

function XiYuanCLICommands:register(name, command, alias)
    return self:register_command(name, command, alias)
end

function XiYuanCLICommands:unregister_command(name)
    self._commands[name] = nil
    return true
end

function XiYuanCLICommands:remove_command(name)
    self._commands[name] = nil
    return true
end

function XiYuanCLICommands:get_command(name)
    local resolved = self._command_aliases[name] or name
    return self._commands[resolved]
end

function XiYuanCLICommands:list_commands()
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

function XiYuanCLICommands:_register_builtin_commands()
    local cli = self._cli

    self:register_command("help", {
        description = "显示帮助信息",
        aliases = { "?" },
        usage = "help [command]",
        execute = function(args, c)
            if #args == 0 then
                return cli:show_help()
            else
                return cli:show_command_help(args[1])
            end
        end,
    })

    self:register_command("exit", {
        description = "退出程序",
        aliases = { "quit", "q" },
        execute = function(args, c)
            c._running = false
            return "Goodbye!"
        end,
    })

    self:register_command("version", {
        description = "显示版本信息",
        aliases = { "ver", "v" },
        execute = function(args, c)
            return c:format_output("info", c._program_name .. " V" .. c._version)
        end,
    })

    self:register_command("clear", {
        description = "清屏",
        aliases = { "cls" },
        execute = function(args, c)
            return c:clear_screen()
        end,
    })

    self:register_command("history", {
        description = "显示命令历史",
        aliases = { "hist" },
        execute = function(args, c)
            return c:show_history()
        end,
    })

    self:register_command("set", {
        description = "设置选项",
        usage = "set <key> [value]",
        execute = function(args, c)
            if #args == 0 then
                return "Usage: set <key> [value]"
            end

            local key = args[1]
            local value = args[2]

            if value then
                c._settings = c._settings or {}
                c._settings[key] = value
                return c:format_output("success", "Set " .. key .. " = " .. value)
            else
                local current = c._settings and c._settings[key]
                return key .. " = " .. tostring(current)
            end
        end,
    })

    self:register_command("echo", {
        description = "输出文本",
        usage = "echo <text>",
        execute = function(args, c)
            return table.concat(args, " ")
        end,
    })
end

------------------------------------------------------------------------------
-- 帮助
------------------------------------------------------------------------------

function XiYuanCLICommands:get_help_text()
    return "XiYuan CLI Help"
end

function XiYuanCLICommands:get_command_help(command)
    local cmd = self._commands[command]
    if cmd then
        return cmd.description or "No description available"
    end
    return "Command not found"
end

function XiYuanCLICommands:show_help()
    local lines = {}
    local cli = self._cli

    table.insert(lines, cli:format_output("bold", "Available Commands:"))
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

function XiYuanCLICommands:show_command_help(command_name)
    local cli = self._cli
    local command = self:get_command(command_name)
    if not command then
        return cli:format_output("error", "Unknown command: " .. command_name)
    end

    local lines = {}
    table.insert(lines, cli:format_output("bold", command_name))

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

function XiYuanCLICommands:show_version()
    return self._cli._version or "3.3.0"
end

------------------------------------------------------------------------------
-- 历史
------------------------------------------------------------------------------

function XiYuanCLICommands:add_history(command)
    if command and command ~= "" then
        if self._history[#self._history] ~= command then
            table.insert(self._history, command)

            while #self._history > self._cli._max_history do
                table.remove(self._history, 1)
            end
        end
    end
end

function XiYuanCLICommands:show_history()
    local lines = {}

    for i, cmd in ipairs(self._history) do
        table.insert(lines, string.format("  %4d  %s", i, cmd))
    end

    if #lines == 0 then
        return "No command history."
    end

    return table.concat(lines, "\n")
end

function XiYuanCLICommands:get_history(index)
    return self._history[index]
end

function XiYuanCLICommands:add_to_history(command)
    table.insert(self._history, command)
    return true
end

function XiYuanCLICommands:clear_history()
    self._history = {}
    return true
end

function XiYuanCLICommands:search_history(query)
    local results = {}
    for _, item in ipairs(self._history or {}) do
        if type(item) == "string" and item:match(query) then
            table.insert(results, item)
        end
    end
    return results
end

------------------------------------------------------------------------------
-- 命令执行
------------------------------------------------------------------------------

function XiYuanCLICommands:parse_command(input)
    input = XiYuanStrings.trim(input)
    if input == "" then
        return { name = "", args = {} }
    end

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

function XiYuanCLICommands:execute(input, predefined_args)
    local cli = self._cli

    -- 处理数组输入
    if type(input) == "table" then
        if #input > 0 then
            input = input[1]
        else
            input = ""
        end
    end

    local parsed = self:parse_command(input)
    if parsed.name == "" then
        return ""
    end

    self:add_history(input)

    local command = self:get_command(parsed.name)
    if not command then
        return cli:format_output("error", "Unknown command: " .. parsed.name)
    end

    local final_args = predefined_args or parsed.args

    if command.min_args and #final_args < command.min_args then
        return cli:format_output("error", "Missing arguments. Usage: " .. (command.usage or parsed.name))
    end

    local ok, result
    if command.callback then
        ok, result = pcall(function()
            return command.callback(final_args, cli)
        end)
    else
        ok, result = pcall(function()
            return command.execute(final_args, cli)
        end)
    end

    if not ok then
        return cli:format_output("error", "Command error: " .. tostring(result))
    end

    if type(result) == "string" then
        return result
    end
    return cli:format_output("info", tostring(result or ""))
end

function XiYuanCLICommands:execute_non_interactive(command)
    return self:execute(command)
end

function XiYuanCLICommands:execute_batch(filepath)
    local cli = self._cli
    local results = {}
    local errors = {}

    local file = io.open(filepath, "r")
    if not file then
        return nil, "Cannot open file: " .. filepath
    end

    local line_num = 0
    for line_content in file:lines() do
        line_num = line_num + 1

        local ln = XiYuanStrings.trim(line_content)
        if ln ~= "" and ln:sub(1, 1) ~= "#" then
            local result = self:execute(ln)
            table.insert(results, {
                line = line_num,
                command = ln,
                result = result,
            })

            if result:match("^" .. COLORS.RED) then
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

function XiYuanCLICommands:run()
    local cli = self._cli
    cli._running = true

    cli:print(cli:format_output("info", cli._program_name .. " V" .. cli._version))
    cli:print(cli:format_output("dim", "Type 'help' for available commands."))
    cli:print("")

    while cli._running do
        io.write(cli._prompt)
        local input = io.read()

        if input then
            local result = self:execute(input)
            if result and result ~= "" then
                print(result)
            end
        else
            cli._running = false
            print("")
        end
    end
end

function XiYuanCLICommands:stop()
    self._cli._running = false
    return true
end

------------------------------------------------------------------------------
-- 事件
------------------------------------------------------------------------------

function XiYuanCLICommands:on(event, handler)
    self._events = self._events or {}
    self._events[event] = self._events[event] or {}
    table.insert(self._events[event], handler)
    return true
end

function XiYuanCLICommands:emit(event, ...)
    self._events = self._events or {}
    local handlers = self._events[event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(...)
        end
    end
    return true
end

function XiYuanCLICommands:off(event, handler)
    self._events = self._events or {}
    if handler then
        local handlers = self._events[event] or {}
        for i = #handlers, 1, -1 do
            if handlers[i] == handler then
                table.remove(handlers, i)
            end
        end
    else
        self._events[event] = nil
    end
    return true
end

------------------------------------------------------------------------------
-- 别名
------------------------------------------------------------------------------

function XiYuanCLICommands:set_alias(alias, command)
    self._cli._aliases = self._cli._aliases or {}
    self._cli._aliases[alias] = command
    return true
end

function XiYuanCLICommands:get_alias(alias)
    if not self._cli._aliases then return nil end
    return self._cli._aliases[alias]
end

function XiYuanCLICommands:list_aliases()
    return self._cli._aliases or {}
end

function XiYuanCLICommands:add_autocomplete(command, suggestions)
    self._cli._autocomplete = self._cli._autocomplete or {}
    self._cli._autocomplete[command] = suggestions
    return true
end

function XiYuanCLICommands:get_autocomplete(command)
    self._cli._autocomplete = self._cli._autocomplete or {}
    return self._cli._autocomplete[command] or {}
end

------------------------------------------------------------------------------
-- 配置
------------------------------------------------------------------------------

function XiYuanCLICommands:set_silent_mode(silent)
    self._cli._silent = silent
end

function XiYuanCLICommands:set_verbose_mode(verbose)
    self._cli._verbose = verbose
    return true
end

function XiYuanCLICommands:get_stats()
    self._cli._stats = self._cli._stats or {
        commands_executed = 0,
        errors = 0,
        warnings = 0
    }
    return self._cli._stats
end

function XiYuanCLICommands:reset_stats()
    self._cli._stats = {
        commands_executed = 0,
        errors = 0,
        warnings = 0
    }
    return true
end

function XiYuanCLICommands:set_color_scheme(scheme)
    self._cli._color_scheme = scheme
    return true
end

function XiYuanCLICommands:enable_colors()
    self._cli._colors_enabled = true
    return true
end

function XiYuanCLICommands:disable_colors()
    self._cli._colors_enabled = false
    return true
end

function XiYuanCLICommands:get_error()
    return self._cli._last_error or ""
end

function XiYuanCLICommands:clear_error()
    self._cli._last_error = nil
    return true
end

function XiYuanCLICommands:get_config(key)
    if key then
        return self._cli._config and self._cli._config[key]
    end
    return self._cli._config or {}
end

function XiYuanCLICommands:set_config(key, value)
    self._cli._config = self._cli._config or {}
    self._cli._config[key] = value
    return true
end

function XiYuanCLICommands:set_component_property(id, property, value)
    return true
end

function XiYuanCLICommands:get_component_property(id, property)
    return nil
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanCLICommands
