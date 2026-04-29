--[[
    UI 模块入口
    统一接口：CLI / TUI / GUI 三端同逻辑统一调用入口
]]
local _M = {}

-- 统一适配器
_M.adapter = require("xiyuan.ui.ui_adapter")

-- 导出所有方法
for k, v in pairs(_M.adapter) do
    _M[k] = v
end

_M._VERSION = _M.adapter._VERSION
_M.MODE = _M.adapter.MODE
_M.COLOR = _M.adapter.COLOR
_M.STYLE = _M.adapter.STYLE

return _M
