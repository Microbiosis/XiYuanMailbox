--[[
    Auto Reply Module - 自动回复模块
    Provides conditional auto-reply functionality with rule configuration, time range, rate limiting
]]
local _M = {}
-- ============================================================================
-- 常量定义 (Lua 5.5 const 语义)
-- ============================================================================
local DEFAULT_LIMITS = {
    max_replies_per_sender = 3,      -- 每个发件人最大回复次数
    reply_cooldown = 3600,           -- 回复冷却时间（秒）
    max_daily_replies = 100,         -- 每日最大回复数
}
local DEFAULT_TIME_RANGE = {
    enabled = false,
    start_hour = 9,
    end_hour = 18,
    timezone = "Asia/Shanghai",
}
-- 回复模式
_M.ReplyMode = {
    VACATION = "vacation",          -- 休假模式
    OUT_OF_OFFICE = "out_of_office", -- 外出办公
    CUSTOM = "custom",               -- 自定义
    AUTO_CONFIRM = "auto_confirm",   -- 自动确认
}
-- ============================================================================
-- 工具函数
-- ============================================================================
local function deep_copy(obj)
    if type(obj) ~= "table" then return obj end
    local copy = {}
    for k, v in pairs(obj) do
        copy[k] = deep_copy(v)
    end
    return copy
end
local function get_now()
    return os.time(os.date("!*t"))
end
local function get_date_str()
    return os.date("%Y-%m-%d", get_now())
end
local function parse_date(date_str)
    if not date_str then return nil end
    local y, m, d = string.match(date_str, "(%d+)-(%d+)-(%d+)")
    if y and m and d then
        return os.time({year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0})
    end
    return nil
end
local function extract_domain(email)
    if not email then return nil end
    return email:match("@(.+)")
end
local function trim(s)
    return string.match(s or "", "^%s*(.-)%s*$") or ""
end
-- ============================================================================
-- ReplyTemplates - 回复模板管理器
-- ============================================================================
local ReplyTemplates = {}
-- 休假模式模板
ReplyTemplates[ _M.ReplyMode.VACATION ] = {
    subject = "Re: {{original_subject}}",
    body = [[您好，
感谢您的来信。我目前正在休假中，将于 {{return_date}} 返回。
休假期间，我将无法及时回复您的邮件。如有紧急事项，请联系我的同事 {{colleague}}。
感谢您的理解和耐心等待。
祝好！
{{sender_name}}]],
    headers = {
        ["X-Autoreply"] = "yes",
        ["X-Autoreply-From"] = "{{sender_email}}",
        ["Auto-Submitted"] = "auto-replied",
    },
}
-- 外出办公模板
ReplyTemplates[ _M.ReplyMode.OUT_OF_OFFICE ] = {
    subject = "Re: {{original_subject}}",
    body = [[您好，
我目前正在外出办公，可能无法及时回复您的邮件。
{{expected_return}}前我会尽快处理您的邮件。
如有紧急事项，请联系 {{contact_person}}。
谢谢！
{{sender_name}}]],
    headers = {
        ["X-Autoreply"] = "yes",
        ["Auto-Submitted"] = "auto-replied",
    },
}
-- 邮件确认模板
ReplyTemplates[ _M.ReplyMode.AUTO_CONFIRM ] = {
    subject = "Re: {{original_subject}}",
    body = [[您好，
感谢您的邮件。我已收到，将在 {{response_time}} 内回复您。
邮件摘要：
主题: {{original_subject}}
发件人: {{sender_name}} <{{sender_email}}>
收到时间: {{received_time}}
谢谢！
{{sender_name}}]],
    headers = {
        ["X-Autoreply"] = "yes",
        ["Auto-Submitted"] = "auto-replied",
    },
}
-- ============================================================================
-- AutoReplyRule - 规则类
-- ============================================================================
local AutoReplyRule = {}
AutoReplyRule.__index = AutoReplyRule
--[[
    创建新的回复规则
    @param data table 规则数据
    @return table 规则对象
]]
function AutoReplyRule.new(data)
    local self = setmetatable({}, AutoReplyRule)
    self.id = data.id or _M.generate_rule_id()
    self.name = data.name or "未命名规则"
    self.enabled = data.enabled ~= false
    self.mode = data.mode or _M.ReplyMode.CUSTOM

    -- 匹配条件
    self.conditions = data.conditions or {}
    -- 自定义模板
    self.template = data.template or ReplyTemplates[self.mode]
    -- 时间范围
    self.time_range = deep_copy(data.time_range or DEFAULT_TIME_RANGE)
    -- 频率限制
    self.limits = deep_copy(data.limits or DEFAULT_LIMITS)
    -- 创建时间
    self.created_at = data.created_at or get_now()
    -- 修改时间
    self.updated_at = self.created_at

    return self
