--[[
    XYuan Core - 表工具模块
    提供常用的表/数组/哈希表操作函数
]]

local _M = {
    _VERSION = "2.0.0",
}

--------------------------------------------------------------------------------
-- 内部引用
--------------------------------------------------------------------------------

local type = type
local pairs = pairs
local ipairs = ipairs
local next = next
local table_unpack = table.unpack or unpack
local table_insert = table.insert
local table_remove = table.remove
local table_concat = table.concat
local table_sort = table.sort
local table_move = table.move
local rawget = rawget
local rawset = rawset
local getmetatable = getmetatable
local setmetatable = setmetatable
local math_max = math.max
local math_min = math.min
local string_format = string.format

--------------------------------------------------------------------------------
-- 类型判断
--------------------------------------------------------------------------------

--[[
    检查是否是表
    @param v any 任意值
    @return boolean
]]
function _M.is_table(v)
    return type(v) == "table"
end

--[[
    检查是否是数组（连续数字索引的表）
    @param t table
    @return boolean
]]
function _M.is_array(t)
    if type(t) ~= "table" then return false end
    local i = 1
    for _ in pairs(t) do
        if t[i] == nil then return false end
        i = i + 1
    end
    return true
end

--[[
    检查是否是空表
    @param t table
    @return boolean
]]
function _M.is_empty(t)
    if type(t) ~= "table" then return true end
    return next(t) == nil
end

--[[
    检查是否是字典（键值对表）
    @param t table
    @return boolean
]]
function _M.is_dict(t)
    if type(t) ~= "table" then return false end
    -- 检查是否有非数字键或数组部分不连续
    for k, v in pairs(t) do
        if type(k) ~= "number" then return true end
    end
    -- 如果全是数字键，检查是否连续
    local max_idx = 0
    for k in pairs(t) do
        if type(k) == "number" then
            max_idx = math_max(max_idx, k)
        end
    end
    return max_idx ~= #t
end

--------------------------------------------------------------------------------
-- 创建
--------------------------------------------------------------------------------

--[[
    创建新数组
    @param ... any 初始元素
    @return table
]]
function _M.array(...)
    return {...}
end

--[[
    创建新字典
    @param ... any 键值对 (k1, v1, k2, v2, ...)
    @return table
]]
function _M.dict(...)
    local t = {}
    local args = {...}
    for i = 1, #args, 2 do
        t[args[i]] = args[i + 1]
    end
    return t
end

--[[
    使用默认值填充数组
    @param n number 长度
    @param value any 默认值
    @return table
]]
function _M.fill(n, value)
    local t = {}
    for i = 1, n do
        t[i] = value
    end
    return t
end

--[[
    创建带默认值的新表
    @param default any 默认值
    @param ... any 初始键
    @return table
]]
function _M.default(default, ...)
    local t = {}
    for _, k in ipairs({...}) do
        t[k] = default
    end
    return t
end

--------------------------------------------------------------------------------
-- 长度
--------------------------------------------------------------------------------

--[[
    获取数组长度（忽略 nil 孔）
    @param t table 数组
    @return number
]]
function _M.len(t)
    if type(t) ~= "table" then return 0 end
    local count = 0
    for _ in ipairs(t) do
        count = count + 1
    end
    return count
end

--[[
    获取表键值对数量
    @param t table
    @return number
]]
function _M.count(t)
    if type(t) ~= "table" then return 0 end
    local count = 0
    for _ in pairs(t) do
        count = count + 1
    end
    return count
end

--------------------------------------------------------------------------------
-- 访问
--------------------------------------------------------------------------------

--[[
    安全获取值（不存在返回默认值）
    @param t table
    @param key any 键
    @param default any 默认值
    @return any
]]
function _M.get(t, key, default)
    if type(t) ~= "table" then return default end
    local v = t[key]
    return v ~= nil and v or default
end

--[[
    安全设置值（不覆盖现有值）
    @param t table
    @param key any 键
    @param value any 值
    @return boolean 是否成功
]]
function _M.set_default(t, key, value)
    if type(t) ~= "table" then return false end
    if t[key] == nil then
        t[key] = value
        return true
    end
    return false
end

