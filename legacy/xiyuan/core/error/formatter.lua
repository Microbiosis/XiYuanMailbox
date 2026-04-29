--[[
    Error Formatter
    错误格式化模块

    提供统一的错误格式化输出，支持多种格式和语言

    @module xiyuan.core.error.formatter
    @version 1.0.0
    @date 2025-01-27
    @see xiyuan.core.error.result
    @see xiyuan.core.error.codes

    Features:
    - 简洁格式 (compact)
    - 标准格式 (standard)
    - 详细格式 (verbose)
    - JSON 格式 (json)
    - 中英双语支持
    - 自定义格式模板

    Usage:
    ```lua
    local formatter = require("xiyuan.core.error.formatter")
    local Codes = require("xiyuan.core.error.codes")

    local err = Result.err(Codes.CONN_001.code, "连接失败")
    print(formatter.format(err))        -- [CONN_001] 无法建立网络连接
    print(formatter.format(err, "en")) -- [CONN_001] Failed to establish network connection

    -- 详细输出
    print(formatter.format_verbose(err))
    ```
]]
local _M = {}
-- 引入依赖
local Codes = require("xiyuan.core.error.codes")
local Result = require("xiyuan.core.error.result")
--============================================================================
-- 常量定义
--============================================================================
-- 格式化模板
local TEMPLATES = {
    -- 简洁格式: [CODE] message
    compact = "[%s] %s",

    -- 标准格式: [CODE] message\n  Hint: hint
    standard = "[%s] %s\n  💡 %s",

    -- 详细格式: [CODE] name\n  message\n  Hint: hint\n  Context: {...}
    verbose = "[%s] %s\n  %s\n  💡 %s\n  Context: %s",

    -- 行内格式: CODE: message
    inline = "%s: %s",
}
-- 颜色定义 (ANSI)
local COLORS = {
    reset = "\027[0m",
    bold = "\027[1m",
    dim = "\027[2m",

    -- 前景色
    fg_black = "\027[30m",
    fg_red = "\027[31m",
    fg_green = "\027[32m",
    fg_yellow = "\027[33m",
    fg_blue = "\027[34m",
    fg_magenta = "\027[35m",
    fg_cyan = "\027[36m",
    fg_white = "\027[37m",

    -- 背景色
    bg_red = "\027[41m",
    bg_yellow = "\027[43m",
}
-- 样式映射
local STYLES = {
    error = { fg = COLORS.fg_red, bold = true },
    warning = { fg = COLORS.fg_yellow, bold = true },
    info = { fg = COLORS.fg_cyan, bold = false },
    hint = { fg = COLORS.fg_green, bold = false },
    code = { fg = COLORS.fg_magenta, bold = true },
    context = { fg = COLORS.fg_dim, bold = false },
}
--============================================================================
-- 内部工具函数
--============================================================================
--- 检查是否支持颜色
---@return boolean
local function has_color_support()
    -- 检查是否是 TTY
    if not io.stdout then
        return false
    end

    -- 检查 TERM 环境变量
    local term = os.getenv("TERM") or ""
    if term == "dumb" or term == "" then
        return false
    end

    -- 检查 CI 环境
    if os.getenv("CI") then
        return false
    end

    return true
end
--- 应用颜色
---@param text string 文本
---@param style table 样式
---@return string
local function apply_color(text, style)
    if not has_color_support() then
        return text
    end

    local result = ""
    if style.bold then
        result = result .. COLORS.bold
    end
    if style.fg then
        result = result .. style.fg
    end
    result = result .. text .. COLORS.reset
    return result
end
--- 安全获取错误码定义
---@param code string 错误码
---@return table|nil
local function get_code_def(code)
    return Codes.get(code)
end
--- 序列化上下文
---@param context table 上下文
---@param indent string 缩进
---@return string
local function serialize_context(context, indent)
    indent = indent or "  "

    local function serialize_value(v, lvl)
        lvl = lvl or 0
        local prefix = string.rep(indent, lvl)

        if v == nil then
            return "null"
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            -- 转义字符串
            local escaped = v:gsub("\\", "\\\\"):gsub('"', '\\"')
            return '"' .. escaped .. '"'
        elseif type(v) == "table" then
            local items = {}
            local is_array = #v > 0

            for k2, v2 in pairs(v) do
                local key_str = is_array and "" or tostring(k2) .. ": "
                table.insert(items, prefix .. indent .. key_str .. serialize_value(v2, lvl + 1))
            end

            if #items == 0 then
                return "{}"
            end

            local open_brace = is_array and "[" or "{"
            local close_brace = is_array and "]" or "}"
            return open_brace .. "\n" .. table.concat(items, ",\n") .. "\n" .. prefix .. close_brace
        else
            return tostring(v)
        end
    end

    if not context or next(context) == nil then
        return "{}"
    end

    return serialize_value(context, 0)
