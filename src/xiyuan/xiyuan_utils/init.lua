--[[
    XYuan Core - 工具模块
    整合 time、path、table、string 工具
]]

local _M = {
    _VERSION = "2.0.0",
}

-- 加载子模块
_M.time = require("xiyuan_utils.time")
_M.path = require("xiyuan_utils.path")
_M.table = require("xiyuan_utils.table")
_M.string = require("xiyuan_utils.string")

-- 别名
_M.now = _M.time.now
_M.now_ms = _M.time.now_ms
_M.date = _M.time.datetime
_M.sleep = _M.time.sleep

_M.join = _M.path.join
_M.dirname = _M.path.dirname
_M.basename = _M.path.basename
_M.normalize = _M.path.normalize
_M.mkdir = _M.path.mkdir
_M.exists = _M.path.exists
_M.is_dir = _M.path.is_dir
_M.is_file = _M.path.is_file

_M.split = _M.string.split
_M.trim = _M.string.trim
_M.lower = _M.string.lower
_M.upper = _M.string.upper
_M.format = _M.string.format
_M.join = _M.table.concat

_M.keys = _M.table.keys
_M.values = _M.table.values
_M.merge = _M.table.merge
_M.copy = _M.table.copy
_M.deep_copy = _M.table.deep_copy

return _M
