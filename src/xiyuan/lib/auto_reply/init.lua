--[[
    自动回复模块 / Auto Reply Module

    设置假期/出差自动回复，支持指定时间段与内容
    Set up vacation/out-of-office auto-replies with scheduled times and custom content

    @module xiyuan.lib.auto_reply
    @version 1.0
]]

local _M = {}

-- 模块版本 / Module version
_M._VERSION = "v1.0.0"

--------------------------------------------------------------------------------
-- 常量定义 / Constants
--------------------------------------------------------------------------------

-- 自动回复类型 / Auto Reply Type
_M.TYPE = {
    VACATION = "vacation",       -- 假期 / Vacation
    BUSINESS_TRIP = "trip",      -- 出差 / Business trip
    MEETING = "meeting",         -- 会议中 / In meeting
    SICK = "sick",               -- 病假 / Sick leave
    CUSTOM = "custom"            -- 自定义 / Custom
}

-- 自动回复状态 / Auto Reply Status
_M.STATUS = {
    ACTIVE = "active",           -- 激活 / Active
    PAUSED = "paused",           -- 暂停 / Paused
    EXPIRED = "expired",         -- 已过期 / Expired
    DRAFT = "draft"              -- 草稿 / Draft
}

-- 默认配置 / Default Configuration
_M.DEFAULT_CONFIG = {
    reply_interval = 24,         -- 回复间隔（小时）/ Reply interval (hours)
    max_replies_per_day = 10,    -- 每天最大回复数 / Max replies per day
    include_original = false,     -- 是否包含原邮件 / Include original email
    subject_prefix = "[自动回复]", -- 主题前缀 / Subject prefix
    match_all = false,           -- 回复所有邮件 / Reply to all emails
    respect_rules = true,        -- 遵守过滤规则 / Respect filter rules
    only_to_me = false           -- 只回复发给自己的 / Only reply to emails sent to me
}

--------------------------------------------------------------------------------
-- 自动回复规则 / Auto Reply Rules
--------------------------------------------------------------------------------

-- 规则列表 / Rule list
local rules = {}

-- 回复计数 / Reply count
local reply_counts = {}

-- 回复历史 / Reply history
local reply_history = {}

--------------------------------------------------------------------------------
-- 工具函数 / Utility Functions
--------------------------------------------------------------------------------

--[[
    生成唯一 ID / Generate unique ID
    @return string 唯一标识 / Unique identifier
]]
local function generate_id()
    return string.format("auto_%d_%d", os.time(), math.random(1000, 9999))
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

--[[
    检查日期是否在范围内 / Check if date is in range
    @param timestamp number 时间戳 / Timestamp
    @param start number 开始时间 / Start time
    @param finish number 结束时间 / Finish time
    @return boolean 是否在范围内 / In range
]]
local function is_in_range(timestamp, start, finish)
    if start and timestamp < start then
        return false
    end
    if finish and timestamp > finish then
        return false
    end
    return true
end

--[[
    获取当天日期键 / Get today's date key
    @return string 日期键 / Date key
]]
local function get_date_key()
    return os.date("%Y-%m-%d")
end

--------------------------------------------------------------------------------
-- 自动回复规则管理 / Auto Reply Rule Management
--------------------------------------------------------------------------------

--[[
    创建自动回复规则 / Create auto reply rule
    @param rule table 规则配置 / Rule configuration
        - type: string 回复类型 / Reply type
        - subject: string 回复主题 / Reply subject
        - body: string 回复内容 / Reply body
        - start_time: number 开始时间戳 / Start timestamp
        - end_time: number 结束时间戳 / End timestamp
        - config: table 配置选项 / Configuration options
    @return string, nil 规则ID或错误 / Rule ID or error
]]
function _M.create_rule(rule)
    if not rule then
        return nil, "Rule is required"
    end

    if not rule.subject then
        return nil, "Subject is required"
    end

    if not rule.body then
        return nil, "Body is required"
    end

    -- 合并默认配置 / Merge default configuration
    local config = deep_copy(_M.DEFAULT_CONFIG)
    if rule.config then
        for k, v in pairs(rule.config) do
            config[k] = v
        end
    end

    -- 创建规则 / Create rule
    local new_rule = {
        id = generate_id(),
        type = rule.type or _M.TYPE.CUSTOM,
        subject = rule.subject,
        body = rule.body,
        start_time = rule.start_time,
        end_time = rule.end_time,
        status = _M.STATUS.DRAFT,
        config = config,
        filters = rule.filters or {},  -- 过滤条件 / Filter conditions
        created_at = os.time(),
        updated_at = os.time(),
        stats = {
            total_replies = 0,
            today_replies = 0,
            last_reply_at = nil
        }
    }

    -- 检查时间范围 / Check time range
    if new_rule.start_time and new_rule.end_time then
        if new_rule.start_time >= new_rule.end_time then
            return nil, "Start time must be before end time"
        end
    end

    -- 激活立即生效的规则 / Activate immediately effective rules
    local now = os.time()
    if not new_rule.start_time or new_rule.start_time <= now then
        if not new_rule.end_time or new_rule.end_time > now then
            new_rule.status = _M.STATUS.ACTIVE
        end
    end

    rules[new_rule.id] = new_rule

    return new_rule.id