end
--- 获取语言相关的消息
---@param error Error 错误对象
---@param lang string 语言
---@return string, string 消息, 提示
local function get_messages(error, lang)
    lang = lang or "zh"

    local code_def = get_code_def(error.code)

    local message
    local hint

    if code_def then
        message = lang == "en" and code_def.message_en or code_def.message_zh
        hint = lang == "en" and code_def.hint_en or code_def.hint_zh
    else
        message = error.message or "Unknown error"
        hint = error.hint or ""
    end

    -- 如果有额外的消息内容，附加到 message
    if error.message and code_def then
        local def_msg = lang == "en" and code_def.message_en or code_def.message_zh
        if error.message ~= def_msg then
            message = error.message
        end
    end

    -- 如果有额外的 hint，附加到 hint
    if error.hint and error.hint ~= "" then
        hint = error.hint
    end

    return message, hint
end
--============================================================================
-- 公共 API - 基础格式化
--============================================================================
--- 格式化 Result 对象
---@param result Result 结果对象
---@param lang string 语言: "zh" 或 "en"
---@return string 格式化后的字符串
function _M.format(result, lang)
    lang = lang or "zh"

    if not result then
        return "null"
    end

    if Result.is_result(result) then
        if result:is_ok() then
            return tostring(result.value)
        else
            return _M.format_error(result.error, lang)
        end
    end

    -- 尝试作为错误对象处理
    if type(result) == "table" and result.code then
        return _M.format_error(result, lang)
    end

    -- 原始字符串
    return tostring(result)
end
--- 格式化错误对象
---@param error Error 错误对象
---@param lang string 语言
---@return string
function _M.format_error(error, lang)
    lang = lang or "zh"

    if not error then
        return "null"
    end

    local message, hint = get_messages(error, lang)
    local code = error.code or "UNKNOWN"

    -- 简洁格式
    local template = TEMPLATES.compact
    local parts

    if hint and hint ~= "" then
        template = TEMPLATES.standard
        parts = { code, message, hint }
    else
        parts = { code, message }
    end

    return string.format(template, table.unpack(parts))
end
--- 格式化错误对象 (详细模式)
---@param result Result 结果对象
---@param lang string 语言
---@return string
function _M.format_verbose(result, lang)
    lang = lang or "zh"

    if not result then
        return "null"
    end

    local error
    if Result.is_result(result) then
        if result:is_ok() then
            return "Ok: " .. tostring(result.value)
        end
        error = result.error
    else
        error = result
    end

    if not error then
        return "null"
    end

    local message, hint = get_messages(error, lang)
    local code = error.code or "UNKNOWN"
    local name = get_code_def(code) and get_code_def(code).name or "UNKNOWN"
    local context_str = serialize_context(error.context)

    local template = TEMPLATES.verbose
    local parts = { code, name, message, hint, context_str }

    return string.format(template, table.unpack(parts))
end
--- 格式化错误对象 (带颜色)
---@param result Result 结果对象
---@param lang string 语言
---@return string
function _M.format_color(result, lang)
    lang = lang or "zh"

    if not result then
        return "null"
    end

    local error
    if Result.is_result(result) then
        if result:is_ok() then
            return apply_color("✓ " .. tostring(result.value), STYLES.info)
        end
        error = result.error
    else
        error = result
    end

    if not error then
        return "null"
    end

    local message, hint = get_messages(error, lang)
    local code = error.code or "UNKNOWN"

    local lines = {}

    -- 错误码
    local code_line = apply_color(string.format("[%s]", code), STYLES.code)
    local msg_line = apply_color(message, STYLES.error)
    table.insert(lines, code_line .. " " .. msg_line)

    -- 提示
    if hint and hint ~= "" then
        local hint_line = apply_color("💡 " .. hint, STYLES.hint)
        table.insert(lines, "  " .. hint_line)
    end

    -- 上下文
    if error.context and next(error.context) then
        local context_str = serialize_context(error.context)
        local context_line = apply_color("Context: " .. context_str, STYLES.context)
        table.insert(lines, "  " .. context_line)
    end

    return table.concat(lines, "\n")
