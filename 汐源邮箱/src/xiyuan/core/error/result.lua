--[[
    Result Type - Rust-like Error Handling
    结果类型 - 类似 Rust 的错误处理模式

    提供统一的 Result<T, E> 类型进行错误处理

    @module xiyuan.core.error.result
    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.error.codes
    @see xiyuan.core.error.formatter

    Features:
    - Result.ok(value) / Result.err(error) 构造器
    - is_ok() / is_err() 状态检查
    - unwrap() / unwrap_or() / unwrap_or_else() 值提取
    - map() / flat_map() / and_then() 链式操作
    - or_else() 错误恢复
    - contains() / contains_err() 值检查
    - from_error() / from_pcall() 工具方法

    Usage:
    ```lua
    local Result = require("xiyuan.core.error.result")
    local Codes = require("xiyuan.core.error.codes")

    -- 创建结果
    local success = Result.ok(42)
    local failure = Result.err("ERR_001", "发生错误")

    -- 检查状态
    if success:is_ok() then
        print(success.value)  -- 42
    end

    -- 链式操作
    local result = Result.ok(10)
        :and_then(function(v) return Result.ok(v * 2) end)
        :map(function(v) return v + 1 end)

    -- 使用 pcall
    local ok, result = Result.from_pcall(some_function, arg1, arg2)
    ```
]]
local _M = {}
--============================================================================
-- 类型定义
--============================================================================
---@class Result
---@field ok boolean 是否成功
---@field value any 成功值
---@field error Error|nil 错误对象
---@class Error
---@field code string 错误码
---@field message string 错误消息
---@field hint string 解决提示
---@field context table 上下文信息
---@field cause Error|nil 原始错误
--============================================================================
-- Result 实现
--============================================================================
local Result = {}
Result.__index = Result
Result.__tostring = function(self)
    if self.ok then
        return string.format("Result.ok(%s)", tostring(self.value))
    else
        return string.format("Result.err(%s)", self.error and self.error.message or "unknown")
    end
end
--- 创建成功结果
---@param value any 成功值
---@return Result
function Result.ok(value)
    return setmetatable({
        ok = true,
        value = value,
        error = nil
    }, Result)
end
--- 创建失败结果
---@param code string 错误码
---@param message string 错误消息
---@param hint string|nil 解决提示
---@param context table|nil 上下文信息
---@param cause Error|nil 原始错误
---@return Result
function Result.err(code, message, hint, context, cause)
    local err = {
        code = code or "UNKNOWN",
        message = message or "Unknown error",
        hint = hint or "",
        context = context or {},
        cause = cause or nil
    }

    return setmetatable({
        ok = false,
        value = nil,
        error = err
    }, Result)
end
--- 从错误对象创建失败结果
---@param err Error 错误对象
---@return Result
function Result.from_error(err)
    if err == nil then
        return Result.ok(nil)
    end

    if type(err) == "string" then
        return Result.err("UNKNOWN", err)
    end

    if Result.is_result(err) then
        return err
    end

    return setmetatable({
        ok = false,
        value = nil,
        error = {
            code = err.code or "UNKNOWN",
            message = err.message or tostring(err),
            hint = err.hint or "",
            context = err.context or {},
            cause = err.cause or nil
        }
    }, Result)
