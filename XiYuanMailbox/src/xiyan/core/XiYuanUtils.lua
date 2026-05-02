--[[
XiYuanUtils.lua - XiYuan Mailbox 工具函数模块

汐源邮箱 - 潮汐之源，连接无限
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

--- XiYuanUtils 工具类
-- @type XiYuanUtils
local XiYuanUtils = {}
XiYuanUtils.__index = XiYuanUtils

------------------------------------------------------------------------------
-- 依赖模块
------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local tostring = tostring
local select = select
local pcall = pcall
local error = error
local table = table
local string = string
local math = math
local io = io
local os = os

------------------------------------------------------------------------------
-- 路径工具
------------------------------------------------------------------------------

--- 路径分隔符
XiYuanUtils.PATH_SEP = package.config:sub(1, 1)

--- 路径操作

--- 规范化路径
-- @function path_normalize
-- @tparam string path 路径
-- @treturn string 规范化后的路径
function XiYuanUtils.path_normalize(path)
    -- 替换反斜杠为正斜杠
    path = path:gsub("\\", "/")

    -- 移除多余的分隔符
    path = path:gsub("//+", "/")

    -- 移除末尾的分隔符
    path = path:gsub("/+$", "")

    return path
end

--- 获取目录部分
-- @function path_dirname
-- @tparam string path 路径
-- @treturn string 目录部分
function XiYuanUtils.path_dirname(path)
    path = XiYuanUtils.path_normalize(path)
    return (path:match("^(.+)/") or ".")
end

--- 获取文件名部分
-- @function path_basename
-- @tparam string path 路径
-- @treturn string 文件名部分
function XiYuanUtils.path_basename(path)
    path = XiYuanUtils.path_normalize(path)
    return (path:match("([^/]+)$") or path)
end

--- 获取文件扩展名
-- @function path_extname
-- @tparam string path 路径
-- @treturn string 扩展名 (包含点)
function XiYuanUtils.path_extname(path)
    local name = XiYuanUtils.path_basename(path)
    return (name:match("%.%w+$") or "")
end

--- 连接路径
-- @function path_join
-- @tparam string ... 路径部分
-- @treturn string 连接的路径
function XiYuanUtils.path_join(...)
    local parts = {...}
    for i, part in ipairs(parts) do
        parts[i] = XiYuanUtils.path_normalize(part)
    end
    return table.concat(parts, "/")
end

--- 检查路径是否为绝对路径
-- @function path_is_absolute
-- @tparam string path 路径
-- @treturn boolean 是绝对路径返回 true
function XiYuanUtils.path_is_absolute(path)
    return path:match("^/") or path:match("^[A-Za-z]:")
end

--- 展开用户目录
-- @function path_expand
-- @tparam string path 路径
-- @treturn string 展开后的路径
function XiYuanUtils.path_expand(path)
    if path:match("^~") then
        local home = os.getenv("HOME") or os.getenv("USERPROFILE") or ""
        path = home .. path:sub(2)
    end
    return XiYuanUtils.path_normalize(path)
end

------------------------------------------------------------------------------
-- 字符串工具
------------------------------------------------------------------------------

--- 去除首尾空白
-- @function str_trim
-- @tparam string str 字符串
-- @treturn string 去除空白后的字符串
function XiYuanUtils.str_trim(str)
    return (str:match("^%s*(.-)%s*$") or "")
end

--- 分割字符串
-- @function str_split
-- @tparam string str 字符串
-- @tparam[opt] string delim 分隔符
-- @tparam[opt] boolean keep_empty 保留空部分
-- @treturn table 分割后的数组
function XiYuanUtils.str_split(str, delim, keep_empty)
    if str == "" then
        return {}
    end

    delim = delim or "%s+"
    local result = {}

    for match in string.gmatch(str, "([^" .. delim .. "]+)") do
        if match ~= "" or keep_empty then
            table.insert(result, match)
        end
    end

    if str:sub(-#delim) == delim then
        if keep_empty then
            table.insert(result, "")
        end
    end

    return result
end

--- 判断字符串是否以指定前缀开头
-- @function str_starts_with
-- @tparam string str 字符串
-- @tparam string prefix 前缀
-- @treturn boolean 是返回 true
function XiYuanUtils.str_starts_with(str, prefix)
    return str:sub(1, #prefix) == prefix
end

--- 判断字符串是否以指定后缀结尾
-- @function str_ends_with
-- @tparam string str 字符串
-- @tparam string suffix 后缀
-- @treturn boolean 是返回 true
function XiYuanUtils.str_ends_with(str, suffix)
    return str:sub(-#suffix) == suffix
end

--- 首字母大写
-- @function str_capitalize
-- @tparam string str 字符串
-- @treturn string 首字母大写的字符串
function XiYuanUtils.str_capitalize(str)
    return str:sub(1, 1):upper() .. str:sub(2)
end

--- 字符串重复
-- @function str_repeat
-- @tparam string str 字符串
-- @tparam number count 重复次数
-- @treturn string 重复后的字符串
function XiYuanUtils.str_repeat(str, count)
    return string.rep(str, count)
end

--- 转义正则表达式特殊字符
-- @function str_escape_pattern
-- @tparam string str 字符串
-- @treturn string 转义后的字符串
function XiYuanUtils.str_escape_pattern(str)
    return (str:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1"))
end

--- 模板替换
-- @function str_template
-- @tparam string template 模板
-- @tparam table vars 变量表
-- @treturn string 替换后的字符串
function XiYuanUtils.str_template(template, vars)
    return (template:gsub("${([^}]+)}", function(key)
        return tostring(vars[key] or "")
    end))
end

------------------------------------------------------------------------------
-- 表工具
------------------------------------------------------------------------------

--- 深拷贝
-- @function table_deep_copy
-- @tparam table obj 源表
-- @tparam[opt] table seen 已访问的表
-- @treturn table 拷贝后的表
function XiYuanUtils.table_deep_copy(obj, seen)
    if type(obj) ~= "table" then
        return obj
    end

    seen = seen or {}
    if seen[obj] then
        return seen[obj]
    end

    local copy = {}
    seen[obj] = copy

    for k, v in pairs(obj) do
        copy[XiYuanUtils.table_deep_copy(k, seen)] = XiYuanUtils.table_deep_copy(v, seen)
    end

    return setmetatable(copy, getmetatable(obj))
end

--- 浅拷贝
-- @function table_shallow_copy
-- @tparam table obj 源表
-- @treturn table 拷贝后的表
function XiYuanUtils.table_shallow_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end

    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = v
    end

    return copy
end

--- 表是否为空
-- @function table_is_empty
-- @tparam table obj 表
-- @treturn boolean 为空返回 true
function XiYuanUtils.table_is_empty(obj)
    if type(obj) ~= "table" then
        return true
    end
    return next(obj) == nil
end

--- 表大小
-- @function table_size
-- @tparam table obj 表
-- @treturn number 表大小
function XiYuanUtils.table_size(obj)
    if type(obj) ~= "table" then
        return 0
    end

    local count = 0
    for _ in pairs(obj) do
        count = count + 1
    end
    return count
end

--- 合并表
-- @function table_merge
-- @tparam table base 基础表
-- @tparam table override 覆盖表
-- @treturn table 合并后的表
function XiYuanUtils.table_merge(base, override)
    local result = XiYuanUtils.table_shallow_copy(base)

    for k, v in pairs(override) do
        if type(v) == "table" and type(result[k]) == "table" then
            result[k] = XiYuanUtils.table_merge(result[k], v)
        else
            result[k] = v
        end
    end

    return result
end

--- 获取表的所有键
-- @function table_keys
-- @tparam table obj 表
-- @treturn table 键数组
function XiYuanUtils.table_keys(obj)
    local keys = {}
    for k in pairs(obj) do
        table.insert(keys, k)
    end
    return keys
end

--- 获取表的所有值
-- @function table_values
-- @tparam table obj 表
-- @treturn table 值数组
function XiYuanUtils.table_values(obj)
    local values = {}
    for _, v in pairs(obj) do
        table.insert(values, v)
    end
    return values
end

--- 反转表 (键值互换)
-- @function table_flip
-- @tparam table obj 表
-- @treturn table 反转后的表
function XiYuanUtils.table_flip(obj)
    local result = {}
    for k, v in pairs(obj) do
        result[v] = k
    end
    return result
end

------------------------------------------------------------------------------
-- 数值工具
------------------------------------------------------------------------------

--- 限制数值范围
-- @function math_clamp
-- @tparam number value 值
-- @tparam number min 最小值
-- @tparam number max 最大值
-- @treturn number 限制后的值
function XiYuanUtils.math_clamp(value, min, max)
    return math.max(min, math.min(max, value))
end

--- 数值是否在范围内
-- @function math_in_range
-- @tparam number value 值
-- @tparam number min 最小值
-- @tparam number max 最大值
-- @treturn boolean 在范围内返回 true
function XiYuanUtils.math_in_range(value, min, max)
    return value >= min and value <= max
end

--- 格式化字节大小
-- @function format_bytes
-- @tparam number bytes 字节数
-- @treturn string 格式化后的字符串
function XiYuanUtils.format_bytes(bytes)
    local units = {"B", "KB", "MB", "GB", "TB"}
    local unit_index = 1

    while bytes >= 1024 and unit_index < #units do
        bytes = bytes / 1024
        unit_index = unit_index + 1
    end

    return string.format("%.2f %s", bytes, units[unit_index])
end

--- 格式化时间间隔
-- @function format_duration
-- @tparam number seconds 秒数
-- @treturn string 格式化后的字符串
function XiYuanUtils.format_duration(seconds)
    if seconds < 60 then
        return string.format("%.1fs", seconds)
    elseif seconds < 3600 then
        return string.format("%.1fm", seconds / 60)
    elseif seconds < 86400 then
        return string.format("%.1fh", seconds / 3600)
    else
        return string.format("%.1fd", seconds / 86400)
    end
end

------------------------------------------------------------------------------
-- 文件工具
------------------------------------------------------------------------------

--- 读取文件
-- @function file_read
-- @tparam string path 文件路径
-- @tparam[opt] string mode 读取模式 ("all" | "lines")
-- @treturn[1] string|table 文件内容
-- @treturn[2] nil, string 失败时
function XiYuanUtils.file_read(path, mode)
    local file, err = io.open(path, "r")
    if not file then
        return nil, err
    end

    mode = mode or "all"

    if mode == "all" then
        local content = file:read("*all")
        file:close()
        return content
    else
        local lines = {}
        for line in file:lines() do
            table.insert(lines, line)
        end
        file:close()
        return lines
    end
end

--- 写入文件
-- @function file_write
-- @tparam string path 文件路径
-- @tparam string content 内容
-- @tparam[opt] string mode 写入模式 ("w" | "a")
-- @treturn[1] boolean true
-- @treturn[2] nil, string 失败时
function XiYuanUtils.file_write(path, content, mode)
    mode = mode or "w"
    local file, err = io.open(path, mode)
    if not file then
        return nil, err
    end

    local ok, write_err = file:write(content)
    file:close()

    if not ok then
        return nil, write_err
    end

    return true
end

--- 检查文件是否存在
-- @function file_exists
-- @tparam string path 文件路径
-- @treturn boolean 存在返回 true
function XiYuanUtils.file_exists(path)
    local file = io.open(path, "r")
    if file then
        file:close()
        return true
    end
    return false
end

--- 获取文件大小
-- @function file_size
-- @tparam string path 文件路径
-- @treturn number 文件大小 (字节)
function XiYuanUtils.file_size(path)
    local file = io.open(path, "r")
    if not file then
        return 0
    end

    local size = file:seek("end")
    file:close()
    return size
end

--- 确保目录存在
-- @function ensure_dir
-- @tparam string path 目录路径
-- @treturn boolean 成功返回 true
function XiYuanUtils.ensure_dir(path)
    path = XiYuanUtils.path_expand(path)
    local cmd

    if XiYuanUtils.PATH_SEP == "/" then
        cmd = string.format("mkdir -p '%s'", path)
    else
        cmd = string.format('if not exist "%s" mkdir "%s"', path, path)
    end

    local ok = os.execute(cmd)
    return ok == 0 or ok == true
end

------------------------------------------------------------------------------
-- 杂项工具
------------------------------------------------------------------------------

--- 安全调用
-- @function safe_call
-- @tparam function fn 函数
-- @param ... 函数参数 @en Safe call
-- @treturn[1] boolean true @en Safe call
-- @treturn[1] mixed 返回值 @en Safe call
-- @treturn[2] boolean false @en Safe call
-- @treturn[2] string 错误信息 @en Safe call
--- 安全调用函数 @en Safe call function
-- @tparam function fn 函数 @en Function to call
-- @tparam ... 参数 @en Arguments
-- @treturn boolean 成功返回 true @en Returns true on success
-- @treturn mixed 返回值或错误 @en Result or error
function XiYuanUtils.safe_call(fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
        return true, result
    else
        return false, tostring(result)
    end
end

--- 防抖函数
-- @function debounce
-- @tparam function fn 函数 @en Debounce function
-- @tparam number delay 延迟 (毫秒)
-- @treturn function 防抖后的函数
function XiYuanUtils.debounce(fn, delay)
    local timer = nil

    return function(...)
        local args = {...}
        if timer then
            timer:stop()
        end

        timer = XiYuanUtils.set_timeout(delay, function()
            fn(unpack(args))
        end)
    end
end

--- 节流函数
-- @function throttle
-- @tparam function fn 函数 @en Throttle function
-- @tparam number interval 间隔 (毫秒)
-- @treturn function 节流后的函数
function XiYuanUtils.throttle(fn, interval)
    local last_call = 0

    return function(...)
        local args = {...}
        local now = os.time() * 1000

        if now - last_call >= interval then
            last_call = now
            return fn(unpack(args))
        end
    end
end

--- UUID 生成 (简化版) @en Generate UUID
-- @function uuid
-- @treturn string UUID
--- 生成 UUID @en Generate UUID
-- @treturn string UUID @en UUID string
function XiYuanUtils.uuid()
    local template = "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx"
    return (template:gsub("[xy]", function(c)
        local v = (c == "x") and math.random(0, 15) or math.random(8, 11)
        return string.format("%x", v)
    end))
end

--- 随机字符串
-- @function random_string
-- @tparam number length 长度 @en Generate random string
-- @tparam[opt] string charset 字符集
-- @treturn string 随机字符串
function XiYuanUtils.random_string(length, charset)
    charset = charset or "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
    local result = {}

    for i = 1, length do
        local rand = math.random(1, #charset)
        result[i] = charset:sub(rand, rand)
    end

    return table.concat(result)
end

--- 检查数组是否包含元素
-- @function in_array
-- @tparam table arr 数组
-- @tparam any value 要查找的值
-- @tparam[opt] boolean case_insensitive 是否大小写不敏感
-- @treturn boolean 是否包含
function XiYuanUtils.in_array(arr, value, case_insensitive)
    if not arr then return false end

    for i, v in ipairs(arr) do
        if case_insensitive and type(v) == "string" and type(value) == "string" then
            if v:lower() == value:lower() then
                return true
            end
        elseif v == value then
            return true
        end
    end
    return false
end

--- 从数组中移除元素
-- @function array_remove
-- @tparam table arr 数组
-- @tparam any value 要移除的值
-- @treturn table 数组
function XiYuanUtils.array_remove(arr, value)
    if not arr then return {} end

    local result = {}
    for i, v in ipairs(arr) do
        if v ~= value then
            table.insert(result, v)
        end
    end
    return result
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanUtils
