--[[
  xiyuan_tui/init.lua - TUI 终端模块入口

  提供终端用户界面组件
]]

local TUI = {
    -- 核心
    Widget = require("src.tui.xiyuan_tui.widget"),
    Layout = require("src.tui.xiyuan_tui.layout"),
    Input = require("src.tui.xiyuan_tui.input"),
    Panel = require("src.tui.xiyuan_tui.panel"),
    Screen = require("src.tui.xiyuan_tui.screen"),
    ThemeManager = require("src.tui.xiyuan_tui.themes"),
    TUI = require("src.tui.xiyuan_tui.tui"),

    -- 窗口组件
    Window = require("src.tui.xiyuan_tui.window"),

    -- 主题
    themes = require("src.tui.xiyuan_tui.themes"),
}

-- 便捷工厂函数
function TUI.new(config)
    return TUI.TUI.new(config)
end

function TUI.create_widget(config)
    return TUI.Widget.new(config)
end

function TUI.create_panel(config)
    return TUI.Panel.new(config)
end

function TUI.create_input(config)
    return require("src.tui.xiyuan_tui.window.input").new(config)
end

function TUI.create_button(config)
    return require("src.tui.xiyuan_tui.component.button").new(config)
end

function TUI.create_label(config)
    return require("src.tui.xiyuan_tui.component.label").new(config)
end

function TUI.create_list(config)
    return require("src.tui.xiyuan_tui.window.list").new(config)
end

function TUI.create_table(config)
    return require("src.tui.xiyuan_tui.window.table").new(config)
end

-- 布局快捷函数
function TUI.vbox(config)
    return TUI.Layout.new({
        type = TUI.Layout.VBOX,
        spacing = config.spacing,
        padding = config.padding,
    })
end

function TUI.hbox(config)
    return TUI.Layout.new({
        type = TUI.Layout.HBOX,
        spacing = config.spacing,
        padding = config.padding,
    })
end

function TUI.grid(config)
    return TUI.Layout.new({
        type = TUI.Layout.GRID,
        rows = config.rows,
        columns = config.columns,
    })
end

-- 主题快捷函数
function TUI.set_theme(name)
    TUI.themes.get():set_theme(name)
end

function TUI.get_theme()
    return TUI.themes.get():get_theme()
end

return TUI
