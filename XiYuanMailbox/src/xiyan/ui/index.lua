--[[
ui/index.lua - XiYuan Mailbox UI 模块索引

汐源邮箱 - 潮汐之源，连接无限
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
        end
    end,
})

return M