end

--[[
    更新自动回复规则 / Update auto reply rule
    @param rule_id string 规则ID / Rule ID
    @param updates table 更新内容 / Update content
    @return boolean 是否成功 / Success
]]
function _M.update_rule(rule_id, updates)
    local rule = rules[rule_id]
    if not rule then
        return false
    end

    -- 更新字段 / Update fields
    if updates.subject ~= nil then
        rule.subject = updates.subject
    end
    if updates.body ~= nil then
        rule.body = updates.body
    end
    if updates.start_time ~= nil then
        rule.start_time = updates.start_time
    end
    if updates.end_time ~= nil then
        rule.end_time = updates.end_time
    end
    if updates.status ~= nil then
        rule.status = updates.status
    end
    if updates.config ~= nil then
        for k, v in pairs(updates.config) do
            rule.config[k] = v
        end
    end
    if updates.filters ~= nil then
        rule.filters = updates.filters
    end

    rule.updated_at = os.time()

    -- 检查状态 / Check status
    local now = os.time()
    if rule.status == _M.STATUS.ACTIVE then
        if rule.end_time and rule.end_time <= now then
            rule.status = _M.STATUS.EXPIRED
        end
    end

    return true
end

--[[
    删除自动回复规则 / Delete auto reply rule
    @param rule_id string 规则ID / Rule ID
    @return boolean 是否成功 / Success
]]
function _M.delete_rule(rule_id)
    if rules[rule_id] then
        rules[rule_id] = nil
        return true
    end
    return false
end

--[[
    获取自动回复规则 / Get auto reply rule
    @param rule_id string 规则ID / Rule ID
    @return table, nil 规则或 nil / Rule or nil
]]
function _M.get_rule(rule_id)
    return rules[rule_id]
end

--[[
    获取所有规则 / Get all rules
    @param options table 查询选项 / Query options
        - status: string 按状态筛选 / Filter by status
        - type: string 按类型筛选 / Filter by type
    @return table 规则列表 / Rule list
]]
function _M.get_all_rules(options)
    options = options or {}
    local result = {}

    for _, rule in pairs(rules) do
        local include = true

        if options.status and rule.status ~= options.status then
            include = false
        end

        if options.type and rule.type ~= options.type then
            include = false
        end

        if include then
            table.insert(result, deep_copy(rule))
        end
    end

    -- 按创建时间排序 / Sort by creation time
    table.sort(result, function(a, b)
        return a.created_at > b.created_at
    end)

    return result
end

--[[
    激活规则 / Activate rule
    @param rule_id string 规则ID / Rule ID
    @return boolean 是否成功 / Success
]]
function _M.activate_rule(rule_id)
    local rule = rules[rule_id]
    if not rule then
        return false
    end

    rule.status = _M.STATUS.ACTIVE
    rule.updated_at = os.time()

    return true
end

--[[
    暂停规则 / Pause rule
    @param rule_id string 规则ID / Rule ID
    @return boolean 是否成功 / Success
]]
function _M.pause_rule(rule_id)
    local rule = rules[rule_id]
    if not rule then
        return false
    end

    rule.status = _M.STATUS.PAUSED
    rule.updated_at = os.time()

    return true
end

--------------------------------------------------------------------------------
-- 自动回复处理 / Auto Reply Processing
--------------------------------------------------------------------------------

