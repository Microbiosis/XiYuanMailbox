--[[
  xiyuan_desktop/layout/vbox.lua - VBox 垂直布局

  垂直盒子布局的便捷封装
]]

local VBox = {}
VBox.__index = VBox

-- 继承自 BoxLayout
setmetatable(VBox, { __index = require("src.tui.desktop.xiyuan_desktop.layout.box") })

-- 创建 VBox
function VBox.new(config)
    config = config or {}
    config.direction = "vertical"
    return setmetatable(require("src.tui.desktop.xiyuan_desktop.layout.box").new(config), VBox)
end

-- 添加子元素
function VBox:add(child, options)
    options = options or {}
    return require("src.tui.desktop.xiyuan_desktop.layout.box").add(self, child, options)
end

-- 移除子元素
function VBox:remove(child)
    return require("src.tui.desktop.xiyuan_desktop.layout.box").remove(self, child)
end

return VBox
