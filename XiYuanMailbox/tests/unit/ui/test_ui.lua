--[[
test_ui.lua - XiYuan UI Tests

汐源邮箱 - 潮汐之源，连接无限

测试 UI 组件核心功能。
]]

package.path = "./src/?.lua;./src/?/init.lua;" .. package.path

local XiYuanTest = require("xiyan.test.XiYuanTest")
local XiYuanCLI = require("xiyan.ui.cli.XiYuanCLI")
local XiYuanTUI = require("xiyan.ui.tui.XiYuanTUI")
local XiYuanGUI = require("xiyan.ui.gui.XiYuanGUI")

local TestUI = XiYuanTest.new("XiYuanUI")

-- 测试模式下创建 CLI 的辅助函数
local function new_test_cli()
    return XiYuanCLI.new({ test_mode = true, non_interactive = true })
end

------------------------------------------------------------------------------
-- 测试用例 - CLI 组件
------------------------------------------------------------------------------

-- 测试 CLI 创建
TestUI:test("cli new", function(env)
    local cli = new_test_cli()
    env.assert_not_nil(cli)
end)

-- 测试注册命令
TestUI:test("register command", function(env)
    local cli = new_test_cli()

    local ok, err = cli:register_command("test", function(args)
        return "test executed"
    end)

    env.assert_true(ok)
end)

-- 测试获取命令
TestUI:test("get command", function(env)
    local cli = new_test_cli()
    cli:register_command("test", function() end)

    local cmd = cli:get_command("test")
    env.assert_not_nil(cmd)
end)

