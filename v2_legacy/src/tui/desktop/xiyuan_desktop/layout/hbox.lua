--[[
  xiyuan_desktop/layout/hbox.lua - HBox 水平布局

  水平盒子布局的便捷封装
]]

local HBox = {}
HBox.__index = HBox

-- 继承自 BoxLayout
setmetatable(HBox, { __index = require("src.tui.desktop.xiyuan_desktop.layout.box") })

-- 创建 HBox
function HBox.new(config)
    config = config or {}
    config.direction = "horizontal"
    return setmetatable(require("src.tui.desktop.xiyuan_desktop.layout.box").new(config), HBox)
end

-- 添加子元素
function HBox:add(child, options)
    options = options or {}
    return require("src.tui.desktop.xiyuan_desktop.layout.box").add(self, child, options)
end

-- 移除子元素
function HBox:remove(child)
    return require("src.tui.desktop.xiyuan_desktop.layout.box").remove(self, child)
end

return HBox