end
--[[
    检查邮件是否匹配此规则
    @param mail table 邮件对象
    @return boolean, string 是否匹配及原因
]]
function AutoReplyRule:match(mail)
    if not self.enabled then
        return false, "规则已禁用"
    end

    -- 检查时间范围
    if not _M.check_time_range(self.time_range) then
        return false, "不在工作时间范围内"
    end

    -- 检查日期范围
    if self.time_range.start then
        local start_time = parse_date(self.time_range.start)
        if start_time and get_now() < start_time then
            return false, "尚未到达开始时间"
        end
    end

    if self.time_range.end_date then
        local end_time = parse_date(self.time_range.end_date)
        if end_time and get_now() > end_time then
            return false, "已超过结束时间"
        end
    end

    -- 检查条件匹配
    if #self.conditions == 0 then
        return true, "无匹配条件，自动匹配"
    end

    for _, cond in ipairs(self.conditions) do
        local matched = _M.match_condition(mail, cond)
        if cond.type == "sender_domain" and matched then
            return true, "发件人域名匹配"
        elseif cond.type == "sender_email" and matched then
            return true, "发件人邮箱匹配"
        elseif cond.type == "subject_contains" and matched then
            return true, "主题包含关键字"
        elseif cond.type == "not_sender_domain" and not matched then
            return true, "排除域名匹配"
        end
    end

    return false, "不匹配任何条件"
end
-- ============================================================================
-- AutoReply - 自动回复管理器
-- ============================================================================
local AutoReply = {}
AutoReply.__index = AutoReply
--[[
    创建自动回复管理器
    @param config table 配置选项
    @return table 管理器对象
]]
function _M.new(config)
    local instance = setmetatable({}, AutoReply)
    instance:_init(config)
    return instance
end
--[[
    初始化
    @param config table 配置选项
]]
function AutoReply:_init(config)
    self.rules = {}                  -- 回复规则列表
    self.counters = {}               -- 计数器
    self.default_sender_name = config and config.sender_name or ""
    self.default_sender_email = config and config.sender_email or ""
    self.storage_path = (config and config.storage_path) or "./data"
    self.counters_file = self.storage_path .. "/auto_reply_counters.json"
end
--[[
    生成规则ID
    @return string 规则ID
]]
function _M.generate_rule_id()
    return "rule_" .. os.time() .. "_" .. math.random(1000, 9999)
end
-- ============================================================================
-- 公共 API
-- ============================================================================
--[[
    添加回复规则
    @param rule_data table 规则数据
    @return table 规则对象
]]
function AutoReply:add_rule(rule_data)
    local rule = AutoReplyRule.new(rule_data)
    table.insert(self.rules, rule)
    return rule
end
--[[
    移除回复规则
    @param rule_id string 规则ID
    @return boolean 是否成功
]]
function AutoReply:remove_rule(rule_id)
    for i, rule in ipairs(self.rules) do
        if rule.id == rule_id then
            table.remove(self.rules, i)
            return true
        end
    end
    return false
end
--[[
    获取所有规则
    @return table 规则列表
]]
function AutoReply:get_rules()
    return self.rules
end
--[[
    检查是否应该发送自动回复
    @param mail table 邮件对象
    @return table|nil 匹配结果
]]
function AutoReply:should_reply(mail)
    if not mail or not mail.from then
        return nil
    end

    -- 获取发件人
    local sender = mail.from
    if mail.from_name then
        sender = mail.from_name .. " <" .. sender .. ">"
    end

    -- 遍历规则
    for _, rule in ipairs(self.rules) do
        local matched, reason = rule:match(mail)

        if matched then
            -- 检查频率限制
            local can_reply = self:check_limits(rule, sender)

            if can_reply then
                -- 增加计数器
                self:increment_counter(rule.id, sender)

                return {
                    rule = rule,
                    reason = reason,
                    template = rule.template,
                    mail = mail,
                    sender = sender,
                }
            end
        end
    end

    return nil
