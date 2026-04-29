---
--- 汐源邮箱桌面布局 - 模块入口
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 布局
-- ============================================

_M.Box = require("desktop.xiyuan_desktop.layout.box")
_M.HBox = require("desktop.xiyuan_desktop.layout.hbox")
_M.VBox = require("desktop.xiyuan_desktop.layout.vbox")
_M.Grid = require("desktop.xiyuan_desktop.layout.grid")
_M.ScrollView = require("desktop.xiyuan_desktop.layout.scroll_view")

-- ============================================
-- 工厂函数
-- ============================================

function _M.create_box(options)
    return _M.Box.create(options)
end

function _M.create_hbox(options)
    return _M.HBox.create(options)
end

function _M.create_vbox(options)
    return _M.VBox.create(options)
end

function _M.create_grid(options)
    return _M.Grid.create(options)
end

function _M.create_scroll_view(options)
    return _M.ScrollView.create(options)
end

return _M
