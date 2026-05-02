#!/usr/bin/env lua
--[[
    add_english_translations.lua - 添加缺失的英文翻译

    为已存在的中文描述行添加 @en English 翻译部分。
]]

-- 英文翻译模板
local TRANSLATIONS = {
    -- 布尔检查
    ["检查字符串是否为空"] = "Check if string is empty",
    ["检查字符串是否不为空"] = "Check if string is not empty",
    ["检查字符串是否为空白"] = "Check if string is blank",
    ["检查字符串是否不为空白"] = "Check if string is not blank",
    ["检查是否包含子字符串"] = "Check if string contains substring",
    ["检查是否以指定前缀开头"] = "Check if string starts with prefix",
    ["检查是否以指定后缀结尾"] = "Check if string ends with suffix",
    ["检查字符串是否为数字"] = "Check if string is numeric",
    ["检查字符串是否为整数"] = "Check if string is integer",
    ["检查字符串是否为字母"] = "Check if string is alphabetic",
    ["检查字符串是否为字母或数字"] = "Check if string is alphanumeric",

    -- 字符串处理
    ["去除首尾空白字符"] = "Trim whitespace from both ends",
    ["去除开头空白"] = "Trim leading whitespace",
    ["去除结尾空白"] = "Trim trailing whitespace",
    ["去除左侧空白字符"] = "Trim whitespace from left side",
    ["去除右侧空白字符"] = "Trim whitespace from right side",
    ["去除所有空白"] = "Remove all whitespace",
    ["压缩连续空白"] = "Collapse consecutive whitespace",
    ["转换为小写"] = "Convert to lowercase",
    ["转换为大写"] = "Convert to uppercase",
    ["首字母大写"] = "Capitalize first character",
    ["转换为驼峰命名"] = "Convert to camelCase",
    ["转换为蛇形命名"] = "Convert to snake_case",
    ["转换为短横线命名"] = "Convert to kebab-case",

    -- 字符串操作
    ["分割字符串"] = "Split string by delimiter",
    ["连接字符串数组"] = "Join string array",
    ["重复字符串"] = "Repeat string",
    ["重复字符串 N 次"] = "Repeat string N times",
    ["反转字符串"] = "Reverse string",
    ["截取子字符串"] = "Get substring",
    ["获取左侧子串"] = "Get left substring",
    ["获取右侧子串"] = "Get right substring",
    ["截断字符串"] = "Truncate string to max length",
    ["左侧填充"] = "Pad string on left",
    ["右侧填充"] = "Pad string on right",

    -- 查找替换
    ["查找子字符串首次出现位置"] = "Find first occurrence of substring",
    ["查找子字符串最后出现位置"] = "Find last occurrence of substring",
    ["替换字符串"] = "Replace substring/pattern",
    ["替换所有匹配"] = "Replace all occurrences",
    ["格式化字符串"] = "Format string",
    ["模板替换"] = "Template replacement",
    ["字符串插值"] = "String interpolation",

    -- 统计
    ["统计字符数量"] = "Count characters",
    ["统计子字符串出现次数"] = "Count occurrences of substring",
    ["获取字符类型"] = "Get character type",

    -- 转义
    ["转义正则模式"] = "Escape pattern characters",
    ["转义 Lua 字符串"] = "Escape Lua string",

    -- URL/编码
    ["URL 编码"] = "URL encode",
    ["URL 解码"] = "URL decode",
    ["Base64 编码"] = "Base64 encode",
    ["Base64 解码"] = "Base64 decode",

    -- HTML
    ["HTML 转义"] = "HTML escape",
    ["HTML 反转义"] = "HTML unescape",
    ["移除 HTML 标签"] = "Strip HTML tags",

    -- 邮件
    ["验证邮箱地址"] = "Validate email address",
    ["提取邮箱域名"] = "Extract email domain",
    ["隐藏邮箱地址"] = "Mask email address",
    ["提取显示名称"] = "Extract display name from address",

    -- 杂项
    ["生成随机字符串"] = "Generate random string",
    ["转换为布尔值"] = "Convert to boolean",
    ["生成 UUID"] = "Generate UUID",
    ["生成 UUID v4"] = "Generate UUID v4",

    -- OAuth
    ["获取授权 URL"] = "Get authorization URL",
    ["兑换授权码"] = "Exchange authorization code",
    ["刷新访问令牌"] = "Refresh access token",
    ["撤销授权"] = "Revoke authorization",
    ["获取用户信息"] = "Get user info",
}

--- 处理文件
local function process_file(filepath)
    local file = io.open(filepath, "r")
    if not file then
        return 0
    end

    local lines = {}
    for line in file:lines() do
        table.insert(lines, line)
    end
    file:close()

    local modified = 0

    for i, line in ipairs(lines) do
        -- 检查是否是 --- 描述行（以 --- 开头）
        if line:match("^%s*---") and not line:match("@en") then
            -- 提取中文描述
            local cn = line:match("^%s*---%s*(.+)")

            -- 查找对应的英文翻译
            for cn_phrase, en_phrase in pairs(TRANSLATIONS) do
                if cn and cn:find(cn_phrase, 1, true) then
                    -- 替换为双语格式
                    local new_line = line:gsub(cn_phrase, cn_phrase .. " @en " .. en_phrase)
                    if new_line ~= line then
                        lines[i] = new_line
                        modified = modified + 1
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

-- 主逻辑
local args = {...}
if #args < 1 then
    print("Usage: lua add_english_translations.lua <filepath> [filepath2 ...]")
    os.exit(1)
end

local total = 0
for _, filepath in ipairs(args) do
    print("Processing: " .. filepath)
    local count = process_file(filepath)
    if count > 0 then
        print(("  Added %d translations"):format(count))
        total = total + count
    else
        print("  No changes")
    end
end

print(("\nTotal: %d translations added"):format(total))
