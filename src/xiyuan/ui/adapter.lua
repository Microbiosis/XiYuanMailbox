--[[
    UI 统一入口 / UI Unified Entry Point
    三端统一接口：CLI / TUI / GUI

    规范:
    - 缩进: 4 空格
    - 返回格式: 统一
]]

local _M = {
    _VERSION = "v1.0.0",
    MODE = {
        CLI = "cli",
        TUI = "tui",
        GUI = "gui",
    },
    COLOR = {
        RESET = 0,
        BLACK = 30,
        RED = 31,
        GREEN = 32,
        YELLOW = 33,
        BLUE = 34,
        MAGENTA = 35,
        CYAN = 36,
        WHITE = 37,
    },
    STYLE = {
        NORMAL = 0,
        BOLD = 1,
        DIM = 2,
        ITALIC = 3,
        UNDERLINE = 4,
    },
}

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------
local state = {
    mode = _M.MODE.CLI,
    theme = "light",
    initialized = false,
    cli = nil,
    tui = nil,
    gui = nil,
}

--------------------------------------------------------------------------------
-- 内部加载器
--------------------------------------------------------------------------------
local function load_cli()
    if not state.cli then
        state.cli = require("xiyuan.cli")
        state.cli.init({theme = state.theme})
    end
    return state.cli
end

local function load_tui()
    if not state.tui then
        state.tui = require("xiyuan.cli.tui")
    end
    return state.tui
end

local function load_gui()
    if not state.gui then
        state.gui = require("xiyuan.gui")
    end
    return state.gui
end

--------------------------------------------------------------------------------
-- 初始化
--------------------------------------------------------------------------------
function _M.init(options)
    options = options or {}
    state.mode = options.mode or _M.MODE.CLI
    state.theme = options.theme or "light"
    state.initialized = true
    return true
end

--------------------------------------------------------------------------------
-- 模式控制
--------------------------------------------------------------------------------
function _M.set_mode(mode)
    state.mode = mode
end

function _M.get_mode()
    return state.mode
end

--------------------------------------------------------------------------------
-- 主题控制
--------------------------------------------------------------------------------
function _M.set_theme(theme)
    state.theme = theme
    if state.cli then state.cli.theme = theme end
    if state.gui then state.gui.set_theme(theme) end
end

function _M.get_theme()
    return state.theme
end

function _M.toggle_theme()
    state.theme = state.theme == "dark" and "light" or "dark"
    _M.set_theme(state.theme)
end

--------------------------------------------------------------------------------
-- 输出接口 (统一)
--------------------------------------------------------------------------------
function _M.print(text, opts)
    local cli = load_cli()
    if cli.print then return cli.print(text, opts) end
    print(text)
end

function _M.success(text)
    load_cli().success(text)
end

function _M.error(text)
    load_cli().error(text)
end

function _M.warning(text)
    load_cli().warning(text)
end

function _M.info(text)
    load_cli().info(text)
end

function _M.step(text)
    load_cli().step(text)
end

--------------------------------------------------------------------------------
-- 格式化接口
--------------------------------------------------------------------------------
function _M.sep(char, len)
    load_cli().sep(char, len)
end

function _M.sep2()
    load_cli().sep2()
end

function _M.kv(items)
    load_cli().kv(items)
end

function _M.table(data, headers)
    load_cli().table(data, headers)
end

function _M.bar(data, max_width)
    load_cli().bar(data, max_width)
end

--------------------------------------------------------------------------------
-- 交互接口 (统一)
--------------------------------------------------------------------------------
function _M.input(prompt, default)
    return load_cli().input(prompt, default)
end

function _M.password(prompt)
    return load_cli().password(prompt)
end

function _M.confirm(prompt, default)
    return load_cli().confirm(prompt, default)
end

function _M.select(prompt, items, default)
    return load_cli().select(prompt, items, default)
end

--------------------------------------------------------------------------------
-- 进度接口 (统一)
--------------------------------------------------------------------------------
function _M.spinner_start(msg)
    load_cli().spinner_start(msg)
end

function _M.spinner_update()
    load_cli().spinner_update()
end

function _M.spinner_done(msg)
    load_cli().spinner_done(msg)
end

function _M.spinner_fail(msg)
    load_cli().spinner_fail(msg)
end

--------------------------------------------------------------------------------
-- 终端控制 (统一)
--------------------------------------------------------------------------------
function _M.clear()
    load_cli().clear()
end

function _M.exit(code)
    load_cli().exit(code)
end

function _M.exit_error(msg, code)
    load_cli().exit_error(msg, code)
end

function _M.term_size()
    return load_cli().term_size()
end

function _M.truncate(str, max_len)
    return load_cli().truncate(str, max_len)
end

--------------------------------------------------------------------------------
-- TUI 专用接口
--------------------------------------------------------------------------------
function _M.tui_header(title, width)
    load_tui().header(title, width)
end

function _M.tui_sidebar(folders, current, width)
    load_tui().sidebar(folders, current, width)
end

function _M.tui_email_list(emails, current, width)
    load_tui().email_list(emails, current, width)
end

function _M.tui_email_view(email, width)
    load_tui().email_view(email, width)
end

function _M.tui_status_bar(info, width)
    load_tui().status_bar(info, width)
end

function _M.tui_compose(draft)
    load_tui().compose(draft)
end

function _M.tui_menu(title, items)
    load_tui().menu(title, items)
end

--------------------------------------------------------------------------------
-- GUI 专用接口
--------------------------------------------------------------------------------
function _M.gui_render()
    return load_gui().render()
end

function _M.gui_load_emails(folder, emails)
    load_gui().load_emails(folder, emails)
end

function _M.gui_load_demo_data()
    load_gui().load_demo_data()
end

--------------------------------------------------------------------------------
-- 邮件组件 (统一)
--------------------------------------------------------------------------------
function _M.render_email_list(emails, current)
    if state.mode == _M.MODE.TUI then
        return load_tui().email_list(emails, current)
    elseif state.mode == _M.MODE.GUI then
        return load_gui().render()
    else
        return load_cli().table(emails)
    end
end

function _M.render_email_view(email)
    if state.mode == _M.MODE.TUI then
        return load_tui().email_view(email)
    elseif state.mode == _M.MODE.GUI then
        return load_gui().render()
    else
        return email.body or ""
    end
end

function _M.render_sidebar(folders, current)
    if state.mode == _M.MODE.TUI then
        return load_tui().sidebar(folders, current)
    else
        local data = {}
        for i, f in ipairs(folders) do
            table.insert(data, {f.name, f.count or 0, f.unread and "●" or ""})
        end
        return load_cli().table(data, {"Folder", "Count", "Unread"})
    end
end

--------------------------------------------------------------------------------
-- 颜色接口
--------------------------------------------------------------------------------
function _M.colorize(text, fg, bg, style)
    local cli = load_cli()
    if cli.colorize then return cli.colorize(text, fg, bg, style) end
    return text
end

--------------------------------------------------------------------------------
-- 状态
--------------------------------------------------------------------------------
function _M.status()
    return {
        mode = state.mode,
        theme = state.theme,
        initialized = state.initialized,
    }
end

return _M
