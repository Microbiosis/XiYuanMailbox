--[[
ui/index.lua - XiYuan Mailbox UI 模块索引

汐源邮箱 - 潮汐之源，连接无限

所有 UI 模块的统一导出点。
]]

local M = {}

-- 延迟加载 UI 模块
setmetatable(M, {
    __index = function(self, key)
        if key == "GUI" then
            return require("xiyan.ui.XiYuanGUIApp")
        elseif key == "TUI" then
            return require("xiyan.ui.XiYuanTUIApp")
        elseif key == "CLI" then
            return require("xiyan.ui.XiYuanCLI")
        elseif key == "Theme" then
            return require("xiyan.ui.XiYuanTheme")
        elseif key == "Editor" then
            return require("xiyan.ui.XiYuanEditor")
        elseif key == "Notify" then
            return require("xiyan.ui.XiYuanNotify")
        end
    end,
})

-- 便捷访问
function M.get_gui()
    return require("xiyan.ui.XiYuanGUIApp")
end

function M.get_tui()
    return require("xiyan.ui.XiYuanTUIApp")
end

function M.get_cli()
    return require("xiyan.ui.XiYuanCLI")
end

function M.get_theme()
    return require("xiyan.ui.XiYuanTheme")
end

function M.get_editor()
    return require("xiyan.ui.XiYuanEditor")
end

function M.get_notify()
    return require("xiyan.ui.XiYuanNotify")
end

return M
