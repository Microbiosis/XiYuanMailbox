--[[
    Error Module Entry Point
    错误处理模块入口

    提供统一的错误处理 API 入口

    @module xiyuan.core.error
    @version 1.0.0
    @date 2025-01-27

    Usage:
    ```lua
    -- 完整导入
    local error_mod = require("xiyuan.core.error")
    local Result = error_mod.Result
    local Codes = error_mod.Codes
    local Formatter = error_mod.Formatter

    -- 或单独导入
    local Result = require("xiyuan.core.error.result")
    local Codes = require("xiyuan.core.error.codes")
    local Formatter = require("xiyuan.core.error.formatter")
    ```
]]
local _M = {}
-- 懒加载模块
local _Result = nil
local _Codes = nil
local _Formatter = nil
--- 获取 Result 模块
---@return table
function _M.Result()
    if not _Result then
        _Result = require("xiyuan.core.error.result")
    end
    return _Result
end
--- 获取 Codes 模块
---@return table
function _M.Codes()
    if not _Codes then
        _Codes = require("xiyuan.core.error.codes")
    end
    return _Codes
end
--- 获取 Formatter 模块
---@return table
function _M.Formatter()
    if not _Formatter then
        _Formatter = require("xiyuan.core.error.formatter")
    end
    return _Formatter
end
-- 预加载模块
local Result = require("xiyuan.core.error.result")
local Codes = require("xiyuan.core.error.codes")
local Formatter = require("xiyuan.core.error.formatter")
-- 合并到 M
_M.Result = Result
_M.Codes = Codes
_M.Formatter = Formatter
-- 快捷方法
_M.ok = Result.ok
_M.err = Result.err
_M.is_result = Result.is_result
_M.format = Formatter.format
_M.format_error = Formatter.format_error
_M.format_verbose = Formatter.format_verbose
_M.format_json = Formatter.format_json
-- 版本信息
_M.version = "v1.0.0"
_M.date = "2025-01-27"
return _M
