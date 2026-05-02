#!/usr/bin/env lua
--[[
    batch_annotate.lua - 批量注释补全脚本（纯 Lua）

    用法: lua scripts/batch_annotate.lua <module_name>

    自动为缺少 LDoc 注释的函数添加基础注释模板。
]]

-- 常用函数描述模板
local TEMPLATES = {
    -- 布尔检查函数
    is_empty = {desc_cn = "检查字符串是否为空", desc_en = "Check if string is empty", params = "str", returns = "boolean"},
    is_not_empty = {desc_cn = "检查字符串是否不为空", desc_en = "Check if string is not empty", params = "str", returns = "boolean"},
    is_blank = {desc_cn = "检查字符串是否为空白", desc_en = "Check if string is blank", params = "str", returns = "boolean"},
    is_not_blank = {desc_cn = "检查字符串是否不为空白", desc_en = "Check if string is not blank", params = "str", returns = "boolean"},
    contains = {desc_cn = "检查是否包含子字符串", desc_en = "Check if string contains substring", params = "str, substring", returns = "boolean"},
    starts_with = {desc_cn = "检查是否以指定前缀开头", desc_en = "Check if string starts with prefix", params = "str, prefix", returns = "boolean"},
    ends_with = {desc_cn = "检查是否以指定后缀结尾", desc_en = "Check if string ends with suffix", params = "str, suffix", returns = "boolean"},

    -- 字符串处理函数
    trim = {desc_cn = "去除首尾空白字符", desc_en = "Trim whitespace from both ends", params = "str", returns = "string"},
    ltrim = {desc_cn = "去除左侧空白字符", desc_en = "Trim whitespace from left side", params = "str", returns = "string"},
    rtrim = {desc_cn = "去除右侧空白字符", desc_en = "Trim whitespace from right side", params = "str", returns = "string"},
    lower = {desc_cn = "转换为小写", desc_en = "Convert to lowercase", params = "str", returns = "string"},
    upper = {desc_cn = "转换为大写", desc_en = "Convert to uppercase", params = "str", returns = "string"},
    capitalize = {desc_cn = "首字母大写", desc_en = "Capitalize first character", params = "str", returns = "string"},
    reverse = {desc_cn = "反转字符串", desc_en = "Reverse string", params = "str", returns = "string"},
    split = {desc_cn = "分割字符串", desc_en = "Split string by delimiter", params = "str, delim", returns = "table"},
    join = {desc_cn = "连接字符串数组", desc_en = "Join string array", params = "arr, sep", returns = "string"},
    replace = {desc_cn = "替换字符串", desc_en = "Replace substring/pattern", params = "str, pattern, replacement", returns = "string"},
    replace_all = {desc_cn = "替换所有匹配", desc_en = "Replace all occurrences", params = "str, pattern, replacement", returns = "string"},
    index_of = {desc_cn = "查找子字符串首次出现位置", desc_en = "Find first occurrence of substring", params = "str, substring", returns = "number"},
    last_index_of = {desc_cn = "查找子字符串最后出现位置", desc_en = "Find last occurrence of substring", params = "str, substring", returns = "number"},
    count = {desc_cn = "统计子字符串出现次数", desc_en = "Count occurrences of substring", params = "str, substring", returns = "number"},
    char_count = {desc_cn = "统计字符数量", desc_en = "Count characters", params = "str", returns = "number"},
    substr = {desc_cn = "截取子字符串", desc_en = "Get substring", params = "str, start, length", returns = "string"},
    left = {desc_cn = "获取左侧子串", desc_en = "Get left substring", params = "str, length", returns = "string"},
    right = {desc_cn = "获取右侧子串", desc_en = "Get right substring", params = "str, length", returns = "string"},
    truncate = {desc_cn = "截断字符串", desc_en = "Truncate string to max length", params = "str, max_length", returns = "string"},
    pad_left = {desc_cn = "左侧填充", desc_en = "Pad string on left", params = "str, length, char", returns = "string"},
    pad_right = {desc_cn = "右侧填充", desc_en = "Pad string on right", params = "str, length, char", returns = "string"},
    repeat_str = {desc_cn = "重复字符串", desc_en = "Repeat string N times", params = "str, count", returns = "string"},
    format = {desc_cn = "格式化字符串", desc_en = "Format string", params = "fmt, ...", returns = "string"},
    template = {desc_cn = "模板替换", desc_en = "Template replacement", params = "str, data", returns = "string"},
    interpolate = {desc_cn = "字符串插值", desc_en = "String interpolation", params = "str, data", returns = "string"},
    camel_case = {desc_cn = "转换为驼峰命名", desc_en = "Convert to camelCase", params = "str", returns = "string"},
    snake_case = {desc_cn = "转换为蛇形命名", desc_en = "Convert to snake_case", params = "str", returns = "string"},
    kebab_case = {desc_cn = "转换为短横线命名", desc_en = "Convert to kebab-case", params = "str", returns = "string"},
    escape_pattern = {desc_cn = "转义正则模式", desc_en = "Escape pattern characters", params = "str", returns = "string"},
    escape_lua = {desc_cn = "转义 Lua 字符串", desc_en = "Escape Lua string", params = "str", returns = "string"},
    char_type = {desc_cn = "获取字符类型", desc_en = "Get character type", params = "char", returns = "string"},
    remove_whitespace = {desc_cn = "移除所有空白字符", desc_en = "Remove all whitespace", params = "str", returns = "string"},
    collapse_whitespace = {desc_cn = "合并连续空白", desc_en = "Collapse consecutive whitespace", params = "str", returns = "string"},

    -- URL/编码函数
    url_encode = {desc_cn = "URL 编码", desc_en = "URL encode", params = "str", returns = "string"},
    url_decode = {desc_cn = "URL 解码", desc_en = "URL decode", params = "str", returns = "string"},
    base64_encode = {desc_cn = "Base64 编码", desc_en = "Base64 encode", params = "str", returns = "string"},
    base64_decode = {desc_cn = "Base64 解码", desc_en = "Base64 decode", params = "str", returns = "string"},

    -- HTML 函数
    html_escape = {desc_cn = "HTML 转义", desc_en = "HTML escape", params = "str", returns = "string"},
    html_unescape = {desc_cn = "HTML 反转义", desc_en = "HTML unescape", params = "str", returns = "string"},
    strip_tags = {desc_cn = "移除 HTML 标签", desc_en = "Strip HTML tags", params = "str", returns = "string"},

    -- 邮件函数
    is_valid_email = {desc_cn = "验证邮箱地址", desc_en = "Validate email address", params = "email", returns = "boolean"},
    extract_email_domain = {desc_cn = "提取邮箱域名", desc_en = "Extract email domain", params = "email", returns = "string"},
    mask_email = {desc_cn = "隐藏邮箱地址", desc_en = "Mask email address", params = "email", returns = "string"},
    extract_display_name = {desc_cn = "提取显示名称", desc_en = "Extract display name from address", params = "address", returns = "string, string"},

    -- 杂项
    random = {desc_cn = "生成随机字符串", desc_en = "Generate random string", params = "length", returns = "string"},
    to_boolean = {desc_cn = "转换为布尔值", desc_en = "Convert to boolean", params = "str", returns = "boolean"},
    uuid = {desc_cn = "生成 UUID", desc_en = "Generate UUID v4", params = "", returns = "string"},
}

