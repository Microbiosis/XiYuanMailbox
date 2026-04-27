--[[
    Mail Template Module
    邮件模板模块
    Lua 5.5 Features Used:
    - table.create() - 高效表创建
    - 整数除法 // - 整除运算符
    - 内置位运算 - &, |, ~, <<, >>
    - goto 语句 - 简化控制流

    Provides mail template parsing and rendering, supports variables, conditions, loops
    提供邮件模板解析和渲染功能，支持变量、条件、循环

    Author: Microbiosis (明微)
]]
local _M = {}
-- ============================================================================
-- Dependencies / 依赖项
-- ============================================================================
-- Security utilities module / 安全工具模块
local common = require("xiyuan.lib.utils.common")
-- ============================================================================
-- 存储
-- ============================================================================
local templates = {}
-- ============================================================================
-- 工具函数
-- ============================================================================
--- 字符串裁剪
local function trim(str)
    return string.match(str or "", "^%s*(.-)%s*$") or ""
end
--- 检查是否为空
local function is_empty(str)
    return str == nil or str == ""
end
--- 深拷贝表
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return setmetatable(copy, getmetatable(obj))
end
--- 验证模板ID
local function validate_template_id(template_id)
    if is_empty(template_id) then
        return false, "模板ID不能为空"
    end
    if not string.match(template_id, "^[a-zA-Z][a-zA-Z0-9_]*$") then
        return false, "模板ID只能包含字母、数字和下划线，且必须以字母开头"
    end
    return true, nil
end
--- 验证模板
local function validate_template(template)
    if type(template) ~= "table" then
        return false, "模板必须是表类型"
    end
    if is_empty(template.id) then
        return false, "模板ID不能为空"
    end
    if is_empty(template.name) then
        return false, "模板名称不能为空"
    end
    if is_empty(template.subject) then
        return false, "邮件主题不能为空"
    end

    local valid, err = validate_template_id(template.id)
    if not valid then
        return false, err
    end

    if templates[template.id] then
        return false, "模板ID已存在: " .. template.id
    end

    return true, nil
end
-- ============================================================================
-- 变量替换引擎
-- ============================================================================
--- 渲染简单变量 {{variable}}
local function render_simple_vars(content, variables)
    if is_empty(content) or type(variables) ~= "table" then
        return content or ""
    end

    return string.gsub(content, "{{([^}]+)}}", function(var_name)
        var_name = trim(var_name)
        -- 跳过条件块和循环块标签
        if string.match(var_name, "^#") then
            return "{{" .. var_name .. "}}"
        end
        local value = variables[var_name]
        if value == nil then
            return ""
        end
        return tostring(value)
    end)
