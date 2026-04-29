--[[
    汐源邮箱 - 代码规范 / Code Style Guide

    本项目遵循以下代码规范:

    1. 缩进: 4 空格
    2. 行宽: ≤120 字符
    3. 命名: snake_case (函数/变量), UPPER_SNAKE_CASE (常量)
    4. 模块结构:
       local _M = {}
       local deps = {}
       local state = {}
       local function helper() end
       function _M.public() end
       return _M
    5. 导入顺序:
       - local 模块级变量
       - local require 依赖
       - local 快捷引用
       - local 私有函数
       - function _M.public()
       - return _M
    6. 返回格式: ok, result 或 ok, data, err
    7. 错误处理: pcall 包装, 返回 nil, "error message"
]]

-- 规范示例:
--[[
    local _M = {
        _VERSION = "1.0",
        TYPE = {
            A = "a",
            B = "b",
        },
    }

    -- 依赖
    local io = require("io")
    local os = require("os")

    -- 快捷引用
    local deep_copy = util.deep_copy

    -- 状态
    local state = {
        initialized = false,
        cache = {},
    }

    -- 私有函数
    local function validate_input(input)
        if not input then
            return false, "input is required"
        end
        return true
    end

    -- 公共函数
    function _M.init(options)
        local ok, err = validate_input(options)
        if not ok then
            return ok, err
        end
        state.initialized = true
        return true
    end

    function _M.process(data)
        return true, { result = data }
    end

    return _M
]]

return _M
