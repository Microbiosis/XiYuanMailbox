--[[
XiYuanCLI.lua - XiYuan Mailbox 命令行界面主入口

汐源邮箱 - 潮汐之源，连接无限

命令行界面，提供交互式和非交互式命令接口。
]]

local XiYuanStrings = require("xiyan.core.XiYuanStrings")
local XiYuanCLICommands = require("xiyan.ui.cli.XiYuanCLICommands")
local XiYuanCLIOutput = require("xiyan.ui.cli.XiYuanCLIOutput")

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
    self._test_mode = options.test_mode or false

    -- 命令注册
    self._commands = {}
    self._command_aliases = {}

    -- 输出缓冲
    self._output_buffer = {}

    -- 状态
    self._running = false
    self._history = {}
    self._max_history = 100

    -- 子模块
    self._cmd_module = XiYuanCLICommands.new(self)
    self._output_module = XiYuanCLIOutput.new(self)

    -- 注册内置命令
    if options and options.include_builtins then
        self:_register_builtin_commands()
    end

    return self
end

------------------------------------------------------------------------------
-- 命令注册（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:register_command(name, command, alias)
    return self._cmd_module:register_command(name, command, alias)
end

function XiYuanCLI:register(name, command, alias)
    return self._cmd_module:register(name, command, alias)
end

function XiYuanCLI:help()
    return self._cmd_module:get_help_text()
end

function XiYuanCLI:unregister_command(name)
    return self._cmd_module:unregister_command(name)
end

function XiYuanCLI:remove_command(name)
    return self._cmd_module:remove_command(name)
end

function XiYuanCLI:get_command(name)
    return self._cmd_module:get_command(name)
end

function XiYuanCLI:list_commands()
    return self._cmd_module:list_commands()
end

------------------------------------------------------------------------------
-- 内置命令（注册）
------------------------------------------------------------------------------

function XiYuanCLI:_register_builtin_commands()
    self._cmd_module:_register_builtin_commands()
end

------------------------------------------------------------------------------
-- 输出（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:format_output(level, message)
    return self._output_module:format_output(level, message)
end

function XiYuanCLI:print(message, ...)
    return self._output_module:print(message, ...)
end

function XiYuanCLI:print_error(message)
    return self._output_module:print_error(message)
end

function XiYuanCLI:print_warning(message)
    return self._output_module:print_warning(message)
end

function XiYuanCLI:print_success(message)
    return self._output_module:print_success(message)
end

function XiYuanCLI:print_info(message)
    return self._output_module:print_info(message)
end

function XiYuanCLI:print_separator(char)
    return self._output_module:print_separator(char)
end

function XiYuanCLI:print_color(level, message)
    return self._output_module:print_color(level, message)
end

function XiYuanCLI:clear_screen()
    return self._output_module:clear_screen()
end

function XiYuanCLI:clear_output()
    return self._output_module:clear_output()
end

function XiYuanCLI:init()
    return self._output_module:init()
end

function XiYuanCLI:get_title()
    return self._output_module:get_title()
end

function XiYuanCLI:get_output_buffer()
    return self._output_module:get_output_buffer()
end

function XiYuanCLI:get_help_text()
    return self._cmd_module:get_help_text()
end

function XiYuanCLI:get_command_help(command)
    return self._cmd_module:get_command_help(command)
end

function XiYuanCLI:print_line(char)
    return self._output_module:print_line(char)
end

function XiYuanCLI:print_table(headers, rows)
    return self._output_module:print_table(headers, rows)
end

function XiYuanCLI:show_help()
    return self._cmd_module:show_help()
end

function XiYuanCLI:show_command_help(command_name)
    return self._cmd_module:show_command_help(command_name)
end

------------------------------------------------------------------------------
-- 提示和输入（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:prompt(prompt_text)
    return self._output_module:prompt(prompt_text)
end

function XiYuanCLI:password_prompt(prompt_text)
    return self._output_module:password_prompt(prompt_text)
end

function XiYuanCLI:multi_select(prompt_text, options)
    return self._output_module:multi_select(prompt_text, options)
end

function XiYuanCLI:parse_args(args)
    return self._output_module:parse_args(args)
end

------------------------------------------------------------------------------
-- 历史（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:add_history(command)
    return self._cmd_module:add_history(command)
end

function XiYuanCLI:show_history()
    return self._cmd_module:show_history()