end
--- 渲染条件块 {{#if condition}}...{{/if}}
local function render_conditionals(content, variables)
    if is_empty(content) then
        return ""
    end

    -- 处理 #if 条件块
    content = string.gsub(content, "{{#if%s+([^}]+)}}", function(condition)
        condition = trim(condition)
        local value = variables[condition]
        local is_true = value ~= nil and value ~= false and value ~= ""
        return is_true and "\001IF_TRUE\001" or "\001IF_FALSE\001"
    end)

    -- 替换条件内容
    local result = {}
    local i = 1
    while i <= #content do
        local if_true_pos = string.find(content, "\001IF_TRUE\001", i, true)
        local if_false_pos = string.find(content, "\001IF_FALSE\001", i, true)
        local end_pos = string.find(content, "{{/if}}", i, true)

        if not end_pos then
            table.insert(result, content:sub(i))
            break
        end

        local nearest_pos = nil
        local is_true_block = false

        if if_true_pos and (not if_false_pos or if_true_pos < if_false_pos) then
            nearest_pos = if_true_pos
            is_true_block = true
        elseif if_false_pos then
            nearest_pos = if_false_pos
            is_true_block = false
        end

        if nearest_pos and nearest_pos < end_pos then
            if nearest_pos > i then
                table.insert(result, content:sub(i, nearest_pos - 1))
            end

            local block_start = nearest_pos + (#"\001IF_TRUE\001" + 1)
            local block_end = end_pos - 1
            local block_content = content:sub(block_start, block_end)

            if is_true_block then
                local rendered = render_conditionals(block_content, variables)
                rendered = render_simple_vars(rendered, variables)
                table.insert(result, rendered)
            end

            i = end_pos + #"{{/if}}"
        else
            if end_pos > i then
                table.insert(result, content:sub(i, end_pos - 1))
            end
            i = end_pos + #"{{/if}}"
        end
    end

    return table.concat(result)
end
--- 渲染循环块 {{#each items}}...{{/each}}
local function render_loops(content, variables)
    if is_empty(content) then
        return ""
    end

    local function process_content(c)
        local result = {}
        local i = 1

        while i <= #c do
            local each_pos = string.find(c, "{{#each%s+([^}]+)}}", i, true)
            local end_pos = string.find(c, "{{/each}}", i, true)

            if not each_pos then
                if end_pos then
                    result[#result + 1] = c:sub(i, end_pos - 1)
                    i = end_pos + #"{{/each}}"
                else
                    result[#result + 1] = c:sub(i)
                    break
                end
            elseif end_pos and (each_pos >= end_pos or each_pos > end_pos) then
                result[#result + 1] = c:sub(i, end_pos - 1)
                i = end_pos + #"{{/each}}"
            else
                local var_name = c:match("{{#each%s+([^}]+)}}", each_pos)
                if each_pos > i then
                    result[#result + 1] = c:sub(i, each_pos - 1)
                end

                local block_start = each_pos + #string.format("{{#each %s}}", var_name)
                local block_end = end_pos - 1
                local block_content = c:sub(block_start, block_end)

                local items = variables[trim(var_name)]
                if type(items) == "table" then
                    local index = 1
                    for _, item in ipairs(items) do
                        local item_vars = deep_copy(variables)
                        item_vars[var_name] = item
                        item_vars["@index"] = index
                        item_vars["@first"] = (index == 1)
                        item_vars["@last"] = (index == #items)

                        if type(item) == "table" then
                            for k, v in pairs(item) do
                                item_vars[k] = v
                            end
                        else
                            item_vars["@value"] = item
                        end

                        local rendered = render_conditionals(block_content, item_vars)
                        rendered = render_simple_vars(rendered, item_vars)
                        result[#result + 1] = rendered

                        index = index + 1
                    end
                end

                i = end_pos + #"{{/each}}"
            end
        end

        return table.concat(result)
    end

    return process_content(content)
end
--- 主渲染函数
local function render(content, variables)
    if is_empty(content) then
        return ""
    end

    -- 第一遍：循环（可能包含条件）
    content = render_loops(content, variables)
    -- 第二遍：条件
    content = render_conditionals(content, variables)
    -- 第三遍：简单变量
    content = render_simple_vars(content, variables)

    return content
end
-- ============================================================================
-- 模板管理器
-- ============================================================================
--- 注册模板
function _M.register(template)
    local valid, err = validate_template(template)
    if not valid then
        return false, err
    end

    templates[template.id] = {
        id = template.id,
        name = template.name,
        description = template.description or "",
        subject = template.subject,
        body = template.body or "",
        headers = template.headers or {},
        created_at = template.created_at or os.time(),
        updated_at = os.time(),
    }

    return true
end
--- 移除模板
function _M.unregister(template_id)
    if templates[template_id] then
        templates[template_id] = nil
        return true
    end
    return false
end
--- 获取模板
function _M.get(template_id)
    return templates[template_id]
end
--- 获取所有模板
function _M.get_all()
    local result = {}
    for _, template in pairs(templates) do
        table.insert(result, {
            id = template.id,
            name = template.name,
            description = template.description,
            subject = template.subject,
        })
    end
    return result
end
--- 渲染模板
function _M.render(template_id, variables)
    local template = templates[template_id]
    if not template then
        return nil, "模板不存在: " .. template_id
    end

    variables = variables or {}

    -- 添加内置变量
    variables._now = os.time()
    variables._date = os.date("%Y-%m-%d")
    variables._time = os.date("%H:%M:%S")
    variables._datetime = os.date("%Y-%m-%d %H:%M:%S")

    local result = {
        subject = render(template.subject, variables),
        body = render(template.body, variables),
        headers = {},
    }

    -- 渲染头部
    if template.headers then
        for k, v in pairs(template.headers) do
            result.headers[k] = render(v, variables)
        end
    end

    return result
end
--- 渲染内容
function _M.render_content(content, variables)
    return render(content, variables)
end
-- ============================================================================
-- 内置模板
-- ============================================================================
-- 注册内置模板
_M.register({
    id = "welcome",
    name = "欢迎邮件",
    subject = "欢迎使用 {{app_name}}",
    body = [[
亲爱的 {{name}}，
欢迎使用 {{app_name}}！
您的账号已成功创建，以下是您的账号信息：
- 用户名：{{username}}
- 邮箱：{{email}}
- 注册时间：{{register_date}}
现在开始探索 {{app_name}} 的功能吧！
如有疑问，请联系我们的支持团队。
祝您使用愉快！
{{app_name}} 团队
{{company_name}}
    ]],
    headers = {
        ["X-Template"] = "welcome",
    }
})
_M.register({
    id = "password_reset",
    name = "密码重置",
    subject = "{{app_name}} 密码重置请求",
    body = [[
您好 {{name}}，
我们收到了您的密码重置请求。如果您没有请求此操作，请忽略此邮件。
要重置您的密码，请点击以下链接：
{{reset_link}}
此链接将在 {{expire_time}} 后过期。
如果您有任何问题，请联系我们的支持团队。
{{app_name}} 团队
    ]],
    headers = {
        ["X-Template"] = "password_reset",
    }
})
_M.register({
    id = "notification",
    name = "通知邮件",
    subject = "{{title}}",
    body = [[
{{#if name}}
您好 {{name}}，
{{/if}}
{{content}}
{{#if action_url}}
您可以点击以下链接查看详情：
{{action_url}}
{{/if}}
{{#if footer}}
---
{{footer}}
{{/if}}
    ]],
})
_M.register({
    id = "newsletter",
    name = "新闻通讯",
    subject = "{{subject}}",
    body = [[
{{#if subscriber_name}}
亲爱的 {{subscriber_name}}，
{{/if}}
{{intro}}
{{#each articles}}
【{{@index}}. {{title}}】
{{summary}}
阅读更多: {{url}}
---
{{/each}}
{{outro}}
{{#if unsubscribe_url}}
退订: {{unsubscribe_url}}
{{/if}}
    ]],
})
_M.register({
    id = "auto_reply",
    name = "自动回复",
    subject = "Re: {{original_subject}}",
    body = [[
您好，
感谢您的来信。我目前{{status_message}}，将{{return_info}}返回。
{{custom_message}}
如有紧急事项，请联系 {{contact_name}} ({{contact_email}})。
感谢您的理解！
{{sender_name}}
    ]],
    headers = {
        ["X-Auto-Reply"] = "yes",
        ["Auto-Submitted"] = "auto-replied",
    }
})
-- ============================================================================
-- 文件操作
-- ============================================================================
--- 从文件加载模板
function _M.load_from_file(filepath)
    local f, err = io.open(filepath, "r")
    if not f then
        return false, "无法打开文件: " .. tostring(err)
    end

    local content = f:read("*all")
    f:close()

    -- Use safe code loading instead of loadstring
    -- 使用安全的代码加载替代 loadstring
    local chunk, load_err = common.safe_load(content, filepath)
    if not chunk then
        return false, "模板文件语法错误: " .. tostring(load_err)
    end

    local success, result = pcall(chunk)
    if not success then
        return false, "模板文件执行错误: " .. tostring(result)
    end

    if type(result) ~= "table" then
        return false, "模板文件必须返回表"
    end

    -- 注册模板
    if result.id then
        return _M.register(result)
    elseif #result > 0 then
        local count = 0
        for _, template in ipairs(result) do
            local ok = _M.register(template)
            if ok then
                count = count + 1
            end
        end
        return count
    end

    return false, "无效的模板文件"
end
--- 保存模板到文件
function _M.save_to_file(template_id, filepath)
    local template = templates[template_id]
    if not template then
        return false, "模板不存在: " .. template_id
    end

    local f, err = io.open(filepath, "w")
    if not f then
        return false, "无法创建文件: " .. tostring(err)
    end

    local content = string.format(
        [[return {
    id = "%s",
    name = "%s",
    description = "%s",
    subject = [=[%s]=],
    body = [=[%s]=],
    headers = {
%s    },
}
    ]],
        template.id,
        template.name,
        template.description or "",
        template.subject,
        template.body,
        (function()
            local lines = {}
            for k, v in pairs(template.headers or {}) do
                lines[#lines + 1] = string.format('        ["%s"] = "%s"', k, v)
            end
            return table.concat(lines, ",\n")
        end)()
    )

    f:write(content)
    f:close()

    return true
end
return _M
