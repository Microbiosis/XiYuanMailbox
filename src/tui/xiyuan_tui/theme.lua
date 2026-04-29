---
--- 汐源邮箱 TUI 主题系统
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 主题定义
-- ============================================

_M.dark = require("tui.themes.dark")

_M.light = require("tui.themes.light")

_M.proton = require("tui.themes.proton")

-- ============================================
-- 主题管理
-- ============================================

local current_theme = _M.dark

function _M.set_theme(name)
    if _M[name] then
        current_theme = _M[name]
        return true
    end
    return false
end

function _M.get_theme()
    return current_theme
end

function _M.get_color(name, fallback)
    return current_theme.colors[name] or fallback or ""
end

function _M.get_attribute(name)
    return current_theme.attributes[name] or 0
end

function _M.get_style(category)
    return current_theme.styles[category] or {}
end

return _M