end
--- 从 pcall 创建 Result
---@param fn function 要执行的函数
---@param ... any 函数参数
---@return boolean, Result ok标志, Result对象
function Result.from_pcall(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return true, Result.ok(result)
    else
        return false, Result.err("INTERNAL_ERROR", tostring(result))
    end
end
--- 从 xpcall 创建 Result
---@param fn function 要执行的函数
---@param msgh function 错误处理函数
---@param ... any 函数参数
---@return boolean, Result ok标志, Result对象
function Result.from_xpcall(fn, msgh, ...)
    local ok, result = xpcall(fn, msgh or function(e) return e end, ...)
    if ok then
        return true, Result.ok(result)
    else
        return false, Result.err("INTERNAL_ERROR", tostring(result))
    end
end
--- 检查是否为 Result 类型
---@param obj any 检查对象
---@return boolean
function Result.is_result(obj)
    return getmetatable(obj) == Result
end
--- 创建条件结果
---@param condition boolean 条件
---@param value any 条件为真时的值
---@param err_code string 条件为假时的错误码
---@param err_msg string 条件为假时的错误消息
---@return Result
function Result.from_bool(condition, value, err_code, err_msg)
    if condition then
        return Result.ok(value)
    else
        return Result.err(err_code or "ASSERTION_FAILED", err_msg or "Assertion failed")
    end
end
--- 空成功 (用于流程控制)
---@return Result
function Result.empty()
    return Result.ok(nil)
end
--============================================================================
-- Result 实例方法
--============================================================================
--- 是否成功
---@return boolean
function Result:is_ok()
    return self.ok == true
end
--- 是否失败
---@return boolean
function Result:is_err()
    return self.ok == false
end
--- 解包值，失败时抛出错误
---@param msg string|nil 自定义错误消息
---@return any 值
---@raise 如果结果为错误则抛出
function Result:unwrap(msg)
    if self.ok then
        return self.value
    else
        local err = self.error
        local error_msg = msg or string.format("[%s] %s", err.code, err.message)
        if err.hint and err.hint ~= "" then
            error_msg = error_msg .. "\nHint: " .. err.hint
        end
        error(error_msg, 2)
    end
end
--- 解包值，失败时返回默认值
---@param default any 默认值
---@return any 值或默认值
function Result:unwrap_or(default)
    if self.ok then
        return self.value
    end
    return default
end
--- 解包值，失败时通过函数计算默认值
---@param fn function 默认值计算函数
---@return any 值或计算结果
function Result:unwrap_or_else(fn)
    if self.ok then
        return self.value
    end
    return fn(self.error)
end
--- 解包错误，失败时返回 nil，成功时返回 nil
---@return Error|nil 错误对象
function Result:unwrap_err()
    if self.ok then
        return nil
    end
    return self.error
end
--- 解包值或抛出自定义错误
---@param err_code string 错误码
---@param err_msg string 错误消息
---@return any
---@raise 总是抛出错误
function Result:expect(msg)
    if self.ok then
        return self.value
    end
    error(string.format("%s: [%s] %s", msg, self.error.code, self.error.message), 2)
end
--- 映射值 (成功时转换)
---@param fn function 转换函数
---@return Result
function Result:map(fn)
    if self.ok then
        local ok, result = pcall(fn, self.value)
        if ok then
            return Result.ok(result)
        else
            return Result.err("MAPPING_ERROR", tostring(result))
        end
    end
    return self
end
--- 映射错误 (失败时转换)
---@param fn function 错误转换函数
---@return Result
function Result:map_err(fn)
    if self.ok then
        return self
    end
    local new_err = fn(self.error)
    if Result.is_result(new_err) then
        return new_err
    end
    return Result.from_error(new_err)
end
--- 链式操作 (成功时执行)
---@param fn function 处理函数
---@return Result
function Result:and_then(fn)
    if self.ok then
        local ok, result = pcall(fn, self.value)
        if not ok then
            return Result.err("CHAIN_ERROR", tostring(result))
        end
        if Result.is_result(result) then
            return result
        end
        return Result.ok(result)
    end
    return self
end
--- 链式操作 (失败时执行)
---@param fn function 错误处理函数
---@return Result
function Result:or_else(fn)
    if self.ok then
        return self
    end
    local ok, result = pcall(fn, self.error)
    if not ok then
        return Result.err("OR_ELSE_ERROR", tostring(result))
    end
    if Result.is_result(result) then
        return result
    end
    return Result.from_error(result)
end
--- 检查值是否包含指定内容
---@param value any 要检查的值
---@return boolean
function Result:contains(value)
    if self.ok then
        return self.value == value
    end
    return false
end
--- 检查错误码是否匹配
---@param code string 错误码
---@return boolean
function Result:contains_err(code)
    if not self.ok and self.error then
        return self.error.code == code
    end
    return false
end
--- 转换为布尔值
---@return boolean
function Result:to_bool()
    return self.ok
end
--- 转换为 table
---@return {ok: boolean, value: any, error: Error|nil}
function Result:to_table()
    return {
        ok = self.ok,
        value = self.value,
        error = self.error
    }
end
--- 添加上下文信息
---@param key string 上下文键
---@param value any 上下文值
---@return Result
function Result:with_context(key, value)
    if not self.ok and self.error then
        self.error.context[key] = value
    end
    return self
end
--- 合并多个 Result
---@param ... Result 要合并的结果
---@return Result
function Result.all(...)
    local results = {...}

    for _, result in ipairs(results) do
        if not result:is_ok() then
            return result
        end
    end

    -- 收集所有值
    local values = {}
    for _, result in ipairs(results) do
        table.insert(values, result.value)
    end

    return Result.ok(values)
end
--- 从多个 Result 中选择第一个成功的
---@param ... Result 要选择的结果
---@return Result
function Result.any(...)
    local results = {...}

    for _, result in ipairs(results) do
        if result:is_ok() then
            return result
        end
    end

    -- 返回最后一个错误
    return results[#results] or Result.err("NO_RESULT", "No results provided")
end
--- 尝试操作，失败时返回错误结果
---@param fn function 要尝试的函数
---@param ... any 参数
---@return Result
function Result.try(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return Result.ok(result)
    else
        return Result.err("TRY_ERROR", tostring(result))
    end
end
--============================================================================
-- 模块导出
--============================================================================
_M.ok = Result.ok
_M.err = Result.err
_M.is_result = Result.is_result
_M.from_error = Result.from_error
_M.from_pcall = Result.from_pcall
_M.from_xpcall = Result.from_xpcall
_M.from_bool = Result.from_bool
_M.empty = Result.empty
_M.all = Result.all
_M.any = Result.any
_M.try = Result.try
return _M
