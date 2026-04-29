---
--- 汐源邮箱 TUI - 面板模块入口
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 面板基类
-- ============================================

_M.Panel = require("tui.xiyuan_tui.panel.panel")

-- ============================================
-- 面板类型
-- ============================================

_M.PANEL_TYPES = _M.Panel.PANEL_TYPES

-- ============================================
-- 面板子类
-- ============================================

_M.FolderPanel = require("tui.xiyuan_tui.panel.folder")
_M.ListPanel = require("tui.xiyuan_tui.panel.list")
_M.MessagePanel = require("tui.xiyuan_tui.panel.message")
_M.ComposePanel = require("tui.xiyuan_tui.panel.compose")

-- ============================================
-- 工厂函数
-- ============================================

--- 创建面板
function _M.create(options)
    return _M.Panel.create(options)
end

--- 创建文件夹面板
function _M.create_folder_panel(options)
    return _M.FolderPanel.create(options)
end

--- 创建邮件列表面板
function _M.create_list_panel(options)
    return _M.ListPanel.create(options)
end

--- 创建邮件内容面板
function _M.create_message_panel(options)
    return _M.MessagePanel.create(options)
end

--- 创建编辑面板
function _M.create_compose_panel(options)
    return _M.ComposePanel.create(options)
end

return _M