end
--- 格式化为 JSON
---@param result Result 结果对象
---@param pretty boolean 是否美化输出
---@return string
function _M.format_json(result, pretty)
    if not result then
        return "null"
    end

    local obj
    if Result.is_result(result) then
        if result:is_ok() then
            obj = {
                ok = true,
                value = result.value
            }
        else
            obj = {
                ok = false,
                error = {
                    code = result.error.code,
                    message = result.error.message,
                    hint = result.error.hint,
                    context = result.error.context
                }
            }
        end
    else
        obj = result
    end

    -- 简单 JSON 序列化
    local function json_encode(v, indent)
        indent = indent or 0
        local prefix = string.rep("  ", indent)
        local next_prefix = string.rep("  ", indent + 1)

        if v == nil then
            return "null"
        elseif type(v) == "boolean" then
            return tostring(v)
        elseif type(v) == "number" then
            return tostring(v)
        elseif type(v) == "string" then
            local escaped = v:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "\\r"):gsub("\t", "\\t")
            return '"' .. escaped .. '"'
        elseif type(v) == "table" then
            local items = {}

            -- 检查是否为数组
            local max_index = 0
            local has_non_numeric = false
            for k, _ in pairs(v) do
                if type(k) == "number" then
                    max_index = math.max(max_index, k)
                else
                    has_non_numeric = true
                end
            end

            local is_array = not has_non_numeric and max_index > 0

            if is_array then
                -- 数组
                for i = 1, max_index do
                    table.insert(items, json_encode(v[i], indent + 1))
                end
                if pretty then
                    return "[\n" .. next_prefix .. table.concat(items, ",\n" .. next_prefix) .. "\n" .. prefix .. "]"
                else
                    return "[" .. table.concat(items, ",") .. "]"
                end
            else
                -- 对象
                for k, v2 in pairs(v) do
                    local key_str = tostring(k)
                    table.insert(items, '"' .. key_str .. '": ' .. json_encode(v2, indent + 1))
                end
                if pretty then
                    return "{\n" .. next_prefix .. table.concat(items, ",\n" .. next_prefix) .. "\n" .. prefix .. "}"
                else
                    return "{" .. table.concat(items, ",") .. "}"
                end
            end
        else
            return '"' .. tostring(v) .. '"'
        end
    end

    return json_encode(obj, pretty and 0 or 0)
end
--- 格式化为行内格式
---@param result Result 结果对象
---@param lang string 语言
---@return string
function _M.format_inline(result, lang)
    lang = lang or "zh"

    if not result then
        return "null"
    end

    local error
    if Result.is_result(result) then
        if result:is_ok() then
            return "OK: " .. tostring(result.value)
        end
        error = result.error
    else
        error = result
    end

    if not error then
        return "null"
    end

    local message, _ = get_messages(error, lang)
    return string.format("%s: %s", error.code or "UNKNOWN", message)
end
--- 格式化为单行 (用于日志)
---@param result Result 结果对象
---@param lang string 语言
---@return string
function _M.format_singleline(result, lang)
    return _M.format_inline(result, lang)
end
--- 格式化为多行 (用于终端输出)
---@param result Result 结果对象
---@param lang string 语言
---@param opts table 选项
---@return string
function _M.format_multiline(result, lang, opts)
    opts = opts or {}
    local color = opts.color ~= false
    local verbose = opts.verbose or false

    if color then
        return _M.format_color(result, lang)
    elseif verbose then
        return _M.format_verbose(result, lang)
    else
        return _M.format(result, lang)
    end
end
--============================================================================
-- 公共 API - 便捷函数
--============================================================================
--- 打印错误 (到 stdout)
---@param result Result 结果对象
---@param lang string 语言
function _M.print(result, lang)
    print(_M.format(result, lang))
end
--- 打印错误到 stderr
---@param result Result 结果对象
---@param lang string 语言
function _M.eprint(result, lang)
    io.stderr:write(_M.format(result, lang) .. "\n")
end
--- 创建格式化器实例
---@param opts table 选项
---@return function
function _M.create(opts)
    opts = opts or {}
    local lang = opts.lang or "zh"
    local style = opts.style or "standard"

    return function(result)
        if style == "compact" then
            return _M.format(result, lang)
        elseif style == "verbose" then
            return _M.format_verbose(result, lang)
        elseif style == "json" then
            return _M.format_json(result, true)
        elseif style == "color" then
            return _M.format_color(result, lang)
        else
            return _M.format(result, lang)
        end
    end
end
--- 检查是否支持颜色
---@return boolean
function _M.has_color()
    return has_color_support()
end
--- 获取支持的格式
---@return table
function _M.supported_formats()
    return {
        "compact",
        "standard",
        "verbose",
        "json",
        "color",
        "inline",
        "singleline",
        "multiline"
    }
end
--- 获取支持的样式
---@return table
function _M.supported_styles()
    return {
        "error",
        "warning",
        "info",
        "hint",
        "code",
        "context"
    }
end
--============================================================================
-- 模块导出
--============================================================================
return _M
