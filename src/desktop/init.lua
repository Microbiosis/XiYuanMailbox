--[[
  xiyuan_desktop/init.lua - Desktop 桌面模块入口

  提供桌面应用组件
]]

local Desktop = {
    Application = require("src.desktop.xiyuan_desktop.application"),
    Window = require("src.desktop.xiyuan_desktop.window"),
    EventBus = require("src.desktop.xiyuan_desktop.event_bus"),
    Storage = require("src.desktop.xiyuan_desktop.storage"),

    -- 子模块
    Menu = require("src.desktop.xiyuan_desktop.menu"),
    Toolbar = require("src.desktop.xiyuan_desktop.toolbar"),
    Shortcut = require("src.desktop.xiyuan_desktop.shortcut"),

    -- 布局
    Layout = require("src.desktop.xiyuan_desktop.layout"),
}

-- 组件工厂函数
function Desktop.button(config)
    return require("src.desktop.xiyuan_desktop.widget.button").new(config)
end

function Desktop.label(config)
    return require("src.desktop.xiyuan_desktop.widget.label").new(config)
end

function Desktop.input(config)
    return require("src.desktop.xiyuan_desktop.widget.input").new(config)
end

function Desktop.checkbox(config)
    return require("src.desktop.xiyuan_desktop.widget.checkbox").new(config)
end

-- 创建应用
function Desktop.create_app(config)
    return Desktop.Application.new(config)
end

-- 创建窗口
function Desktop.create_window(config)
    return Desktop.Window.new(config)
end

return Desktop