end

function XiYuanCLI:get_history(index)
    return self._cmd_module:get_history(index)
end

function XiYuanCLI:add_to_history(command)
    return self._cmd_module:add_to_history(command)
end

function XiYuanCLI:clear_history()
    return self._cmd_module:clear_history()
end

function XiYuanCLI:search_history(query)
    return self._cmd_module:search_history(query)
end

------------------------------------------------------------------------------
-- 命令执行（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:parse_command(input)
    return self._cmd_module:parse_command(input)
end

function XiYuanCLI:execute(input, predefined_args)
    return self._cmd_module:execute(input, predefined_args)
end

function XiYuanCLI:execute_non_interactive(command)
    return self._cmd_module:execute_non_interactive(command)
end

function XiYuanCLI:execute_batch(filepath)
    return self._cmd_module:execute_batch(filepath)
end

------------------------------------------------------------------------------
-- 交互模式（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:run()
    return self._cmd_module:run()
end

function XiYuanCLI:stop()
    return self._cmd_module:stop()
end

------------------------------------------------------------------------------
-- 事件（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:on(event, handler)
    return self._cmd_module:on(event, handler)
end

function XiYuanCLI:emit(event, ...)
    return self._cmd_module:emit(event, ...)
end

function XiYuanCLI:off(event, handler)
    return self._cmd_module:off(event, handler)
end

------------------------------------------------------------------------------
-- UI 组件（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:confirm(message)
    return self._output_module:confirm(message)
end

function XiYuanCLI:show_progress(current, total, message)
    return self._output_module:show_progress(current, total, message)
end

function XiYuanCLI:show_spinner(message)
    return self._output_module:show_spinner(message)
end

function XiYuanCLI:select(prompt, options)
    return self._output_module:select(prompt, options)
end

function XiYuanCLI:create_panel(title)
    return self._output_module:create_panel(title)
end

function XiYuanCLI:create_label(text)
    return self._output_module:create_label(text)
end

------------------------------------------------------------------------------
-- 别名和方法
------------------------------------------------------------------------------

function XiYuanCLI:set_alias(alias, command)
    return self._cmd_module:set_alias(alias, command)
end

function XiYuanCLI:add_autocomplete(command, suggestions)
    return self._cmd_module:add_autocomplete(command, suggestions)
end

function XiYuanCLI:get_autocomplete(command)
    return self._cmd_module:get_autocomplete(command)
end

function XiYuanCLI:set_silent_mode(silent)
    return self._cmd_module:set_silent_mode(silent)
end

function XiYuanCLI:set_verbose_mode(verbose)
    return self._cmd_module:set_verbose_mode(verbose)
end

function XiYuanCLI:get_stats()
    return self._cmd_module:get_stats()
end

function XiYuanCLI:reset_stats()
    return self._cmd_module:reset_stats()
end

function XiYuanCLI:set_color_scheme(scheme)
    return self._cmd_module:set_color_scheme(scheme)
end

function XiYuanCLI:enable_colors()
    return self._cmd_module:enable_colors()
end

function XiYuanCLI:disable_colors()
    return self._cmd_module:disable_colors()
end

function XiYuanCLI:get_error()
    return self._cmd_module:get_error()
end

function XiYuanCLI:clear_error()
    return self._cmd_module:clear_error()
end

function XiYuanCLI:get_config(key)
    return self._cmd_module:get_config(key)
end

function XiYuanCLI:set_config(key, value)
    return self._cmd_module:set_config(key, value)
end

function XiYuanCLI:set_component_property(id, property, value)
    return self._cmd_module:set_component_property(id, property, value)
end

function XiYuanCLI:get_component_property(id, property)
    return self._cmd_module:get_component_property(id, property)
end

function XiYuanCLI:get_version()
    return self._version or "3.1.0"
end

function XiYuanCLI:show_version()
    return self._version or "3.1.0"
end

function XiYuanCLI:show_version()
    return self._cmd_module:show_version()
end

------------------------------------------------------------------------------
-- 主程序入口
------------------------------------------------------------------------------

function XiYuanCLI.main(args)
    local cli = XiYuanCLI.new({
        program_name = "XiYuan CLI",
        version = "3.1.0",
    })

    if #args > 0 then
        local command = table.concat(args, " ")
        local result = cli:execute(command)
        if result then
            print(result)
        end
    else
        cli:run()
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanCLI
