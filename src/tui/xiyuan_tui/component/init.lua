---
--- 汐源邮箱 TUI - 组件模块入口
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 组件
-- ============================================

_M.Button = require("tui.xiyuan_tui.component.button")
_M.Label = require("tui.xiyuan_tui.component.label")
_M.Input = require("tui.xiyuan_tui.component.input")
_M.List = require("tui.xiyuan_tui.component.list")
_M.Table = require("tui.xiyuan_tui.component.table")
_M.TextBox = require("tui.xiyuan_tui.textbox")

-- ============================================
-- 工厂函数
-- ============================================

--- 创建按钮
function _M.create_button(options)
    return _M.Button.create(options)
end

--- 创建标签
function _M.create_label(options)
    return _M.Label.create(options)
end

--- 创建输入框
function _M.create_input(options)
    return _M.Input.create(options)
end

--- 创建列表
function _M.create_list(options)
    return _M.List.create(options)
end

--- 创建表格
function _M.create_table(options)
    return _M.Table.create(options)
end

--- 创建文本框
function _M.create_textbox(options)
    return _M.TextBox.create(options)
end

return _M