--[[
    获取嵌套值（支持路径）
    @param t table
    @param ... any 键序列
    @return any, boolean (值, 是否存在)
]]
function _M.get_path(t, ...)
    local keys = {...}
    local current = t
    for _, key in ipairs(keys) do
        if type(current) ~= "table" then
            return nil, false
        end
        current = rawget(current, key)
        if current == nil then
            return nil, false
        end
    end
    return current, true
end

--[[
    设置嵌套值（创建路径）
    @param t table
    @param value any 值
    @param ... any 键序列
    @return table
]]
function _M.set_path(t, value, ...)
    local keys = {...}
    local current = t
    for i = 1, #keys - 1 do
        local key = keys[i]
        if type(current[key]) ~= "table" then
            current[key] = {}
        end
        current = current[key]
    end
    current[keys[#keys]] = value
    return t
end

--------------------------------------------------------------------------------
-- 迭代
--------------------------------------------------------------------------------

--[[
    遍历数组
    @param t table 数组
    @param func function 回调函数 (value, index)
    @return table
]]
function _M.each(t, func)
    if type(t) ~= "table" then return t end
    for i, v in ipairs(t) do
        func(v, i)
    end
    return t
end

--[[
    遍历字典
    @param t table 字典
    @param func function 回调函数 (value, key)
    @return table
]]
function _M.each_kv(t, func)
    if type(t) ~= "table" then return t end
    for k, v in pairs(t) do
        func(v, k)
    end
    return t
end

--[[
    将数组转换为迭代器
    @param t table 数组
    @return function
]]
function _M.iter(t)
    if type(t) ~= "table" then
        return function() end
    end
    local i = 0
    return function()
        i = i + 1
        return t[i]
    end
end

--[[
    将字典转换为键值对迭代器
    @param t table 字典
    @return function
]]
function _M.iter_kv(t)
    if type(t) ~= "table" then
        return function() end
    end
    local iter = pairs(t)
    return function()
        local k, v = iter(t)
        return k, v
    end
end

--------------------------------------------------------------------------------
-- 数组操作
--------------------------------------------------------------------------------

--[[
    映射（对每个元素执行函数并返回新数组）
    @param t table 数组
    @param func function 映射函数 (value, index) -> new_value
    @return table
]]
function _M.map(t, func)
    if type(t) ~= "table" then return {} end
    local result = {}
    for i, v in ipairs(t) do
        result[i] = func(v, i)
    end
    return result
end

--[[
    过滤（返回满足条件的元素）
    @param t table 数组
    @param func function 过滤函数 (value, index) -> boolean
    @return table
]]
function _M.filter(t, func)
    if type(t) ~= "table" then return {} end
    local result = {}
    for i, v in ipairs(t) do
        if func(v, i) then
            table_insert(result, v)
        end
    end
    return result
end

--[[
    归约（将数组聚合成单个值）
    @param t table 数组
    @param func function 归约函数 (accumulator, value, index) -> new_acc
    @param init any 初始值
    @return any
]]
function _M.reduce(t, func, init)
    if type(t) ~= "table" then return init end
    local acc = init
    for i, v in ipairs(t) do
        acc = func(acc, v, i)
    end
    return acc
end

--[[
    查找第一个满足条件的元素
    @param t table 数组
    @param func function 条件函数 (value, index) -> boolean
    @return any, number (值, 索引)
]]
function _M.find(t, func)
    if type(t) ~= "table" then return nil end
    for i, v in ipairs(t) do
        if func(v, i) then
            return v, i
        end
    end
    return nil
end

--[[
    查找满足条件的元素的索引
    @param t table 数组
    @param func function 条件函数或值
    @return number 索引，未找到返回 nil
]]
function _M.find_index(t, func)
    if type(t) ~= "table" then return nil end
    for i, v in ipairs(t) do
        if type(func) == "function" then
            if func(v, i) then return i end
        else
            if v == func then return i end
        end
    end
    return nil
end

--[[
    检查是否存在满足条件的元素
    @param t table 数组
    @param func function 条件函数或值
    @return boolean
]]
function _M.contains(t, func)
    return _M.find_index(t, func) ~= nil
end

--[[
    任意元素满足条件
    @param t table 数组
    @param func function 条件函数 (value, index) -> boolean
    @return boolean
]]
function _M.any(t, func)
    return _M.find(t, func) ~= nil
end

--[[
    所有元素满足条件
    @param t table 数组
    @param func function 条件函数 (value, index) -> boolean
    @return boolean
]]
function _M.all(t, func)
    if type(t) ~= "table" then return false end
    for i, v in ipairs(t) do
        if not func(v, i) then
            return false
        end
    end
    return true
end

--[[
    数组求和
    @param t table 数组
    @param func function 可选的映射函数
    @return number
]]
function _M.sum(t, func)
    if type(t) ~= "table" then return 0 end
    local total = 0
    if func then
        for i, v in ipairs(t) do
            total = total + (func(v, i) or 0)
        end
    else
        for i, v in ipairs(t) do
            total = total + (v or 0)
        end
    end
    return total
end

--[[
    数组最大值
    @param t table 数组
    @param func function 可选的映射函数
    @return any, number (值, 索引)
]]
function _M.max(t, func)
    if type(t) ~= "table" then return nil end
    local max_val, max_idx
    for i, v in ipairs(t) do
        local val = func and func(v, i) or v
        if max_val == nil or val > max_val then
            max_val = val
            max_idx = i
        end
    end
    return max_val, max_idx
end

--[[
    数组最小值
    @param t table 数组
    @param func function 可选的映射函数
    @return any, number (值, 索引)
]]
function _M.min(t, func)
    if type(t) ~= "table" then return nil end
    local min_val, min_idx
    for i, v in ipairs(t) do
        local val = func and func(v, i) or v
        if min_val == nil or val < min_val then
            min_val = val
            min_idx = i
        end
    end
    return min_val, min_idx
end

--------------------------------------------------------------------------------
-- 数组增删
--------------------------------------------------------------------------------

--[[
    追加元素到数组末尾
    @param t table 数组
    @param ... any 元素
    @return table
]]
function _M.push(t, ...)
    if type(t) ~= "table" then return t end
    for _, v in ipairs({...}) do
        table_insert(t, v)
    end
    return t
end

--[[
    移除数组末尾元素
    @param t table 数组
    @return any 移除的值
]]
function _M.pop(t)
    if type(t) ~= "table" then return nil end
    return table_remove(t)
end

--[[
    移除数组开头元素
    @param t table 数组
    @return any 移除的值
]]
function _M.shift(t)
    if type(t) ~= "table" then return nil end
    return table_remove(t, 1)
end

--[[
    添加元素到数组开头
    @param t table 数组
    @param ... any 元素
    @return table
]]
function _M.unshift(t, ...)
    if type(t) ~= "table" then return t end
    local args = {...}
    for i = #args, 1, -1 do
        table_insert(t, 1, args[i])
    end
    return t
end

--[[
    插入元素到指定位置
    @param t table 数组
    @param index number 位置（1-based）
    @param value any 值
    @return table
]]
function _M.insert(t, index, value)
    if type(t) ~= "table" then return t end
    table_insert(t, index, value)
    return t
end

--[[
    移除指定位置的元素
    @param t table 数组
    @param index number 位置（1-based）
    @return any 移除的值
]]
function _M.remove(t, index)
    if type(t) ~= "table" then return nil end
    return table_remove(t, index)
end

--[[
    清空数组
    @param t table 数组
    @return table
]]
function _M.clear(t)
    if type(t) ~= "table" then return t end
    for i = #t, 1, -1 do
        t[i] = nil
    end
    return t
end

--------------------------------------------------------------------------------
-- 数组切片和连接
--------------------------------------------------------------------------------

--[[
    获取数组切片
    @param t table 数组
    @param start number 开始索引（1-based，含）
    @param stop number 结束索引（1-based，含）
    @return table
]]
function _M.slice(t, start, stop)
    if type(t) ~= "table" then return {} end
    start = start or 1
    stop = stop or #t
    local result = {}
    for i = start, stop do
        table_insert(result, t[i])
    end
    return result
end

--[[
    分割数组
    @param t table 数组
    @param size number 每块大小
    @return table 数组的数组
]]
function _M.chunk(t, size)
    if type(t) ~= "table" then return {} end
    size = size or 1
    local result = {}
    for i = 1, #t, size do
        table_insert(result, _M.slice(t, i, i + size - 1))
    end
    return result
end

--[[
    展平数组
    @param t table 数组
    @param depth number 深度（nil 表示全部）
    @return table
]]
function _M.flatten(t, depth)
    if type(t) ~= "table" then return {} end
    depth = depth or -1
    local result = {}

    local function flatten_recursive(arr, current_depth)
        for _, v in ipairs(arr) do
            if type(v) == "table" and v ~= arr then
                if depth == -1 or current_depth < depth then
                    flatten_recursive(v, current_depth + 1)
                else
                    table_insert(result, v)
                end
            else
                table_insert(result, v)
            end
        end
    end

    flatten_recursive(t, 0)
    return result
end

--[[
    反转数组
    @param t table 数组
    @return table
]]
function _M.reverse(t)
    if type(t) ~= "table" then return {} end
    local result = {}
    for i = #t, 1, -1 do
        table_insert(result, t[i])
    end
    return result
end

--[[
    唯一化数组
    @param t table 数组
    @return table
]]
function _M.unique(t)
    if type(t) ~= "table" then return {} end
    local seen = {}
    local result = {}
    for _, v in ipairs(t) do
        if not seen[v] then
            seen[v] = true
            table_insert(result, v)
        end
    end
    return result
end

--------------------------------------------------------------------------------
-- 数组合并
--------------------------------------------------------------------------------

--[[
    合并数组
    @param ... table 数组
    @return table
]]
function _M.concat(...)
    local result = {}
    local args = {...}
    for _, t in ipairs(args) do
        if type(t) == "table" then
            for _, v in ipairs(t) do
                table_insert(result, v)
            end
        else
            table_insert(result, t)
        end
    end
    return result
end

--[[
    交集
    @param t1 table 数组1
    @param t2 table 数组2
    @return table
]]
function _M.intersection(t1, t2)
    if type(t1) ~= "table" or type(t2) ~= "table" then return {} end
    local set2 = {}
    for _, v in ipairs(t2) do
        set2[v] = true
    end
    local result = {}
    for _, v in ipairs(t1) do
        if set2[v] then
            table_insert(result, v)
        end
    end
    return result
end

--[[
    并集
    @param ... table 数组
    @return table
]]
function _M.union(...)
    return _M.unique(_M.concat(...))
end

--[[
    差集
    @param t1 table 数组1
    @param t2 table 数组2
    @return table
]]
function _M.difference(t1, t2)
    if type(t1) ~= "table" or type(t2) ~= "table" then return {} end
    local set2 = {}
    for _, v in ipairs(t2) do
        set2[v] = true
    end
    local result = {}
    for _, v in ipairs(t1) do
        if not set2[v] then
            table_insert(result, v)
        end
    end
    return result
end

--------------------------------------------------------------------------------
-- 排序
--------------------------------------------------------------------------------

--[[
    排序（返回新数组）
    @param t table 数组
    @param comp function 比较函数 (a, b) -> boolean
    @return table
]]
function _M.sort(t, comp)
    if type(t) ~= "table" then return {} end
    local result = _M.slice(t)
    table_sort(result, comp)
    return result
end

--[[
    就地排序
    @param t table 数组
    @param comp function 比较函数
    @return table
]]
function _M.sort_inplace(t, comp)
    if type(t) ~= "table" then return t end
    table_sort(t, comp)
    return t
end

--[[
    按键排序字典
    @param t table 字典
    @param comp function 比较函数
    @return table 排序后的键数组
]]
function _M.sort_keys(t, comp)
    if type(t) ~= "table" then return {} end
    local keys = {}
    for k in pairs(t) do
        table_insert(keys, k)
    end
    table_sort(keys, comp)
    return keys
end

--------------------------------------------------------------------------------
-- 深拷贝和比较
--------------------------------------------------------------------------------

--[[
    浅拷贝
    @param t table
    @return table
]]
function _M.copy(t)
    if type(t) ~= "table" then return t end
    local result = {}
    for k, v in pairs(t) do
        result[k] = v
    end
    return result
end

--[[
    深拷贝
    @param t table
    @param seen table 内部用，已访问表
    @return table
]]
function _M.deep_copy(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then
        return seen[t]
    end

    local result = {}
    seen[t] = result

    for k, v in pairs(t) do
        result[_M.deep_copy(k, seen)] = _M.deep_copy(v, seen)
    end

    -- 复制元表
    local mt = getmetatable(t)
    if mt then
        setmetatable(result, _M.deep_copy(mt, seen))
    end

    return result
end

--[[
    合并表（后者覆盖前者）
    @param ... table
    @return table
]]
function _M.merge(...)
    local result = {}
    local args = {...}
    for _, t in ipairs(args) do
        if type(t) == "table" then
            for k, v in pairs(t) do
                if type(v) == "table" and type(result[k]) == "table" then
                    result[k] = _M.merge(result[k], v)
                else
                    result[k] = v
                end
            end
        end
    end
    return result
end

--[[
    深度合并（递归合并嵌套表）
    @param ... table
    @return table
]]
function _M.deep_merge(...)
    return _M.merge(...)
end

--[[
    比较两个表是否相等
    @param t1 table
    @param t2 table
    @return boolean
]]
function _M.equals(t1, t2)
    if t1 == t2 then return true end
    if type(t1) ~= "table" or type(t2) ~= "table" then
        return false
    end

    -- 检查键
    for k in pairs(t1) do
        if t2[k] == nil then return false end
    end
    for k in pairs(t2) do
        if t1[k] == nil then return false end
    end

    -- 比较值
    for k, v1 in pairs(t1) do
        local v2 = t2[k]
        if type(v1) == "table" and type(v2) == "table" then
            if not _M.equals(v1, v2) then
                return false
            end
        else
            if v1 ~= v2 then
                return false
            end
        end
    end

    return true
end

--------------------------------------------------------------------------------
-- 字典操作
--------------------------------------------------------------------------------

--[[
    获取所有键
    @param t table 字典
    @return table
]]
function _M.keys(t)
    if type(t) ~= "table" then return {} end
    local result = {}
    for k in pairs(t) do
        table_insert(result, k)
    end
    return result
end

--[[
    获取所有值
    @param t table 字典
    @return table
]]
function _M.values(t)
    if type(t) ~= "table" then return {} end
    local result = {}
    for _, v in pairs(t) do
        table_insert(result, v)
    end
    return result
end

--[[
    键值对转数组
    @param t table 字典
    @return table {{k1, v1}, {k2, v2}, ...}
]]
function _M.entries(t)
    if type(t) ~= "table" then return {} end
    local result = {}
    for k, v in pairs(t) do
        table_insert(result, {k, v})
    end
    return result
end

--[[
    数组转键值对字典
    @param t table 数组
    @param key_func function (value, index) -> key
    @return table
]]
function _M.key_by(t, key_func)
    if type(t) ~= "table" then return {} end
    local result = {}
    for i, v in ipairs(t) do
        local k = key_func(v, i)
        result[k] = v
    end
    return result
end

--[[
    分组
    @param t table 数组
    @param group_func function (value, index) -> group_key
    @return table {group_key -> {values}}
]]
function _M.group_by(t, group_func)
    if type(t) ~= "table" then return {} end
    local result = {}
    for i, v in ipairs(t) do
        local k = group_func(v, i)
        if not result[k] then
            result[k] = {}
        end
        table_insert(result[k], v)
    end
    return result
end

--[[
    分区（将数组分为两组）
    @param t table 数组
    @param func function 条件函数
    @return table {pass, fail}
]]
function _M.partition(t, func)
    if type(t) ~= "table" then return {}, {} end
    local pass, fail = {}, {}
    for i, v in ipairs(t) do
        if func(v, i) then
            table_insert(pass, v)
        else
            table_insert(fail, v)
        end
    end
    return pass, fail
end

--------------------------------------------------------------------------------
-- 实用函数
--------------------------------------------------------------------------------

--[[
    创建枚举表
    @param ... string 枚举值
    @return table
]]
function _M.enum(...)
    local t = {}
    for i, v in ipairs({...}) do
        t[v] = i
        t[i] = v
    end
    return t
end

--[[
    安全调用函数（捕获错误）
    @param func function
    @param ... any 参数
    @return any, string (结果, 错误)
]]
function _M.pcall(func, ...)
    local ok, result = pcall(func, ...)
    if not ok then
        return nil, tostring(result)
    end
    return result, nil
end

--[[
    尝试调用函数，失败时返回默认值
    @param func function
    @param default any 默认值
    @param ... any 参数
    @return any
]]
function _M.try(func, default, ...)
    local ok, result = pcall(func, ...)
    if ok then
        return result
    end
    return default
end

return _M
