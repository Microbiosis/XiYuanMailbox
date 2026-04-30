--[[
    重要联系人模块 / Important Contacts Module

    VIP = Very Important Person / 重要人物
    为重要联系人设置特殊提醒，确保不遗漏关键邮件
    Set special alerts for important contacts to ensure no critical emails are missed

    @module xiyuan.lib.priority
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 重要联系人提醒级别 / Important Contact Alert Levels
_M.ALERT_LEVEL = {
    NORMAL = "normal",        -- 普通提醒 / Normal alert
    STRONG = "strong",       -- 强提醒（声音+震动）/ Strong alert (sound+vibrate)
    URGENT = "urgent",       -- 紧急提醒（持续震动）/ Urgent alert (continuous)
    SILENT = "silent"        -- 静默（仅标记）/ Silent (mark only)
}

-- 重要联系人状态 / Important Contact Status
_M.STATUS = {
    ACTIVE = "active",       -- 激活 / Active
    INACTIVE = "inactive",   -- 未激活 / Inactive
    BLOCKED = "blocked"      -- 已屏蔽 / Blocked
}

-- 默认设置 / Default Settings
_M.DEFAULT_SETTINGS = {
    alert_level = _M.ALERT_LEVEL.STRONG,
    sound_enabled = true,
    vibration_enabled = true,
    notification_enabled = true,
    auto_star = true,
    auto_priority = true,
    mark_important = true,
    bypass_quiet_hours = true  -- 静默时段也提醒
}

--------------------------------------------------------------------------------
-- 重要联系人数据结构 / Important Contact Data Structure
--------------------------------------------------------------------------------

-- 重要联系人列表 / Important Contact List
local vip_contacts = {}

-- 重要联系人域名列表 / Important Contact Domain List
local vip_domains = {}

-- VIP 统计数据 / VIP Statistics
local stats = {
    total_vip_contacts = 0,
    total_vip_domains = 0,
    emails_received = 0,
    important_marked = 0
}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id()
    local id = os.time() .. "_" .. math.random(1000, 9999)
    return id
end

--[[
    规范化邮箱地址 / Normalize email address
    @param email string 邮箱 / Email
    @return string 规范化后的邮箱 / Normalized email
]]
local function normalize_email(email)
    if not email then
        return nil
    end
    -- 转小写并去除空格
    return string.lower(string.gsub(email, "%s+", ""))
end

--[[
    提取域名 / Extract domain
    @param email string 邮箱 / Email
    @return string 域名 / Domain
]]
local function extract_domain(email)
    if not email then
        return nil
    end
    return string.match(email, "@(.+)")
end

--[[
    深度拷贝 / Deep copy
    @param obj object 源对象 / Source object
    @return object 拷贝对象 / Copied object
]]
local function deep_copy(obj)
    if type(obj) ~= "table" then
        return obj
    end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end

--------------------------------------------------------------------------------
-- VIP 联系人管理 / VIP Contact Management
--------------------------------------------------------------------------------

--[[
    添加 VIP 联系人 / Add VIP contact
    @param contact table 联系信息 / Contact info
        - email: string 邮箱地址（必填）/ Email address (required)
        - name: string 显示名称 / Display name
        - alert_level: string 提醒级别 / Alert level
        - tags: table 自定义标签 / Custom tags
        - notes: string 备注 / Notes
    @return boolean, string 是否成功, 联系人ID / Success, Contact ID
]]
function _M.add_contact(contact)
    if not contact or not contact.email then
        return false, "Email is required"
    end

    local email = normalize_email(contact.email)
    if not email then
        return false, "Invalid email format"
    end

    -- 检查是否已存在 / Check if already exists
    if vip_contacts[email] then
        return false, "Contact already exists"
    end

    -- 创建重要联系人 / Create important contact
    local vip_contact = {
        id = generate_id(),
        email = email,
        name = contact.name or "",
        display_name = contact.display_name or contact.name or email,
        alert_level = contact.alert_level or _M.DEFAULT_SETTINGS.alert_level,
        tags = contact.tags or {},
        notes = contact.notes or "",
        status = _M.STATUS.ACTIVE,
        created_at = os.time(),
        updated_at = os.time(),
        last_email_at = nil,
        email_count = 0,
        settings = deep_copy(_M.DEFAULT_SETTINGS)
    }

    -- 应用自定义设置 / Apply custom settings
    if contact.settings then
        for k, v in pairs(contact.settings) do
            vip_contact.settings[k] = v
        end
    end

    -- 保存到列表 / Save to list
    vip_contacts[email] = vip_contact
    stats.total_vip_contacts = stats.total_vip_contacts + 1

    return true, vip_contact.id
end

--[[
    移除 VIP 联系人 / Remove VIP contact
    @param email string 邮箱地址 / Email address
    @return boolean 是否成功 / Success
]]
function _M.remove_contact(email)
    if not email then
        return false
    end

    local normalized = normalize_email(email)
    if vip_contacts[normalized] then
        vip_contacts[normalized] = nil
        stats.total_vip_contacts = stats.total_vip_contacts - 1
        return true
    end

    return false
end

--[[
    更新 VIP 联系人 / Update VIP contact
    @param email string 邮箱地址 / Email address
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update_contact(email, updates)
    if not email then
        return false
    end

    local normalized = normalize_email(email)
    local contact = vip_contacts[normalized]
    if not contact then
        return false
    end

    -- 更新字段 / Update fields
    if updates.name ~= nil then
        contact.name = updates.name
    end
    if updates.display_name ~= nil then
        contact.display_name = updates.display_name
    end
    if updates.alert_level ~= nil then
        contact.alert_level = updates.alert_level
    end
    if updates.tags ~= nil then
        contact.tags = updates.tags
    end
    if updates.notes ~= nil then
        contact.notes = updates.notes
    end
    if updates.status ~= nil then
        contact.status = updates.status
    end
    if updates.settings ~= nil then
        for k, v in pairs(updates.settings) do
            contact.settings[k] = v
        end
    end

    contact.updated_at = os.time()

    return true
end

--[[
    获取 VIP 联系人 / Get VIP contact
    @param email string 邮箱地址 / Email address
    @return table, nil 联系人信息或 nil / Contact info or nil
]]
function _M.get_contact(email)
    if not email then
        return nil
    end
    return vip_contacts[normalize_email(email)]
end

--[[
    获取所有 VIP 联系人 / Get all VIP contacts
    @param options table 查询选项 / Query options
        - status: string 按状态筛选 / Filter by status
        - has_tag: string 按标签筛选 / Filter by tag
    @return table VIP 联系人列表 / VIP contact list
]]
function _M.get_all_contacts(options)
    options = options or {}
    local result = {}

    for email, contact in pairs(vip_contacts) do
        local include = true

        -- 按状态筛选 / Filter by status
        if options.status and contact.status ~= options.status then
            include = false
        end

        -- 按标签筛选 / Filter by tag
        if options.has_tag then
            local has_tag = false
            for _, tag in ipairs(contact.tags) do
                if tag == options.has_tag then
                    has_tag = true
                    break
                end
            end
            if not has_tag then
                include = false
            end
        end

        if include then
            table.insert(result, deep_copy(contact))
        end
    end

    -- 按名称排序 / Sort by name
    table.sort(result, function(a, b)
        return (a.name or "") < (b.name or "")
    end)

    return result
end

--[[
    搜索 VIP 联系人 / Search VIP contacts
    @param query string 搜索关键词 / Search query
    @return table 匹配的联系人 / Matching contacts
]]
function _M.search_contacts(query)
    if not query then
        return {}
    end

    local query_lower = string.lower(query)
    local result = {}

    for email, contact in pairs(vip_contacts) do
        -- 匹配邮箱 / Match email
        if string.match(string.lower(email), query_lower) then
            table.insert(result, deep_copy(contact))
        -- 匹配名称 / Match name
        elseif contact.name and string.match(string.lower(contact.name), query_lower) then
            table.insert(result, deep_copy(contact))
        -- 匹配标签 / Match tags
        else
            for _, tag in ipairs(contact.tags) do
                if string.match(string.lower(tag), query_lower) then
                    table.insert(result, deep_copy(contact))
                    break
                end
            end
        end
    end

    return result
end

--------------------------------------------------------------------------------
-- 重要联系人域名管理 / Important Contact Domain Management
--------------------------------------------------------------------------------

--[[
    添加 VIP 域名 / Add VIP domain
    @param domain string 域名 / Domain
    @param options table 配置选项 / Configuration options
    @return boolean 是否成功 / Success
]]
function _M.add_domain(domain, options)
    if not domain then
        return false
    end

    local normalized = string.lower(domain)
    if vip_domains[normalized] then
        return false, "Domain already exists"
    end

    vip_domains[normalized] = {
        id = generate_id(),
        domain = normalized,
        alert_level = (options and options.alert_level) or _M.DEFAULT_SETTINGS.alert_level,
        settings = (options and options.settings) or deep_copy(_M.DEFAULT_SETTINGS),
        created_at = os.time(),
        contact_count = 0
    }

    stats.total_vip_domains = stats.total_vip_domains + 1

    return true
end

--[[
    移除 VIP 域名 / Remove VIP domain
    @param domain string 域名 / Domain
    @return boolean 是否成功 / Success
]]
function _M.remove_domain(domain)
    if not domain then
        return false
    end

    local normalized = string.lower(domain)
    if vip_domains[normalized] then
        vip_domains[normalized] = nil
        stats.total_vip_domains = stats.total_vip_domains - 1
        return true
    end

    return false
end

--[[
    获取所有 VIP 域名 / Get all VIP domains
    @return table VIP 域名列表 / VIP domain list
]]
function _M.get_all_domains()
    local result = {}
    for domain, info in pairs(vip_domains) do
        table.insert(result, deep_copy(info))
    end
    return result
end

--------------------------------------------------------------------------------
-- 重要联系人邮件处理 / Important Contact Mail Processing
--------------------------------------------------------------------------------

--[[
    检查发件人是否为 VIP / Check if sender is VIP
    @param email string 邮箱地址 / Email address
    @return boolean, table 是否为VIP, VIP信息 / Is VIP, VIP info
]]
function _M.is_vip(email)
    if not email then
        return false, nil
    end

    local normalized = normalize_email(email)
    local domain = extract_domain(normalized)

    -- 检查精确匹配 / Check exact match
    if vip_contacts[normalized] then
        return true, vip_contacts[normalized]
    end

    -- 检查域名匹配 / Check domain match
    if domain and vip_domains[domain] then
        return true, vip_domains[domain]
    end

    return false, nil
end

--[[
    处理收到的 VIP 邮件 / Process received VIP email
    @param email table 邮件信息 / Email info
        - from: string 发件人 / Sender
        - subject: string 主题 / Subject
        - date: number 时间戳 / Timestamp
    @return table 处理结果 / Processing result
        - is_vip: boolean 是否为VIP
        - actions: table 需要执行的动作
]]
function _M.process_email(email)
    if not email then
        return {is_vip = false, actions = {}}
    end

    local is_vip, vip_info = _M.is_vip(email.from)

    if not is_vip then
        return {is_vip = false, actions = {}}
    end

    stats.emails_received = stats.emails_received + 1

    local actions = {
        star = false,
        mark_important = false,
        set_priority = false,
        alert = false,
        bypass_quiet = false
    }

    local settings = vip_info.settings or _M.DEFAULT_SETTINGS

    -- 设置动作 / Set actions
    if settings.auto_star then
        actions.star = true
    end

    if settings.auto_priority then
        actions.set_priority = true
        actions.mark_important = settings.mark_important
        stats.important_marked = stats.important_marked + 1
    end

    if settings.notification_enabled then
        actions.alert = true
        actions.bypass_quiet = settings.bypass_quiet_hours
    end

    -- 更新联系人统计 / Update contact statistics
    if vip_info.email_count then
        vip_info.email_count = vip_info.email_count + 1
    end
    if vip_info.last_email_at then
        vip_info.last_email_at = os.time()
    end

    return {
        is_vip = true,
        vip_info = deep_copy(vip_info),
        alert_level = vip_info.alert_level,
        actions = actions
    }
end

--[[
    获取 VIP 提醒设置 / Get VIP alert settings
    @param email string 邮箱地址 / Email address
    @return table 提醒设置 / Alert settings
]]
function _M.get_alert_settings(email)
    local _, vip_info = _M.is_vip(email)

    if vip_info then
        return {
            alert_level = vip_info.alert_level,
            sound_enabled = (vip_info.settings and vip_info.settings.sound_enabled) or true,
            vibration_enabled = (vip_info.settings and vip_info.settings.vibration_enabled) or true,
            notification_enabled = (vip_info.settings and vip_info.settings.notification_enabled) or true,
            bypass_quiet_hours = (vip_info.settings and vip_info.settings.bypass_quiet_hours) or true
        }
    end

    return {
        alert_level = _M.ALERT_LEVEL.NORMAL,
        sound_enabled = false,
        vibration_enabled = false,
        notification_enabled = false,
        bypass_quiet_hours = false
    }
end

--------------------------------------------------------------------------------
-- 统计与报告 / Statistics & Reporting
--------------------------------------------------------------------------------

--[[
    获取统计数据 / Get statistics
    @return table 统计数据 / Statistics
]]
function _M.get_stats()
    return deep_copy(stats)
end

--[[
    获取 VIP 联系人排名 / Get VIP contact ranking
    @param limit number 返回数量 / Return limit
    @return table 排名列表 / Ranking list
]]
function _M.get_top_contacts(limit)
    limit = limit or 10
    local contacts = {}

    for _, contact in pairs(vip_contacts) do
        table.insert(contacts, {
            email = contact.email,
            name = contact.name,
            email_count = contact.email_count or 0,
            last_email_at = contact.last_email_at
        })
    end

    -- 按邮件数量排序 / Sort by email count
    table.sort(contacts, function(a, b)
        return (a.email_count or 0) > (b.email_count or 0)
    end)

    -- 限制返回数量 / Limit result
    local result = {}
    for i = 1, math.min(limit, #contacts) do
        table.insert(result, contacts[i])
    end

    return result
end

--------------------------------------------------------------------------------
-- 导入/导出 / Import/Export
--------------------------------------------------------------------------------

--[[
    导出 VIP 列表 / Export VIP list
    @param format string 格式 (json/csv) / Format
    @return string 导出数据 / Exported data
]]
function _M.export_list(format)
    format = format or "json"

    if format == "json" then
        -- JSON 格式导出 / JSON format export
        local data = {
            contacts = vip_contacts,
            domains = vip_domains,
            exported_at = os.time()
        }
        -- 简单的 JSON 序列化 / Simple JSON serialization
        local json = require("cjson")  -- 可选的 JSON 库 / Optional JSON library
        if json then
            return json.encode(data)
        end
        return string.format("contacts=%s, domains=%s",
            #vip_contacts, #vip_domains)
    elseif format == "csv" then
        -- CSV 格式导出 / CSV format export
        local lines = {"email,name,alert_level"}
        for email, contact in pairs(vip_contacts) do
            table.insert(lines, string.format("%s,%s,%s",
                email,
                contact.name or "",
                contact.alert_level or ""))
        end
        return table.concat(lines, "\n")
    end

    return ""
end

--[[
    导入 VIP 列表 / Import VIP list
    @param data string 导入数据 / Import data
    @param format string 格式 (json/csv) / Format
    @return number 导入数量 / Import count
    @return number 失败数量 / Failed count
]]
function _M.import_list(data, format)
    format = format or "json"
    local imported = 0
    local failed = 0

    if format == "json" then
        -- JSON 格式导入 / JSON format import
        local success, parsed = pcall(function()
            local json = require("cjson")
            return json.decode(data)
        end)

        if success and parsed then
            -- 导入联系人 / Import contacts
            if parsed.contacts then
                for _, contact in ipairs(parsed.contacts) do
                    if _M.add_contact(contact) then
                        imported = imported + 1
                    else
                        failed = failed + 1
                    end
                end
            end
            -- 导入域名 / Import domains
            if parsed.domains then
                for _, domain_info in ipairs(parsed.domains) do
                    if _M.add_domain(domain_info.domain, domain_info) then
                        imported = imported + 1
                    else
                        failed = failed + 1
                    end
                end
            end
        end
    end

    return imported, failed
end

--------------------------------------------------------------------------------
-- 数据持久化 / Data Persistence
--------------------------------------------------------------------------------

--[[
    保存 VIP 数据 / Save VIP data
    @param filepath string 文件路径 / File path
    @return boolean 是否成功 / Success
]]
function _M.save(filepath)
    local data = {
        contacts = vip_contacts,
        domains = vip_domains,
        stats = stats
    }

    -- 这里应该使用文件写入 / Should use file write here
    -- 简化实现 / Simplified implementation
    local file, err = io.open(filepath, "w")
    if not file then
        return false, err
    end

    -- 序列化并保存 / Serialize and save
    local json = require("cjson")
    if json then
        file:write(json.encode(data))
    end
    file:close()

    return true
end

--[[
    加载 VIP 数据 / Load VIP data
    @param filepath string 文件路径 / File path
    @return boolean 是否成功 / Success
]]
function _M.load(filepath)
    local file, err = io.open(filepath, "r")
    if not file then
        return false, err
    end

    local content = file:read("*all")
    file:close()

    local json = require("cjson")
    if json then
        local success, data = pcall(json.decode, content)
        if success and data then
            if data.contacts then
                vip_contacts = data.contacts
            end
            if data.domains then
                vip_domains = data.domains
            end
            if data.stats then
                stats = data.stats
            end
            return true
        end
    end

    return false, "Failed to parse data"
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
