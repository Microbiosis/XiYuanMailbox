--[[
  xiyuan_tui/component/init.lua - TUI UI 组件模块

  提供各种 TUI 组件
]]

local Component = {
    Button = require("src.tui.xiyuan_tui.component.button"),
    Label = require("src.tui.xiyuan_tui.component.label"),
}

-- 工厂函数
function Component.button(config)
    return Component.Button.new(config)
end

function Component.label(config)
    return Component.Label.new(config)
end

return Component
