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
--- 创建 CLI 实例 @en Create CLI instance
-- @tparam[opt] table options 配置选项 @en Options
-- @treturn XiYuanCLI CLI 实例 @en CLI instance
function XiYuanCLI.new(options)
    local self = setmetatable({}, XiYuanCLI)

    options = options or {}

    -- 配置
    self._program_name = options.program_name or "xiyan"
    self._version = options.version or "3.3.0"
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

--- 注册命令 @en Register command
-- @tparam string name 命令名 @en Command name
-- @tparam function command 处理函数 @en Handler
-- @tparam[opt] string alias 别名 @en Alias
function XiYuanCLI:register_command(name, command, alias)
    return self._cmd_module:register_command(name, command, alias)
end

function XiYuanCLI:register(name, command, alias)
    return self._cmd_module:register(name, command, alias)
end

--- 显示帮助 @en Show help
function XiYuanCLI:help()
    return self._cmd_module:get_help_text()
end

function XiYuanCLI:unregister_command(name)
    return self._cmd_module:unregister_command(name)
end

function XiYuanCLI:remove_command(name)
    return self._cmd_module:remove_command(name)
end

--- 获取命令 @en Get command by name
-- @tparam string name 命令名 @en Command name
-- @treturn table 命令信息 @en Command info
function XiYuanCLI:get_command(name)
    return self._cmd_module:get_command(name)
end

--- 列出命令 @en List all commands
-- @treturn table 命令列表 @en Command list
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

--- 格式化输出 @en Format output
-- @tparam string level 级别 @en Level
-- @tparam string message 消息 @en Message
-- @treturn string 格式化后的消息 @en Formatted message
function XiYuanCLI:format_output(level, message)
    return self._output_module:format_output(level, message)
end

--- 打印消息 @en Print message
-- @tparam string message 消息 @en Message
-- @param ... 参数 @en Arguments
function XiYuanCLI:print(message, ...)
    return self._output_module:print(message, ...)
end

--- 打印错误 @en Print error message
-- @tparam string message 消息 @en Message
function XiYuanCLI:print_error(message)
    return self._output_module:print_error(message)
end

--- 打印警告 @en Print warning message
-- @tparam string message 消息 @en Message
function XiYuanCLI:print_warning(message)
    return self._output_module:print_warning(message)
end

--- 打印成功 @en Print success message
-- @tparam string message 消息 @en Message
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

--- 清屏 @en Clear screen
function XiYuanCLI:clear_screen()
    return self._output_module:clear_screen()
end

function XiYuanCLI:clear_output()
    return self._output_module:clear_output()
end

function XiYuanCLI:init()
    return self._output_module:init()
end

--- 获取标题 @en Get terminal title
-- @treturn string 标题 @en Title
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

--- 提示输入 @en Prompt for input
-- @tparam string prompt_text 提示文本 @en Prompt text
-- @treturn string 输入内容 @en User input
function XiYuanCLI:prompt(prompt_text)
    return self._output_module:prompt(prompt_text)
end

--- 密码提示 @en Prompt for password
-- @tparam string prompt_text 提示文本 @en Prompt text
-- @treturn string 密码 @en Password
function XiYuanCLI:password_prompt(prompt_text)
    return self._output_module:password_prompt(prompt_text)
end

--- 多选提示 @en Multi-select prompt
-- @tparam string prompt_text 提示文本 @en Prompt text
-- @tparam table options 选项 @en Options
-- @treturn table 选中的选项 @en Selected options
function XiYuanCLI:multi_select(prompt_text, options)
    return self._output_module:multi_select(prompt_text, options)
end

--- 解析参数 @en Parse arguments
-- @tparam table args 参数列表 @en Arguments
-- @treturn table 解析结果 @en Parsed result
function XiYuanCLI:parse_args(args)
    return self._output_module:parse_args(args)
end

------------------------------------------------------------------------------
-- 历史（代理到子模块）
------------------------------------------------------------------------------

--- 添加历史 @en Add to history
-- @tparam string command 命令 @en Command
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

--- 搜索历史 @en Search history
-- @tparam string query 查询 @en Query
-- @treturn table 匹配结果 @en Matching commands
function XiYuanCLI:search_history(query)
    return self._cmd_module:search_history(query)
end

------------------------------------------------------------------------------
-- 命令执行（代理到子模块）
------------------------------------------------------------------------------

function XiYuanCLI:parse_command(input)
    return self._cmd_module:parse_command(input)
end

--- 执行命令 @en Execute command
-- @tparam string input 输入 @en Input
-- @tparam[opt] table predefined_args 预定义参数 @en Predefined args
-- @treturn boolean 是否成功 @en Success
function XiYuanCLI:execute(input, predefined_args)
    return self._cmd_module:execute(input, predefined_args)
end

function XiYuanCLI:execute_non_interactive(command)
    return self._cmd_module:execute_non_interactive(command)
end

--- 批量执行 @en Execute batch file
-- @tparam string filepath 文件路径 @en File path
-- @treturn boolean 是否成功 @en Success
function XiYuanCLI:execute_batch(filepath)
    return self._cmd_module:execute_batch(filepath)
end

------------------------------------------------------------------------------
-- 交互模式（代理到子模块）
------------------------------------------------------------------------------

--- 运行 CLI @en Run CLI loop
function XiYuanCLI:run()
    return self._cmd_module:run()
end

--- 停止 CLI @en Stop CLI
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

--- 确认提示 @en Confirm prompt
-- @tparam string message 消息 @en Message
-- @treturn boolean 是否确认 @en Confirmed
function XiYuanCLI:confirm(message)
    return self._output_module:confirm(message)
end

--- 显示进度 @en Show progress
-- @tparam number current 当前 @en Current
-- @tparam number total 总数 @en Total
-- @tparam[opt] string message 消息 @en Message
function XiYuanCLI:show_progress(current, total, message)
    return self._output_module:show_progress(current, total, message)
end

--- 显示旋转器 @en Show spinner
-- @tparam string message 消息 @en Message
function XiYuanCLI:show_spinner(message)
    return self._output_module:show_spinner(message)
end

--- 选择 @en Select from options
-- @tparam string prompt 提示 @en Prompt
-- @tparam table options 选项 @en Options
-- @treturn mixed 选中的值 @en Selected value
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

function XiYuanCLI:get_alias(alias)
    if not self._cmd_module or not self._cmd_module.get_alias then
        return nil
    end
    return self._cmd_module:get_alias(alias)
end

function XiYuanCLI:list_aliases()
    if not self._cmd_module or not self._cmd_module.list_aliases then
        return {}
    end
    return self._cmd_module:list_aliases()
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

--- 获取版本 @en Get version
-- @treturn string 版本号 @en Version
function XiYuanCLI:get_version()
    return self._version or "3.3.0"
end

--- 显示版本 @en Show version
function XiYuanCLI:show_version()
    local cmd_version = self._cmd_module:show_version()
    return cmd_version or self._version or "3.3.0"
end

------------------------------------------------------------------------------
-- 主程序入口
------------------------------------------------------------------------------

--- CLI 主入口 @en CLI main entry point
-- @tparam table args 参数 @en Arguments
-- @treturn number 退出码 @en Exit code
function XiYuanCLI.main(args)
    local cli = XiYuanCLI.new({
        program_name = "XiYuan CLI",
        version = "3.3.0",
        include_builtins = true,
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