local DEFAULT_TEMPLATE = {desc_cn = "函数功能", desc_en = "Function", params = "...", returns = "nil"}

--- 生成 LDoc 注释块
local function generate_ldoc(func_name, param_type)
    local template = TEMPLATES[func_name] or DEFAULT_TEMPLATE
    param_type = param_type or "string"

    return string.format(
        "---\n%s @en %s\n-- @function %s\n-- @tparam %s %s @en %s\n-- @treturn %s @en %s\n",
        template.desc_cn, template.desc_en,
        func_name,
        param_type, template.params, template.params,
        template.returns, template.desc_cn
    )
end

--- 处理单个文件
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
    local i = 1

    while i <= #lines do
        local line = lines[i]

        -- 检查是否是函数定义
        local is_func = line:match("^function%s+") or line:match("^local%s+function%s+")
        if is_func then
            -- 检查前一行是否是 --- 注释
            local prev_line = i > 1 and lines[i - 1] or ""
            local needs_comment = not prev_line:match("^%s*---")

            -- 提取函数名
            local func_name = line:match("function%s+[%w_]+%.([%w_]+)")
            if not func_name then
                func_name = line:match("function%s+([%w_]+)")
            end
            if not func_name then
                func_name = line:match("local%s+function%s+([%w_]+)")
            end

            -- 提取参数类型提示
            local param_type = "string"
            if func_name then
                -- 根据函数名推断类型
                if func_name:match("^is_") or func_name:match("^has_") or func_name:match("^contains") or func_name:match("^starts") or func_name:match("^ends") then
                    param_type = "string"
                elseif func_name:match("^count") then
                    param_type = "string"
                end
            end

            if needs_comment and func_name then
                local comment = generate_ldoc(func_name, param_type)
                table.insert(lines, i, comment)
                modified = true
                print(string.format("  + Added comment for: %s", func_name))
                i = i + 1
            end
        end
        i = i + 1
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
local module_name = arg and arg[1]
if not module_name then
    print("Usage: lua batch_annotate.lua <module_name>")
    print("Example: lua batch_annotate.lua XiYuanStrings")
    os.exit(1)
end

-- 查找文件
local dirs = {"core", "ui", "protocol", "service", "crypto", "tools", "storage", "platform", "i18n", "templates", "plugins", "events", ""}
local filepath = nil

for _, dir in ipairs(dirs) do
    local path = "src/xiyan/" .. (dir ~= "" and dir .. "/" or "") .. module_name .. ".lua"
    local f = io.open(path, "r")
    if f then
        f:close()
        filepath = path
        break
    end
end

if not filepath then
    print("File not found: " .. module_name)
    os.exit(1)
end

print("Processing: " .. filepath)
if process_file(filepath) then
    print("Done: " .. filepath)
else
    print("No changes: " .. filepath)
end
