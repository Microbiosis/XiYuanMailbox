#!/usr/bin/env lua
--[[
    annotate_XiYuanUtils.lua - XiYuanUtils.lua 专用翻译脚本
]]

local TRANSLATIONS = {
    -- 工具函数
    deep_copy = {"深拷贝表", "Deep copy table"},
    shallow_copy = {"浅拷贝表", "Shallow copy table"},
    clone = {"克隆对象", "Clone object"},
    merge = {"合并表", "Merge tables"},
    equals = {"比较相等", "Compare equality"},
    is_array = {"检查是否为数组", "Check if value is array"},
    is_table = {"检查是否为表", "Check if value is table"},
    is_string = {"检查是否为字符串", "Check if value is string"},
    is_number = {"检查是否为数字", "Check if value is number"},
    is_integer = {"检查是否为整数", "Check if value is integer"},
    is_boolean = {"检查是否为布尔值", "Check if value is boolean"},
    is_nil = {"检查是否为 nil", "Check if value is nil"},
    is_function = {"检查是否为函数", "Check if value is function"},
    is_empty = {"检查是否为空", "Check if value is empty"},
    type_name = {"获取类型名称", "Get type name"},

    -- 值处理
    default = {"获取默认值", "Get default value"},
    nil_coalesce = {"nil 合并运算符", "Nil coalescing operator"},
    between = {"检查值在范围内", "Check if value is between range"},
    clamp = {"限制值在范围内", "Clamp value to range"},
    round = {"四舍五入", "Round to nearest integer"},
    floor = {"向下取整", "Floor to integer"},
    ceil = {"向上取整", "Ceiling to integer"},
    abs = {"获取绝对值", "Get absolute value"},
    min = {"获取最小值", "Get minimum value"},
    max = {"获取最大值", "Get maximum value"},
    sum = {"计算总和", "Calculate sum"},
    average = {"计算平均值", "Calculate average"},

    -- 表操作
    keys = {"获取表所有键", "Get all table keys"},
    values = {"获取表所有值", "Get all table values"},
    pairs_sorted = {"排序键值对迭代", "Sorted pairs iterator"},
    invert = {"反转表键值", "Invert table keys and values"},
    pick = {"选取表字段", "Pick fields from table"},
    omit = {"排除表字段", "Omit fields from table"},
    flatten = {"扁平化表", "Flatten nested table"},
    group_by = {"按字段分组", "Group table by field"},

    -- 函数工具
    compose = {"组合函数", "Compose functions"},
    pipe = {"管道函数", "Pipe functions"},
    curry = {"柯里化函数", "Curry function"},
    memoize = {"记忆化函数", "Memoize function"},
    throttle = {"节流函数", "Throttle function"},
    debounce = {"防抖函数", "Debounce function"},
    once = {"单次执行函数", "Execute function once"},
    partial = {"偏函数应用", "Partial application"},

    -- 时间日期
    now = {"获取当前时间戳", "Get current timestamp"},
    today = {"获取今天的日期", "Get today's date"},
    format_time = {"格式化时间", "Format time"},
    parse_time = {"解析时间字符串", "Parse time string"},
    sleep = {"线程休眠", "Sleep for milliseconds"},

    -- 调试
    dump = {"转储值为字符串", "Dump value to string"},
    inspect = {"检查对象", "Inspect object"},
    trace = {"追踪调用", "Trace function calls"},
    pcall_with_trace = {"带追踪的保护调用", "Protected call with trace"},

    -- UUID
    uuid = {"生成 UUID", "Generate UUID"},
    uuid_v4 = {"生成 UUID v4", "Generate UUID v4"},

    -- 随机
    random = {"生成随机数", "Generate random number"},
    random_string = {"生成随机字符串", "Generate random string"},
    shuffle = {"打乱数组", "Shuffle array"},

    -- 其他
    identity = {"返回自身", "Return identity"},
    constant = {"返回常量", "Return constant"},
    noop = {"空操作", "No operation function"},
    bind = {"绑定上下文", "Bind context"},
    call = {"调用函数", "Call function with arguments"},
}

local function process_file(filepath)
    local file = io.open(filepath, "r")
    if not file then
        print("Cannot open: " .. filepath)
        return 0
    end

    local lines = {}
    for line in file:lines() do
        table.insert(lines, line)
    end
    file:close()

    local modified = 0

    for i, line in ipairs(lines) do
        local func_name = line:match("function XiYuanUtils:([%w_]+)")
        if not func_name then
            func_name = line:match("function XiYuanUtils%.([%w_]+)")
        end
        if not func_name then
            func_name = line:match("local function ([%w_]+)")
        end

        if func_name and TRANSLATIONS[func_name] then
            local has_en = false
            for j = math.max(1, i - 3), i - 1 do
                if lines[j]:match("@en") then
                    has_en = true
                    break
                end
            end

            if not has_en then
                local inserted = false
                for j = math.max(1, i - 3), i - 1 do
                    if lines[j]:match("^%s*---") then
                        lines[j] = lines[j] .. " @en " .. TRANSLATIONS[func_name][2]
                        inserted = true
                        modified = modified + 1
                        print(string.format("  + %s: %s", func_name, TRANSLATIONS[func_name][1]))
                        break
                    elseif lines[j]:match("^%s*--") and not lines[j]:match("^%s*---") then
                        lines[j] = "--- " .. TRANSLATIONS[func_name][1] .. " @en " .. TRANSLATIONS[func_name][2]
                        inserted = true
                        modified = modified + 1
                        print(string.format("  + %s: %s", func_name, TRANSLATIONS[func_name][1]))
                        break
                    end
                end
            end
        end
    end

    if modified > 0 then
        local file = io.open(filepath, "w")
        if file then
            for _, line in ipairs(lines) do
                file:write(line, "\n")
            end
            file:close()
        end
    end

    return modified
end

print("Processing: XiYuanUtils.lua")
local modified = process_file("src/xiyan/core/XiYuanUtils.lua")
print(string.format("\nModified: %d functions", modified))
