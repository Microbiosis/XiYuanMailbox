---
--- 汐源邮箱桌面组件模块入口
---

local xiyuan_desktop_widget = {}

-- 延迟加载组件
setmetatable(xiyuan_desktop_widget, {
    __index = function(t, k)
        local ok, mod = pcall(require, "xiyuan_desktop.widget." .. k)
        if ok then
            t[k] = mod
            return mod
        end
        return nil
    end
})

-- 直接导出
_M = xiyuan_desktop_widget

-- ============================================
-- 组件导出
-- ============================================

_M.Button = function(options) return require("xiyuan_desktop.widget.button").create(options) end
_M.Label = function(options) return require("xiyuan_desktop.widget.label").create(options) end
_M.Input = function(options) return require("xiyuan_desktop.widget.input").create(options) end
_M.TextArea = function(options) return require("xiyuan_desktop.widget.text_area").create(options) end
_M.List = function(options) return require("xiyuan_desktop.widget.list").create(options) end
_M.Tree = function(options) return require("xiyuan_desktop.widget.tree").create(options) end
_M.MenuBar = function(options) return require("xiyuan_desktop.widget.menu_bar").create(options) end
_M.ToolBar = function(options) return require("xiyuan_desktop.widget.tool_bar").create(options) end
_M.StatusBar = function(options) return require("xiyuan_desktop.widget.status_bar").create(options) end
_M.Dialog = function(options) return require("xiyuan_desktop.widget.dialog").create(options) end
_M.TabControl = function(options) return require("xiyuan_desktop.widget.tab_control").create(options) end
_M.Splitter = function(options) return require("xiyuan_desktop.widget.splitter").create(options) end
_M.CheckBox = function(options) return require("xiyuan_desktop.widget.checkbox").create(options) end
_M.ComboBox = function(options) return require("xiyuan_desktop.widget.combobox").create(options) end
_M.Slider = function(options) return require("xiyuan_desktop.widget.slider").create_slider(options) end
_M.ProgressBar = function(options) return require("xiyuan_desktop.widget.slider").create_progress_bar(options) end
_M.Tooltip = function(options) return require("xiyuan_desktop.widget.tooltip").create_tooltip(options) end
_M.TrayIcon = function(options) return require("xiyuan_desktop.widget.tooltip").create_tray_icon(options) end

return _M
