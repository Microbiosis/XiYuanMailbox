#!/usr/bin/env lua
--[[
    batch_fix_comments.lua - 批量修复函数注释格式

    为缺少 --- 描述行的函数批量补充双语描述。
]]

-- 函数描述模板（完整）
local TEMPLATES = {
    is_empty = {"检查字符串是否为空", "Check if string is empty"},
    is_not_empty = {"检查字符串是否不为空", "Check if string is not empty"},
    is_blank = {"检查字符串是否为空白", "Check if string is blank"},
    is_not_blank = {"检查字符串是否不为空白", "Check if string is not blank"},
    trim = {"去除首尾空白字符", "Trim whitespace from both ends"},
    ltrim = {"去除左侧空白字符", "Trim whitespace from left side"},
    rtrim = {"去除右侧空白字符", "Trim whitespace from right side"},
    remove_whitespace = {"移除所有空白字符", "Remove all whitespace characters"},
    collapse_whitespace = {"合并连续空白字符", "Collapse consecutive whitespace"},
    lower = {"转换为小写", "Convert to lowercase"},
    upper = {"转换为大写", "Convert to uppercase"},
    capitalize = {"首字母大写", "Capitalize first character"},
    camel_case = {"转换为驼峰命名", "Convert to camelCase"},
    snake_case = {"转换为蛇形命名", "Convert to snake_case"},
    kebab_case = {"转换为短横线命名", "Convert to kebab-case"},
    split = {"分割字符串", "Split string by delimiter"},
    join = {"连接字符串数组", "Join string array"},
    repeat_str = {"重复字符串 N 次", "Repeat string N times"},
    reverse = {"反转字符串", "Reverse string"},
    substr = {"截取子字符串", "Get substring"},
    left = {"获取左侧子串", "Get left substring"},
    right = {"获取右侧子串", "Get right substring"},
    truncate = {"截断字符串", "Truncate string to max length"},
    pad_left = {"左侧填充", "Pad string on left"},
    pad_right = {"右侧填充", "Pad string on right"},
    contains = {"检查是否包含子字符串", "Check if string contains substring"},
    starts_with = {"检查是否以指定前缀开头", "Check if string starts with prefix"},
    ends_with = {"检查是否以指定后缀结尾", "Check if string ends with suffix"},
    index_of = {"查找子字符串首次出现位置", "Find first occurrence of substring"},
    last_index_of = {"查找子字符串最后出现位置", "Find last occurrence of substring"},
    replace = {"替换字符串", "Replace substring/pattern"},
    replace_all = {"替换所有匹配", "Replace all occurrences"},
    format = {"格式化字符串", "Format string"},
    template = {"模板替换", "Template replacement"},
    interpolate = {"字符串插值", "String interpolation"},
    char_count = {"统计字符数量", "Count characters"},
    count = {"统计子字符串出现次数", "Count occurrences of substring"},
    char_type = {"获取字符类型", "Get character type"},
    escape_pattern = {"转义正则模式", "Escape pattern characters"},
    escape_lua = {"转义 Lua 字符串", "Escape Lua string"},
    url_encode = {"URL 编码", "URL encode"},
    url_decode = {"URL 解码", "URL decode"},
    base64_encode = {"Base64 编码", "Base64 encode"},
    base64_decode = {"Base64 解码", "Base64 decode"},
    html_escape = {"HTML 转义", "HTML escape"},
    html_unescape = {"HTML 反转义", "HTML unescape"},
    strip_tags = {"移除 HTML 标签", "Strip HTML tags"},
    is_valid_email = {"验证邮箱地址", "Validate email address"},
    extract_email_domain = {"提取邮箱域名", "Extract email domain"},
    mask_email = {"隐藏邮箱地址", "Mask email address"},
    extract_display_name = {"提取显示名称", "Extract display name from address"},
    random = {"生成随机字符串", "Generate random string"},
    to_boolean = {"转换为布尔值", "Convert to boolean"},
    uuid = {"生成 UUID v4", "Generate UUID v4"},

    -- OAuth 相关
    get_auth_url = {"获取授权 URL", "Get authorization URL"},
    exchange_code = {"兑换授权码", "Exchange authorization code"},
    refresh_token = {"刷新访问令牌", "Refresh access token"},
    revoke = {"撤销授权", "Revoke authorization"},
    get_userinfo = {"获取用户信息", "Get user info"},

    -- 账户相关
    get_account = {"获取账户信息", "Get account info"},
    update_account = {"更新账户信息", "Update account info"},
    delete_account = {"删除账户", "Delete account"},
    list_folders = {"列出文件夹", "List folders"},
    create_folder = {"创建文件夹", "Create folder"},
    delete_folder = {"删除文件夹", "Delete folder"},
    get_quota = {"获取配额信息", "Get quota info"},

    -- 邮件相关
    send_mail = {"发送邮件", "Send mail"},
    fetch_mail = {"获取邮件", "Fetch mail"},
    delete_mail = {"删除邮件", "Delete mail"},
    move_mail = {"移动邮件", "Move mail"},
    copy_mail = {"复制邮件", "Copy mail"},
    mark_read = {"标记已读", "Mark as read"},
    mark_unread = {"标记未读", "Mark as unread"},
    add_flag = {"添加标记", "Add flag"},
    remove_flag = {"移除标记", "Remove flag"},
    search = {"搜索邮件", "Search mails"},
    sync = {"同步邮件", "Sync mails"},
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
    local i = 1

    while i <= #lines do
        -- 查找 -- @function 行（可能有缩进）
        if lines[i]:match("^%s*-- @function") then
            -- 检查前一行是否是 --- 描述行
            local has_desc = (i > 1) and lines[i-1]:match("^%s*---")

            if not has_desc then
                -- 提取函数名
                local func_name = lines[i]:match("@function%s+([%w_]+)")
                if not func_name then
                    func_name = lines[i]:match("@function%s+[%w_]+%.([%w_]+)")
                end

                if func_name then
                    local template = TEMPLATES[func_name]
                    local cn, en

                    if template then
                        cn, en = template[1], template[2]
                    else
                        -- 自动生成
                        cn = "功能函数"
                        en = func_name
                    end

                    -- 在 -- @function 前插入 --- 描述行
                    local insert_line = ("--- %s @en %s"):format(cn, en)
                    table.insert(lines, i, insert_line)
                    print(("  + %s: %s"):format(func_name, cn))
                    modified = modified + 1
                end
            end
        end
        i = i + 1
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
    print("Usage: lua batch_fix_comments.lua <filepath> [filepath2 ...]")
    os.exit(1)
end

local total = 0
for _, filepath in ipairs(args) do
    print("Processing: " .. filepath)
    local count = process_file(filepath)
    if count > 0 then
        print(("  Modified: %d functions"):format(count))
        total = total + count
    else
        print("  No changes")
    end
    print()
end

print(("Total modified: %d functions"):format(total))
