--[[
XiYuan UI Layer - UI 层模块索引

汐源邮箱 - 潮汐之源，连接无限

导出所有 UI 层模块。
]]

------------------------------------------------------------------------------
-- 延迟加载 UI 层模块
------------------------------------------------------------------------------

local _ui_modules = {
    GUIApp = "xiyan.ui.XiYuanGUIApp",
    TUIApp = "xiyan.ui.XiYuanTUIApp",
    CLI = "xiyan.ui.cli.XiYuanCLI",
    Theme = "xiyan.ui.theme.XiYuanTheme",
    ThemeEditor = "xiyan.ui.theme.XiYuanThemeEditor",
    Editor = "xiyan.ui.XiYuanEditor",
    Notify = "xiyan.ui.notify.XiYuanNotify",
    NotifyDesktop = "xiyan.ui.notify.XiYuanNotifyDesktop",
    NotifyTemplates = "xiyan.ui.notify.XiYuanNotifyTemplates",
    NotifyTypes = "xiyan.ui.notify.XiYuanNotifyTypes",
    GUI = "xiyan.ui.gui.XiYuanGUI",
    TUI = "xiyan.ui.XiYuanTUI",
}

local _cache = {}

--- 加载模块 @en Load
-- @function load @en Load
-- @tparam string name 模块名 @en Load
-- @treturn any 模块 @en Load
local function load(name)
    if _cache[name] then
        return _cache[name]
    end

    local module_name = _ui_modules[name]
    if not module_name then
        return nil, "module not found: " .. name
    end

    local ok, module = pcall(require, module_name)
    if not ok then
        return nil, module
    end

    _cache[name] = module
    return module
end

--- 批量加载
-- @function require_all
-- @return table 所有模块
local function require_all()
    local result = {}
    for name in pairs(_ui_modules) do
        result[name] = load(name)
    end
    return result
end

--- 获取所有模块名
-- @function list
-- @return table 模块名列表
local function list()
    local result = {}
    for name in pairs(_ui_modules) do
        table.insert(result, name)
    end
    return result
end

------------------------------------------------------------------------------
-- UI 层接口
------------------------------------------------------------------------------

return {
    -- 模块加载
    load = load,
    require_all = require_all,
    list = list,

    -- UI 模块
    GUIApp = setmetatable({}, {
        __call = function()
            return load("GUIApp")
        end,
    }),
    TUIApp = setmetatable({}, {
        __call = function()
            return load("TUIApp")
        end,
    }),
    CLI = setmetatable({}, {
        __call = function()
            return load("CLI")
        end,
    }),
    Theme = setmetatable({}, {
        __call = function()
            return load("Theme")
        end,
    }),
    ThemeEditor = setmetatable({}, {
        __call = function()
            return load("ThemeEditor")
        end,
    }),
    Editor = setmetatable({}, {
        __call = function()
            return load("Editor")
        end,
    }),
    Notify = setmetatable({}, {
        __call = function()
            return load("Notify")
        end,
    }),
    NotifyDesktop = setmetatable({}, {
        __call = function()
            return load("NotifyDesktop")
        end,
    }),
    NotifyTemplates = setmetatable({}, {
        __call = function()
            return load("NotifyTemplates")
        end,
    }),
    NotifyTypes = setmetatable({}, {
        __call = function()
            return load("NotifyTypes")
        end,
    }),
    GUI = setmetatable({}, {
        __call = function()
            return load("GUI")
        end,
    }),
    TUI = setmetatable({}, {
        __call = function()
            return load("TUI")
        end,
    }),
}
