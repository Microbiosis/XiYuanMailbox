#!/usr/bin/env lua
--[[
    fix_missing_descriptions.lua - 补充缺少的函数描述行

    为 XiYuanStrings.lua 等文件中缺少 --- 描述行的函数补充双语描述。
]]

-- 函数描述模板
local TEMPLATES = {
    -- 字符串检查函数
    is_empty = {desc_cn = "检查字符串是否为空", desc_en = "Check if string is empty"},
    is_not_empty = {desc_cn = "检查字符串是否不为空", desc_en = "Check if string is not empty"},
    is_blank = {desc_cn = "检查字符串是否为空白", desc_en = "Check if string is blank"},
    is_not_blank = {desc_cn = "检查字符串是否不为空白", desc_en = "Check if string is not blank"},

    -- 字符串处理函数
    remove_whitespace = {desc_cn = "移除所有空白字符", desc_en = "Remove all whitespace characters"},
    collapse_whitespace = {desc_cn = "合并连续空白字符", desc_en = "Collapse consecutive whitespace"},
    lower = {desc_cn = "转换为小写", desc_en = "Convert to lowercase"},
    upper = {desc_cn = "转换为大写", desc_en = "Convert to uppercase"},

    -- 其他函数
    -- 将在运行时根据函数名自动生成
}

local DEFAULT_TEMPLATE = {desc_cn = "函数功能", desc_en = "Function"}

--- 自动生成描述
local function auto_generate_desc(func_name)
    if TEMPLATES[func_name] then
        return TEMPLATES[func_name]
    end

    -- 根据函数名推断
    local desc = func_name
    if func_name:match("^is_") then
        desc = "检查" .. func_name:gsub("^is_", "")
    elseif func_name:match("^has_") then
        desc = "检查是否包含" .. func_name:gsub("^has_", "")
    elseif func_name:match("^get_") then
        desc = "获取" .. func_name:gsub("^get_", "")
    elseif func_name:match("^set_") then
        desc = "设置" .. func_name:gsub("^set_", "")
    elseif func_name:match("^add_") then
        desc = "添加" .. func_name:gsub("^add_", "")
    elseif func_name:match("^remove_") then
        desc = "移除" .. func_name:gsub("^remove_", "")
    elseif func_name:match("^create_") then
        desc = "创建" .. func_name:gsub("^create_", "")
    elseif func_name:match("^delete_") then
        desc = "删除" .. func_name:gsub("^delete_", "")
    elseif func_name:match("^update_") then
        desc = "更新" .. func_name:gsub("^update_", "")
    elseif func_name:match("_count$") then
        desc = "统计数量"
    elseif func_name:match("_index$") then
        desc = "获取索引"
    elseif func_name:match("_name$") then
        desc = "获取名称"
    else
        desc = "功能函数"
    end

    return {desc_cn = desc, desc_en = func_name}
end

--- 处理文件
local function process_file(filepath)
    local file = io.open(filepath, "r")
    if not file then
        print("Cannot open: " .. filepath)
        return false
    end

    local lines = {}
    for line in file:lines() do
        table.insert(lines, line)
    end
    file:close()

    local modified = false

    for i = 1, #lines do
        -- 查找 -- @function 行
        if lines[i]:match("^%s*-- @function") then
            -- 检查前一行是否是 --- 描述行
            local has_desc = i > 1 and lines[i - 1]:match("^%s*---")

            if not has_desc then
                -- 提取函数名
                local func_name = lines[i]:match("@function%s+([%w_]+)")
                if not func_name then
                    func_name = lines[i]:match("@function%s+[%w_]+%.([%w_]+)")
                end

                if func_name then
                    local template = TEMPLATES[func_name] or auto_generate_desc(func_name)

                    -- 在 -- @function 前插入 --- 描述行
                    local insert_line = string.format("--- %s @en %s", template.desc_cn, template.desc_en)
                    table.insert(lines, i, insert_line)
                    print(string.format("  + Added: %s (%s)", func_name, template.desc_cn))
                    modified = true
                end
            end
        end
    end

    if modified then
        local file = io.open(filepath, "w")
        if file then
            for _, line in ipairs(lines) do
                file:write(line, "\n")
            end
            file:close()
            return true
        end
    end

    return false
end

-- 主逻辑
local filepath = arg and arg[1]
if not filepath then
    print("Usage: lua fix_missing_descriptions.lua <filepath>")
    os.exit(1)
end

print("Processing: " .. filepath)
if process_file(filepath) then
    print("Done: " .. filepath)
else
    print("No changes: " .. filepath)
end