end
--[[
    检查频率限制
    @param rule table 规则
    @param sender string 发件人
    @return boolean, string 是否可以回复及原因
]]
function AutoReply:check_limits(rule, sender)
    local limits = rule.limits
    local today = get_date_str()

    -- 初始化计数器
    if not self.counters[rule.id] then
        self.counters[rule.id] = {}
    end
    if not self.counters[rule.id][sender] then
        self.counters[rule.id][sender] = {}
    end

    local sender_counters = self.counters[rule.id][sender]

    -- 检查每日总数
    if limits.max_daily_replies then
        if not sender_counters.daily then
            sender_counters.daily = {}
        end

        local daily_count = sender_counters.daily[today] or 0
        if daily_count >= limits.max_daily_replies then
            return false, "已达到每日最大回复数"
        end
    end

    -- 检查每个发件人限制
    if limits.max_replies_per_sender then
        local total_count = sender_counters.total or 0
        if total_count >= limits.max_replies_per_sender then
            return false, "该发件人已达到最大回复次数"
        end
    end

    -- 检查冷却时间
    if limits.reply_cooldown then
        local last_reply = sender_counters.last_time or 0
        if get_now() - last_reply < limits.reply_cooldown then
            return false, "冷却时间内"
        end
    end

    return true, "检查通过"
end
--[[
    增加计数器
    @param rule_id string 规则ID
    @param sender string 发件人
]]
function AutoReply:increment_counter(rule_id, sender)
    local today = get_date_str()

    if not self.counters[rule_id] then
        self.counters[rule_id] = {}
    end
    if not self.counters[rule_id][sender] then
        self.counters[rule_id][sender] = {}
    end

    local sender_counters = self.counters[rule_id][sender]

    -- 更新每日计数
    if not sender_counters.daily then
        sender_counters.daily = {}
    end
    sender_counters.daily[today] = (sender_counters.daily[today] or 0) + 1

    -- 更新总数
    sender_counters.total = (sender_counters.total or 0) + 1

    -- 更新最后时间
    sender_counters.last_time = get_now()
end
--[[
    生成自动回复内容
    @param reply_info table 回复信息
    @return table 生成的回复
]]
function AutoReply:generate_reply(reply_info)
    local template = reply_info.template
    local mail = reply_info.mail
    local sender = reply_info.sender

    -- 准备变量
    local vars = {
        original_subject = mail.subject or "",
        sender_email = mail.from or "",
        sender_name = mail.from_name or mail.from or "",
        sender_name_header = self.default_sender_name,
        send_date = os.date("%Y-%m-%d %H:%M:%S"),
        received_time = mail.date or os.date("%Y-%m-%d %H:%M:%S"),
        response_time = "24小时",
        return_date = os.date("%Y-%m-%d"),
        expected_return = os.date("%Y-%m-%d"),
        colleague = "",
        contact_person = "",
    }

    -- 渲染主题
    local subject = template.subject
    subject = subject:gsub("{{([^}]+)}}", function(key)
        local k = trim(key)
        return vars[k] or "{{" .. key .. "}}"
    end)

    -- 渲染正文
    local body = template.body
    body = body:gsub("{{([^}]+)}}", function(key)
        local k = trim(key)
        return vars[k] or "{{" .. key .. "}}"
    end)

    -- 渲染头部
    local headers = {}
    if template.headers then
        for k, v in pairs(template.headers) do
            local value = v:gsub("{{([^}]+)}}", function(key)
                local key_name = trim(key)
                return vars[key_name] or "{{" .. key .. "}}"
            end)
            headers[k] = value
        end
    end

    return {
        subject = subject,
        body = body,
        headers = headers,
        to = sender,
        from = self.default_sender_email,
    }
end
--[[
    检查时间范围
    @param time_range table 时间范围配置
    @return boolean 是否在范围内
]]
function _M.check_time_range(time_range)
    if not time_range or not time_range.enabled then
        return true
    end

    local now = os.date("*t")
    local hour = now.hour
    local start_hour = time_range.start_hour or 0
    local end_hour = time_range.end_hour or 24

    return hour >= start_hour and hour < end_hour
end
--[[
    匹配条件
    @param mail table 邮件
    @param condition table 条件
    @return boolean 是否匹配
]]
function _M.match_condition(mail, condition)
    if condition.type == "sender_domain" then
        local domain = extract_domain(mail.from)
        if condition.value and domain then
            return domain == condition.value
        end
    elseif condition.type == "sender_email" then
        return mail.from == condition.value
    elseif condition.type == "subject_contains" then
        local subject = mail.subject or ""
        return subject:find(condition.value, 1, true) ~= nil
    elseif condition.type == "not_sender_domain" then
        local domain = extract_domain(mail.from)
        if condition.value and domain then
            return domain ~= condition.value
        end
    end
    return false
end
--[[
    加载模板
    @param mode string 模板模式
    @param custom_template table 自定义模板
]]
function _M.set_template(mode, custom_template)
    if custom_template then
        ReplyTemplates[mode] = custom_template
    end
end
--[[
    获取模板
    @param mode string 模板模式
    @return table|nil 模板
]]
function _M.get_template(mode)
    return ReplyTemplates[mode]
end
return _M