--[[
    检查邮件是否需要自动回复 / Check if email needs auto reply
    @param email table 邮件信息 / Email info
        - from: string 发件人 / Sender
        - subject: string 主题 / Subject
        - to: string 收件人 / Recipient
    @return table, nil 匹配的规则或 nil / Matching rule or nil
]]
function _M.check_need_reply(email)
    if not email or not email.from then
        return nil
    end

    local now = os.time()

    for _, rule in pairs(rules) do
        -- 检查状态 / Check status
        if rule.status ~= _M.STATUS.ACTIVE then
        -- 不匹配，检查下一个 / Not match, check next
        elseif rule.start_time and now < rule.start_time then
        -- 尚未开始 / Not started yet
        elseif rule.end_time and now > rule.end_time then
            -- 已过期，标记并检查下一个 / Expired, mark and check next
            rule.status = _M.STATUS.EXPIRED
        else
            -- 检查回复限制 / Check reply limits
            local date_key = get_date_key()
            reply_counts[rule.id] = reply_counts[rule.id] or {}
            reply_counts[rule.id][date_key] = reply_counts[rule.id][date_key] or 0

            if reply_counts[rule.id][date_key] < rule.config.max_replies_per_day then
                -- 检查间隔 / Check interval
                local pass_interval = true
                if rule.stats.last_reply_at then
                    local elapsed = now - rule.stats.last_reply_at
                    if elapsed < rule.config.reply_interval * 3600 then
                        pass_interval = false
                    end
                end

                if pass_interval then
                    -- 检查过滤条件 / Check filter conditions
                    local pass = true
                    for _, filter in ipairs(rule.filters) do
                        if filter.type == "from" then
                            if not string.match(email.from, filter.value) then
                                pass = false
                                break
                            end
                        elseif filter.type == "subject" then
                            if not string.match(email.subject or "", filter.value) then
                                pass = false
                                break
                            end
                        end
                    end

                    if pass then
                        -- 检查只回复给我的 / Check only reply to me
                        -- 简化实现 / Simplified implementation
                        return rule
                    end
                end
            end
        end
    end

    return nil
end

--[[
    生成自动回复内容 / Generate auto reply content
    @param rule table 规则 / Rule
    @param original_email table 原邮件 / Original email
    @return table 回复内容 / Reply content
        - subject: string 回复主题 / Reply subject
        - body: string 回复正文 / Reply body
        - headers: table 附加头 / Additional headers
]]
function _M.generate_reply(rule, original_email)
    local subject = rule.subject
    if rule.config.subject_prefix then
        subject = rule.config.subject_prefix .. " " .. subject
    end

    -- 添加原主题前缀 / Add original subject prefix
    if original_email and original_email.subject then
        subject = "Re: " .. original_email.subject
    end

    local body = rule.body

    -- 包含原邮件内容 / Include original email content
    if rule.config.include_original and original_email then
        body = body .. "\n\n---\n原文:\n"
        body = body .. "发件人: " .. (original_email.from or "") .. "\n"
        body = body .. "主题: " .. (original_email.subject or "") .. "\n"
        body = body .. "日期: " .. (original_email.date or "") .. "\n\n"
        body = body .. (original_email.body or "")
    end

    -- 添加签名 / Add signature
    if rule.signature then
        body = body .. "\n\n" .. rule.signature
    end

    return {
        subject = subject,
        body = body,
        headers = {
            ["Auto-Submitted"] = "auto-replied",
            ["X-Auto-Response-Suppress"] = "OOF, DR, RN, NRN, OOF"
        }
    }
end

--[[
    处理收到的邮件并生成回复 / Process received email and generate reply
    @param email table 邮件信息 / Email info
    @return table, nil 回复内容或 nil / Reply content or nil
]]
function _M.process_email(email)
    -- 检查是否需要回复 / Check if needs reply
    local rule = _M.check_need_reply(email)
    if not rule then
        return nil
    end

    -- 生成回复 / Generate reply
    local reply = _M.generate_reply(rule, email)

    -- 更新统计 / Update statistics
    local date_key = get_date_key()
    reply_counts[rule.id] = reply_counts[rule.id] or {}
    reply_counts[rule.id][date_key] = (reply_counts[rule.id][date_key] or 0) + 1

    rule.stats.total_replies = rule.stats.total_replies + 1
    rule.stats.today_replies = reply_counts[rule.id][date_key]
    rule.stats.last_reply_at = os.time()

    -- 记录历史 / Record history
    table.insert(reply_history, {
        rule_id = rule.id,
        email_from = email.from,
        replied_at = os.time()
    })

    return {
        rule_id = rule.id,
        to = email.from,
        subject = reply.subject,
        body = reply.body,
        headers = reply.headers
    }
end

--------------------------------------------------------------------------------
-- 统计与历史 / Statistics & History
--------------------------------------------------------------------------------

--[[
    获取规则统计 / Get rule statistics
    @param rule_id string 规则ID / Rule ID
    @return table 统计数据 / Statistics
]]
function _M.get_rule_stats(rule_id)
    local rule = rules[rule_id]
    if not rule then
        return nil
    end

    return deep_copy(rule.stats)
