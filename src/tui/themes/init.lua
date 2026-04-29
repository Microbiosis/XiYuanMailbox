---
--- 汐源邮箱 TUI - 主题入口
---

local _M = {}

_M._VERSION = "2.0.0"

-- ============================================
-- 主题
-- ============================================

_M.dark = require("tui.themes.dark")
_M.light = require("tui.themes.light")
_M.proton = require("tui.themes.proton")

-- ============================================
-- 默认主题
-- ============================================

_M.default = _M.dark

-- ============================================
-- 获取主题
-- ============================================

function _M.get(name)
    if not name then
        return _M.default
    end

    return _M[name] or _M.default
end

function _M.set(name)
    local theme = _M.get(name)
    if theme then
        _M.default = theme
        return true
    end
    return false
end

function _M.list()
    return {"dark", "light", "proton"}
end

return _M