-- 测试列出命令
TestUI:test("list commands", function(env)
    local cli = new_test_cli()
    cli:register_command("cmd1", function() end)
    cli:register_command("cmd2", function() end)

    local cmds = cli:list_commands()
    env.assert_eq(#cmds, 2)
end)

-- 测试移除命令
TestUI:test("remove command", function(env)
    local cli = new_test_cli()
    cli:register_command("test", function() end)

    local ok = cli:remove_command("test")
    env.assert_true(ok)
end)

-- 测试执行命令
TestUI:test("execute command", function(env)
    local cli = new_test_cli()
    cli:register_command("greet", function(args)
        return "Hello, " .. (args[1] or "World") .. "!"
    end)

    local result, err = cli:execute("greet", { "Alice" })
    env.assert_true(result:match("Alice") ~= nil)
end)

-- 测试命令历史
TestUI:test("add to history", function(env)
    local cli = new_test_cli()

    cli:add_to_history("command1")
    cli:add_to_history("command2")

    local history = cli:get_history()
    env.assert_eq(#history, 2)
end)

-- 测试搜索历史
TestUI:test("search history", function(env)
    local cli = new_test_cli()
    cli:add_to_history("test command")
    cli:add_to_history("another test")

    local results = cli:search_history("test")
    env.assert_eq(#results, 2)
end)

-- 测试清除历史
TestUI:test("clear history", function(env)
    local cli = new_test_cli()
    cli:add_to_history("cmd1")
    cli:add_to_history("cmd2")

    cli:clear_history()
    local history = cli:get_history()
    env.assert_eq(#history, 0)
end)

-- 测试输出
TestUI:test("print output", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print("Test output")
    env.assert_true(ok)
end)

-- 测试错误输出
TestUI:test("print error", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print_error("Test error")
    env.assert_true(ok)
end)

-- 测试警告输出
TestUI:test("print warning", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print_warning("Test warning")
    env.assert_true(ok)
end)

-- 测试成功输出
TestUI:test("print success", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print_success("Success!")
    env.assert_true(ok)
end)

-- 测试信息输出
TestUI:test("print info", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print_info("Info message")
    env.assert_true(ok)
end)

-- 测试表格输出
TestUI:test("print table", function(env)
    local cli = new_test_cli()

    local data = {
        { name = "Alice", age = 30 },
        { name = "Bob", age = 25 },
    }

    local ok, err = cli:print_table(data)
    env.assert_true(ok)
end)

-- 测试分隔线
TestUI:test("print separator", function(env)
    local cli = new_test_cli()

    local ok, err = cli:print_separator()
    env.assert_true(ok)
end)

-- 测试进度条
TestUI:test("show progress", function(env)
    local cli = new_test_cli()

    local ok, err = cli:show_progress(50, 100)
    env.assert_true(ok)
end)

-- 测试加载动画
TestUI:test("show spinner", function(env)
    local cli = new_test_cli()

    local ok, err = cli:show_spinner("Loading...")
    env.assert_true(ok)
end)

-- 测试确认提示
TestUI:test("confirm prompt", function(env)
    local cli = new_test_cli()

    local ok, err = cli:confirm("Continue?")
    env.assert_not_nil(ok)
end)

-- 测试输入提示
TestUI:test("input prompt", function(env)
    local cli = new_test_cli()

    local ok, err = cli:prompt("Enter name:")
    env.assert_not_nil(ok)
end)

-- 测试密码提示
TestUI:test("password prompt", function(env)
    local cli = new_test_cli()

    local ok, err = cli:password_prompt("Enter password:")
    env.assert_not_nil(ok)
end)

-- 测试选择提示
TestUI:test("select prompt", function(env)
    local cli = new_test_cli()

    local options = { "Option A", "Option B", "Option C" }
    local ok, err = cli:select("Choose one:", options)
    env.assert_not_nil(ok)
end)

-- 测试多选提示
TestUI:test("multi select prompt", function(env)
    local cli = new_test_cli()

    local options = { "Option A", "Option B", "Option C" }
    local ok, err = cli:multi_select("Choose multiple:", options)
    env.assert_not_nil(ok)
end)

-- 测试自动补全
TestUI:test("add autocomplete", function(env)
    local cli = new_test_cli()
    cli:register_command("test", function() end)

    local ok, err = cli:add_autocomplete("test", { "arg1", "arg2" })
    env.assert_true(ok)
end)

-- 测试获取自动补全
TestUI:test("get autocomplete", function(env)
    local cli = new_test_cli()
    cli:add_autocomplete("test", { "arg1" })

    local suggestions = cli:get_autocomplete("test")
    env.assert_not_nil(suggestions)
end)

-- 测试设置别名
TestUI:test("set alias", function(env)
    local cli = new_test_cli()
    cli:register_command("test", function() end)

    local ok, err = cli:set_alias("t", "test")
    env.assert_true(ok)
end)

-- 测试获取别名
TestUI:test("get alias", function(env)
    local cli = new_test_cli()
    cli:set_alias("g", "greet")

    local alias = cli:get_alias("g")
    env.assert_eq(alias, "greet")
end)

-- 测试解析参数
TestUI:test("parse args", function(env)
    local cli = new_test_cli()

    local args = cli:parse_args({ "--name=John", "--age=30", "extra" })
    env.assert_not_nil(args.name)
    env.assert_not_nil(args.age)
end)

-- 测试获取帮助
TestUI:test("get help", function(env)
    local cli = new_test_cli()
    cli:register_command("test", function() end)

    local help = cli:get_help("test")
    env.assert_not_nil(help)
end)

-- 测试显示帮助
TestUI:test("show help", function(env)
    local cli = new_test_cli()

    local ok, err = cli:show_help()
    env.assert_true(ok)
end)

-- 测试显示版本
TestUI:test("show version", function(env)
    local cli = new_test_cli()

    local ok, err = cli:show_version()
    env.assert_true(ok)
end)

-- 测试设置配色方案
TestUI:test("set color scheme", function(env)
    local cli = new_test_cli()

    local ok, err = cli:set_color_scheme("dark")
    env.assert_true(ok)
end)

-- 测试启用颜色
TestUI:test("enable colors", function(env)
    local cli = new_test_cli()

    local ok, err = cli:enable_colors()
    env.assert_true(ok)
end)

-- 测试禁用颜色
TestUI:test("disable colors", function(env)
    local cli = new_test_cli()

    local ok, err = cli:disable_colors()
    env.assert_true(ok)
end)

-- 测试设置静默模式
TestUI:test("set silent mode", function(env)
    local cli = new_test_cli()

    local ok, err = cli:set_silent_mode(true)
    env.assert_true(ok)
end)

-- 测试设置详细模式
TestUI:test("set verbose mode", function(env)
    local cli = new_test_cli()

    local ok, err = cli:set_verbose_mode(true)
    env.assert_true(ok)
end)

-- 测试获取统计
TestUI:test("get stats", function(env)
    local cli = new_test_cli()

    local stats = cli:get_stats()
    env.assert_not_nil(stats)
end)

-- 测试重置统计
TestUI:test("reset stats", function(env)
    local cli = new_test_cli()

    cli:reset_stats()
    local stats = cli:get_stats()
    env.assert_not_nil(stats)
end)

------------------------------------------------------------------------------
-- 测试用例 - TUI 组件
------------------------------------------------------------------------------

-- 测试 TUI 创建
TestUI:test("tui new", function(env)
    local tui = XiYuanTUI.new()
    env.assert_not_nil(tui)
end)

-- 测试初始化
TestUI:test("tui init", function(env)
    local tui = XiYuanTUI.new()
    local ok, err = tui:init()

    env.assert_true(ok)
end)

-- 测试创建标签
TestUI:test("create label", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_label("Hello")
    env.assert_true(ok)
end)

-- 测试创建按钮
TestUI:test("create button", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_button("Click Me")
    env.assert_true(ok)
end)

-- 测试创建输入框
TestUI:test("create input", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_input("Enter text:")
    env.assert_true(ok)
end)

-- 测试创建列表
TestUI:test("create list", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_list({ "Item 1", "Item 2" })
    env.assert_true(ok)
end)

-- 测试创建表格
TestUI:test("create table", function(env)
    local tui = XiYuanTUI.new()

    local data = {
        headers = { "Name", "Age" },
        rows = {
            { "Alice", "30" },
            { "Bob", "25" },
        },
    }

    local ok, id = tui:create_table(data)
    env.assert_true(ok)
end)

-- 测试创建面板
TestUI:test("create panel", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_panel("My Panel")
    env.assert_true(ok)
end)

-- 测试创建窗口
TestUI:test("create window", function(env)
    local tui = XiYuanTUI.new()

    local ok, id = tui:create_window("My Window", 80, 24)
    env.assert_true(ok)
end)

-- 测试创建菜单
TestUI:test("create menu", function(env)
    local tui = XiYuanTUI.new()

    local items = {
        { label = "File", action = function() end },
        { label = "Edit", action = function() end },
    }

    local ok, id = tui:create_menu(items)
    env.assert_true(ok)
end)

-- 测试获取组件
TestUI:test("get component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local comp = tui:get_component(id)
    env.assert_not_nil(comp)
end)

-- 测试移除组件
TestUI:test("remove component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:remove_component(id)
    env.assert_true(ok)
end)

-- 测试列出组件
TestUI:test("list components", function(env)
    local tui = XiYuanTUI.new()
    tui:create_label("Label 1")
    tui:create_button("Button 1")

    local comps = tui:list_components()
    env.assert_true(#comps >= 2)
end)

-- 测试获取组件类型
TestUI:test("get component type", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local type_ = tui:get_component_type(id)
    env.assert_eq(type_, "label")
end)

-- 测试设置组件属性
TestUI:test("set component property", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:set_property(id, "text", "New Text")
    env.assert_true(ok)
end)

-- 测试获取组件属性
TestUI:test("get component property", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local value = tui:get_property(id, "text")
    env.assert_eq(value, "Test")
end)

-- 测试设置位置
TestUI:test("set position", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:set_position(id, 10, 5)
    env.assert_true(ok)
end)

-- 测试获取位置
TestUI:test("get position", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")
    tui:set_position(id, 10, 5)

    local pos = tui:get_position(id)
    env.assert_eq(pos.x, 10)
    env.assert_eq(pos.y, 5)
end)

-- 测试设置尺寸
TestUI:test("set size", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:set_size(id, 80, 24)
    env.assert_true(ok)
end)

-- 测试获取尺寸
TestUI:test("get size", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")
    tui:set_size(id, 80, 24)

    local size = tui:get_size(id)
    env.assert_eq(size.width, 80)
    env.assert_eq(size.height, 24)
end)

-- 测试显示组件
TestUI:test("show component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:show(id)
    env.assert_true(ok)
end)

-- 测试隐藏组件
TestUI:test("hide component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:hide(id)
    env.assert_true(ok)
end)

-- 测试启用组件
TestUI:test("enable component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:enable(id)
    env.assert_true(ok)
end)

-- 测试禁用组件
TestUI:test("disable component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_label("Test")

    local ok = tui:disable(id)
    env.assert_true(ok)
end)

-- 测试获取焦点
TestUI:test("focus component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_input("Test")

    local ok = tui:focus(id)
    env.assert_true(ok)
end)

-- 测试失去焦点
TestUI:test("unfocus component", function(env)
    local tui = XiYuanTUI.new()
    local _, id = tui:create_input("Test")
    tui:focus(id)

    local ok = tui:unfocus(id)
    env.assert_true(ok)
end)

-- 测试渲染
TestUI:test("render", function(env)
    local tui = XiYuanTUI.new()
    tui:init()
    tui:create_label("Test")

    local ok, err = tui:render()
    env.assert_true(ok)
end)

-- 测试渲染组件
TestUI:test("render component", function(env)
    local tui = XiYuanTUI.new()
    tui:init()
    local _, id = tui:create_label("Test")

    local output = tui:render_component(id)
    env.assert_not_nil(output)
end)

-- 测试事件处理
TestUI:test("on event", function(env)
    local tui = XiYuanTUI.new()
    tui:init()

    local ok, err = tui:on("keypress", function(key)
        return key
    end)
    env.assert_true(ok)
end)

-- 测试触发事件
TestUI:test("emit event", function(env)
    local tui = XiYuanTUI.new()
    tui:init()

    local ok, err = tui:emit("test_event", { data = "test" })
    env.assert_true(ok)
end)

-- 测试清理事件
TestUI:test("off event", function(env)
    local tui = XiYuanTUI.new()
    tui:init()
    tui:on("keypress", function() end)

    local ok = tui:off("keypress")
    env.assert_true(ok)
end)

-- 测试获取主题
TestUI:test("get theme", function(env)
    local tui = XiYuanTUI.new()

    local theme = tui:get_theme()
    env.assert_not_nil(theme)
end)

-- 测试设置主题
TestUI:test("set theme", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:set_theme("dark")
    env.assert_true(ok)
end)

-- 测试获取终端大小
TestUI:test("get terminal size", function(env)
    local tui = XiYuanTUI.new()

    local size = tui:get_terminal_size()
    env.assert_not_nil(size)
    env.assert_true(size.width > 0)
    env.assert_true(size.height > 0)
end)

-- 测试清除屏幕
TestUI:test("clear screen", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:clear_screen()
    env.assert_true(ok)
end)

-- 测试移动光标
TestUI:test("move cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:move_cursor(10, 5)
    env.assert_true(ok)
end)

-- 测试重置光标
TestUI:test("reset cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:reset_cursor()
    env.assert_true(ok)
end)

-- 测试保存光标位置
TestUI:test("save cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:save_cursor()
    env.assert_true(ok)
end)

-- 测试恢复光标位置
TestUI:test("restore cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:restore_cursor()
    env.assert_true(ok)
end)

-- 测试隐藏光标
TestUI:test("hide cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:hide_cursor()
    env.assert_true(ok)
end)

-- 测试显示光标
TestUI:test("show cursor", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:show_cursor()
    env.assert_true(ok)
end)

-- 测试设置标题
TestUI:test("set title", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:set_title("My App")
    env.assert_true(ok)
end)

-- 测试刷新
TestUI:test("refresh", function(env)
    local tui = XiYuanTUI.new()
    tui:init()

    local ok, err = tui:refresh()
    env.assert_true(ok)
end)

-- 测试暂停
TestUI:test("pause", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:pause()
    env.assert_true(ok)
end)

-- 测试关闭
TestUI:test("close", function(env)
    local tui = XiYuanTUI.new()

    local ok, err = tui:close()
    env.assert_true(ok)
end)

------------------------------------------------------------------------------
-- 测试用例 - GUI 组件
------------------------------------------------------------------------------

-- 测试 GUI 创建
TestUI:test("gui new", function(env)
    local gui = XiYuanGUI.new()
    env.assert_not_nil(gui)
end)

-- 测试初始化
TestUI:test("gui init", function(env)
    local gui = XiYuanGUI.new()
    local ok, err = gui:init()

    env.assert_true(ok)
end)

-- 测试创建容器
TestUI:test("create container", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_container("main")
    env.assert_true(ok)
end)

-- 测试创建文本
TestUI:test("create text", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_text("Hello World")
    env.assert_true(ok)
end)

-- 测试创建输入
TestUI:test("create gui input", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_input({
        placeholder = "Enter text...",
        type = "text",
    })
    env.assert_true(ok)
end)

-- 测试创建按钮
TestUI:test("create gui button", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_button({
        label = "Click Me",
        variant = "primary",
    })
    env.assert_true(ok)
end)

-- 测试创建列表
TestUI:test("create gui list", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_list({
        items = { "Item 1", "Item 2", "Item 3" },
    })
    env.assert_true(ok)
end)

-- 测试创建卡片
TestUI:test("create card", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_card({
        title = "Card Title",
        content = "Card content here",
    })
    env.assert_true(ok)
end)

-- 测试创建模态框
TestUI:test("create modal", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_modal({
        title = "Confirm",
        content = "Are you sure?",
    })
    env.assert_true(ok)
end)

-- 测试创建标签页
TestUI:test("create tabs", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_tabs({
        tabs = {
            { id = "tab1", label = "Tab 1" },
            { id = "tab2", label = "Tab 2" },
        },
    })
    env.assert_true(ok)
end)

-- 测试创建表格
TestUI:test("create gui table", function(env)
    local gui = XiYuanGUI.new()

    local ok, id = gui:create_table({
        columns = {
            { key = "name", label = "Name" },
            { key = "age", label = "Age" },
        },
        data = {
            { name = "Alice", age = 30 },
            { name = "Bob", age = 25 },
        },
    })
    env.assert_true(ok)
end)

-- 测试设置属性
TestUI:test("set gui property", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:set_property(id, "color", "red")
    env.assert_true(ok)
end)

-- 测试获取属性
TestUI:test("get gui property", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local value = gui:get_property(id, "text")
    env.assert_eq(value, "Test")
end)

-- 测试添加类
TestUI:test("add class", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:add_class(id, "custom-class")
    env.assert_true(ok)
end)

-- 测试移除类
TestUI:test("remove class", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")
    gui:add_class(id, "custom")

    local ok = gui:remove_class(id, "custom")
    env.assert_true(ok)
end)

-- 测试添加样式
TestUI:test("add style", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:add_style(id, { color = "blue", fontSize = "14px" })
    env.assert_true(ok)
end)

-- 测试移除样式
TestUI:test("remove style", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")
    gui:add_style(id, { color = "red" })

    local ok = gui:remove_style(id, "color")
    env.assert_true(ok)
end)

-- 测试设置数据
TestUI:test("set data", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:set_data(id, { custom = "data" })
    env.assert_true(ok)
end)

-- 测试获取数据
TestUI:test("get data", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")
    gui:set_data(id, { value = 42 })

    local data = gui:get_data(id)
    env.assert_eq(data.value, 42)
end)

-- 测试事件处理
TestUI:test("gui on event", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local ok, err = gui:on("click", function(event)
        return event
    end)
    env.assert_true(ok)
end)

-- 测试触发事件
TestUI:test("gui emit event", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local ok, err = gui:emit("custom_event", { data = "test" })
    env.assert_true(ok)
end)

-- 测试清理事件
TestUI:test("gui off event", function(env)
    local gui = XiYuanGUI.new()
    gui:init()
    gui:on("click", function() end)

    local ok = gui:off("click")
    env.assert_true(ok)
end)

-- 测试显示
TestUI:test("gui show", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:show(id)
    env.assert_true(ok)
end)

-- 测试隐藏
TestUI:test("gui hide", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local ok = gui:hide(id)
    env.assert_true(ok)
end)

-- 测试渲染 HTML
TestUI:test("render html", function(env)
    local gui = XiYuanGUI.new()
    gui:create_container("app")
    gui:create_text("Hello")

    local html = gui:render_html()
    env.assert_not_nil(html)
    env.assert_true(html:match("Hello") ~= nil)
end)

-- 测试渲染组件
TestUI:test("render component html", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test Component")

    local html = gui:render_component_html(id)
    env.assert_not_nil(html)
end)

-- 测试获取组件
TestUI:test("get gui component", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")

    local comp = gui:get_component(id)
    env.assert_not_nil(comp)
end)

-- 测试获取组件树
TestUI:test("get component tree", function(env)
    local gui = XiYuanGUI.new()
    gui:create_container("root")
    gui:create_text("Child")

    local tree = gui:get_component_tree()
    env.assert_not_nil(tree)
end)

-- 测试查询选择器
TestUI:test("query selector", function(env)
    local gui = XiYuanGUI.new()
    gui:create_text("Test")
    gui:add_class(1, "target")

    local ids = gui:query_selector(".target")
    env.assert_not_nil(ids)
end)

-- 测试查询选择器All
TestUI:test("query selector all", function(env)
    local gui = XiYuanGUI.new()
    gui:create_text("Item 1")
    gui:create_text("Item 2")
    gui:add_class(1, "item")
    gui:add_class(2, "item")

    local ids = gui:query_selector_all(".item")
    env.assert_eq(#ids, 2)
end)

-- 测试查找组件
TestUI:test("find by type", function(env)
    local gui = XiYuanGUI.new()
    gui:create_text("Test")
    gui:create_button("Click")

    local ids = gui:find_by_type("text")
    env.assert_true(#ids >= 1)
end)

-- 测试查找组件by文本
TestUI:test("find by text", function(env)
    local gui = XiYuanGUI.new()
    gui:create_text("Unique Text Here")

    local id = gui:find_by_text("Unique Text Here")
    env.assert_not_nil(id)
end)

-- 测试查找组件by属性
TestUI:test("find by attribute", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_text("Test")
    gui:set_property(id, "data-id", "special")

    local found = gui:find_by_attribute("data-id", "special")
    env.assert_not_nil(found)
end)

-- 测试获取焦点
TestUI:test("gui focus", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_input({ type = "text" })

    local ok = gui:focus(id)
    env.assert_true(ok)
end)

-- 测试失去焦点
TestUI:test("gui blur", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_input({ type = "text" })
    gui:focus(id)

    local ok = gui:blur(id)
    env.assert_true(ok)
end)

-- 测试更新
TestUI:test("update", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local ok, err = gui:update()
    env.assert_true(ok)
end)

-- 测试重绘
TestUI:test("redraw", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local ok, err = gui:redraw()
    env.assert_true(ok)
end)

-- 测试调度更新
TestUI:test("schedule update", function(env)
    local gui = XiYuanGUI.new()

    local ok, err = gui:schedule_update(100)
    env.assert_true(ok)
end)

-- 测试取消更新
TestUI:test("cancel update", function(env)
    local gui = XiYuanGUI.new()
    gui:schedule_update(100)

    local ok = gui:cancel_update()
    env.assert_true(ok)
end)

-- 测试挂载
TestUI:test("mount", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local ok, err = gui:mount("app")
    env.assert_true(ok)
end)

-- 测试卸载
TestUI:test("unmount", function(env)
    local gui = XiYuanGUI.new()
    gui:mount("app")

    local ok, err = gui:unmount()
    env.assert_true(ok)
end)

-- 测试获取根组件
TestUI:test("get root", function(env)
    local gui = XiYuanGUI.new()
    gui:init()

    local root = gui:get_root()
    env.assert_not_nil(root)
end)

-- 测试设置根组件
TestUI:test("set root", function(env)
    local gui = XiYuanGUI.new()
    local _, id = gui:create_container("new-root")

    local ok = gui:set_root(id)
    env.assert_true(ok)
end)

-- 测试关闭 GUI
TestUI:test("close gui", function(env)
    local gui = XiYuanGUI.new()

    local ok, err = gui:close()
    env.assert_true(ok)
end)

TestUI:run()
return TestUI