end

--[[
    获取回复历史 / Get reply history
    @param options table 查询选项 / Query options
        - rule_id: string 按规则筛选 / Filter by rule
        - start_time: number 开始时间 / Start time
        - end_time: number 结束时间 / End time
        - limit: number 返回数量 / Return limit
    @return table 回复历史 / Reply history
]]
function _M.get_reply_history(options)
    options = options or {}
    local result = {}

    for i = #reply_history, 1, -1 do
        local entry = reply_history[i]
        local include = true

        if options.rule_id and entry.rule_id ~= options.rule_id then
            include = false
        end

        if options.start_time and entry.replied_at < options.start_time then
            include = false
        end

        if options.end_time and entry.replied_at > options.end_time then
            include = false
        end

        if include then
            table.insert(result, deep_copy(entry))
        end

        if options.limit and #result >= options.limit then
            break
        end
    end

    return result
end

--[[
    清理历史记录 / Clean up history
    @param before number 清理此时间之前的记录 / Clean records before this time
    @return number 清理数量 / Number of cleaned records
]]
function _M.clean_history(before)
    local count = 0
    for i = #reply_history, 1, -1 do
        if reply_history[i].replied_at < before then
            table.remove(reply_history, i)
            count = count + 1
        end
    end
    return count
end

--------------------------------------------------------------------------------
-- 预设模板 / Preset Templates
--------------------------------------------------------------------------------

--[[
    获取预设模板 / Get preset templates
    @param lang string 语言 (zh/en) / Language
    @return table 模板列表 / Template list
]]
function _M.get_preset_templates(lang)
    lang = lang or "zh"

    if lang == "en" then
        return {
            {
                type = _M.TYPE.VACATION,
                subject = "Out of Office",
                body = [[Hello,

I am currently out of office and will return on [RETURN_DATE].

For urgent matters, please contact [CONTACT_NAME] at [CONTACT_EMAIL].

Thank you for your understanding.

Best regards]]
            },
            {
                type = _M.TYPE.BUSINESS_TRIP,
                subject = "On Business Trip",
                body = [[Hello,

I am currently on a business trip with limited email access.

I will respond to your email when I return on [RETURN_DATE].

Best regards]]
            },
            {
                type = _M.TYPE.MEETING,
                subject = "In Meeting",
                body = [[Hello,

I am currently in a meeting and will respond to your email shortly.

Best regards]]
            }
        }
    else
        return {
            {
                type = _M.TYPE.VACATION,
                subject = "不在办公室",
                body = [[您好，

我目前不在办公室，将于 [返回日期] 返回。

如有紧急事务，请联系 [联系人] ([邮箱])。

感谢您的理解。

祝好]]
            },
            {
                type = _M.TYPE.BUSINESS_TRIP,
                subject = "出差中",
                body = [[您好，

我目前正在出差，邮件回复可能有所延迟。

将于 [返回日期] 返回，届时将尽快回复您的邮件。

祝好]]
            },
            {
                type = _M.TYPE.MEETING,
                subject = "会议中",
                body = [[您好，

我目前正在参加重要会议，暂时无法回复邮件。

会议结束后会尽快回复您的邮件。

感谢您的耐心等待。

祝好]]
            }
        }
    end
end

--------------------------------------------------------------------------------
-- 数据持久化 / Data Persistence
--------------------------------------------------------------------------------

--[[
    导出规则 / Export rules
    @param format string 格式 (json/csv) / Format
    @return string 导出数据 / Exported data
]]
function _M.export_rules(format)
    format = format or "json"
    local json = require("cjson")
    if json then
        return json.encode({
            rules = rules,
            exported_at = os.time()
        })
    end
    return ""
end

--[[
    导入规则 / Import rules
    @param data string 导入数据 / Import data
    @param format string 格式 (json/csv) / Format
    @return number 导入数量 / Import count
    @return number 失败数量 / Failed count
]]
function _M.import_rules(data, format)
    format = format or "json"
    local imported = 0
    local failed = 0

    if format == "json" then
        local success, parsed = pcall(function()
            local json = require("cjson")
            return json.decode(data)
        end)

        if success and parsed and parsed.rules then
            for _, rule in ipairs(parsed.rules) do
                rule.id = generate_id()
                rules[rule.id] = rule
                imported = imported + 1
            end
        end
    end

    return imported, failed
end

--------------------------------------------------------------------------------
-- 模块导出 / Module Export
--------------------------------------------------------------------------------

return _M
