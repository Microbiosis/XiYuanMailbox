--[[
XiYuanAnalyzer - 邮箱分析器

汐源邮箱 - 潮汐之源，连接无限

提供邮箱存储分析能力，帮助用户了解邮箱使用情况。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanAnalyzer = {}
XiYuanAnalyzer.__index = XiYuanAnalyzer
XiYuanAnalyzer.__name = "XiYuanAnalyzer"

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 分析维度
XiYuanAnalyzer.DIMENSION = {
    STORAGE = "storage",       -- 存储分析
    AGE = "age",               -- 邮件年龄
    SIZE = "size",             -- 邮件大小
    SENDER = "sender",         -- 发件人统计
    FOLDER = "folder",         -- 文件夹分布
    LABEL = "label",           -- 标签分布
}

--- 分析结果类型
XiYuanAnalyzer.ANALYSIS_TYPE = {
    LARGE_FILES = "large_files",       -- 大文件
    OLD_MAIL = "old_mail",             -- 旧邮件
    DUPLICATE_ATTACHMENTS = "duplicates", -- 重复附件
    UNREAD_LONG = "unread_long",        -- 长期未读
    NEWSLETTER = "newsletter",          -- 订阅邮件
    ARCHIVE_CANDIDATES = "archive_candidates", -- 可归档邮件
}

--- 默认配置
XiYuanAnalyzer.DEFAULTS = {
    large_file_threshold = 10 * 1024 * 1024,  -- 10MB
    old_mail_days = 365,                       -- 1年前
    unread_threshold_days = 30,               -- 30天未读
    max_results = 100,                         -- 最大结果数
}

------------------------------------------------------------------------------
-- 类型定义
------------------------------------------------------------------------------

---@class AnalysisResult
---@field type string 分析类型
---@field count number 匹配数量
---@field total_size number 总大小
---@field items AnalysisItem[] 匹配项列表
---@field recommendations string[] 建议

---@class AnalysisItem
---@field id string 邮件 ID
---@field subject string 主题
---@field from string 发件人
---@field date number 接收时间
---@field size number 大小
---@field folder string 文件夹
---@field reason string 匹配原因

---@class StorageReport
---@field total_size number 总存储大小
---@field total_count number 邮件总数
---@field by_folder table<string, number> 各文件夹大小
---@field by_sender table<string, number> 发件人分布
---@field top_senders MailStat[] 发送最多的用户
---@field size_distribution table<number, number> 大小分布

---@class MailStat
---@field key string 统计键
---@field count number 数量
---@field size number 总大小

------------------------------------------------------------------------------ @en Create new instance
-- 构造函数 @en Create new instance
------------------------------------------------------------------------------ @en Create new instance

--- function XiYuanAnalyzer.new @en Function XiYuanAnalyzer.new
function XiYuanAnalyzer.new(options)
    local self = setmetatable({}, XiYuanAnalyzer)

    self._options = {}
    for k, v in pairs(XiYuanAnalyzer.DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    self._mails = {}
    self._cache = {}

    return self
end

------------------------------------------------------------------------------
-- 数据加载
------------------------------------------------------------------------------

function XiYuanAnalyzer:add_mail(mail)
    if not mail or not mail.id then
        return false
    end

    table.insert(self._mails, {
        id = mail.id,
        subject = mail.subject or "",
        from = mail.from or mail.sender or "",
        to = mail.to or mail.recipients or "",
        date = mail.date or mail.received_at or 0,
        size = mail.size or mail.body_size or 0,
        folder = mail.folder or "INBOX",
        is_read = mail.is_read or mail.seen or false,
        has_attachments = mail.has_attachments or mail.attachments ~= nil,
        attachments = mail.attachments or {},
        labels = mail.labels or {},
        tags = mail.tags or {},
    })

    return true
end

function XiYuanAnalyzer:add_mails(mails)
    local count = 0
    for _, mail in ipairs(mails) do
        if self:add_mail(mail) then
            count = count + 1
        end
    end
    return count
end

function XiYuanAnalyzer:clear()
    self._mails = {}
    self._cache = {}
end

function XiYuanAnalyzer:count()
    return #self._mails
end

------------------------------------------------------------------------------
-- 存储分析
------------------------------------------------------------------------------

function XiYuanAnalyzer:get_storage_report()
    local report = {
        total_size = 0,
        total_count = #self._mails,
        by_folder = {},
        by_sender = {},
        top_senders = {},
        size_distribution = {
            {min = 0, max = 100 * 1024, count = 0},      -- < 100KB
            {min = 100 * 1024, max = 1024 * 1024, count = 0}, -- 100KB - 1MB
            {min = 1024 * 1024, max = 10 * 1024 * 1024, count = 0}, -- 1MB - 10MB
            {min = 10 * 1024 * 1024, max = math.huge, count = 0}, -- > 10MB
        },
    }

    for _, mail in ipairs(self._mails) do
        -- 累计总大小
        report.total_size = report.total_size + mail.size

        -- 按文件夹统计
        report.by_folder[mail.folder] = (report.by_folder[mail.folder] or 0) + mail.size

        -- 按发件人统计
        local sender = self:_extract_domain(mail.from) or mail.from
        if sender then
            report.by_sender[sender] = report.by_sender[sender] or {count = 0, size = 0}
            report.by_sender[sender].count = report.by_sender[sender].count + 1
            report.by_sender[sender].size = report.by_sender[sender].size + mail.size
        end

        -- 大小分布
        for _, range in ipairs(report.size_distribution) do
            if mail.size >= range.min and mail.size < range.max then
                range.count = range.count + 1
                break
            end
        end
    end

    -- 计算 Top 发送者
    local sender_list = {}
    for sender, data in pairs(report.by_sender) do
        table.insert(sender_list, {
            key = sender,
            count = data.count,
            size = data.size,
        })
    end
    table.sort(sender_list, function(a, b) return a.count > b.count end)
    report.top_senders = table.move(sender_list, 1, math.min(10, #sender_list), 1, {})

    return report
end

function XiYuanAnalyzer:_extract_domain(email)
    if not email or type(email) ~= "string" then
        return nil
    end

    local domain = email:match("@(.+)")
    if domain then
        -- 只取主域名
        local parts = {}
        for part in domain:gmatch("[^.]+") do
            table.insert(parts, part)
        end
        if #parts >= 2 then
            return parts[#parts - 1] .. "." .. parts[#parts]
        end
        return domain
    end

    return nil
end

------------------------------------------------------------------------------
-- 专项分析
------------------------------------------------------------------------------

--- 分析大文件
function XiYuanAnalyzer:find_large_files(limit)
    limit = limit or self._options.max_results
    local threshold = self._options.large_file_threshold

    local items = {}
    for _, mail in ipairs(self._mails) do
        if mail.size >= threshold then
            table.insert(items, {
                id = mail.id,
                subject = mail.subject,
                from = mail.from,
                date = mail.date,
                size = mail.size,
                folder = mail.folder,
                has_attachments = mail.has_attachments,
                attachment_count = #(mail.attachments or {}),
                reason = string.format("附件大小 %.2f MB (阈值 %.2f MB)", 
                    mail.size / 1024 / 1024, threshold / 1024 / 1024),
            })
        end
    end

    -- 按大小排序
    table.sort(items, function(a, b) return a.size > b.size end)

    local result = table.move(items, 1, math.min(limit, #items), 1, {})
    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.LARGE_FILES,
        count = #items,
        total_size = self:_sum_sizes(items),
        items = result,
        recommendations = {
            string.format("可删除 %d 个大文件 (%.2f MB)", #items, self:_sum_sizes(items) / 1024 / 1024),
            "考虑将大附件上传到云盘，邮件只保留链接",
        },
    }
end

--- 分析旧邮件
function XiYuanAnalyzer:find_old_mail(days, limit)
    days = days or self._options.old_mail_days
    limit = limit or self._options.max_results

    local cutoff = os.time() - (days * 24 * 3600)
    local items = {}

    for _, mail in ipairs(self._mails) do
        if mail.date > 0 and mail.date < cutoff then
            table.insert(items, {
                id = mail.id,
                subject = mail.subject,
                from = mail.from,
                date = mail.date,
                size = mail.size,
                folder = mail.folder,
                age_days = math.floor((os.time() - mail.date) / 86400),
                reason = string.format("邮件年龄 %d 天 (超过 %d 天阈值)",
                    math.floor((os.time() - mail.date) / 86400), days),
            })
        end
    end

    -- 按日期排序（最旧的在前）
    table.sort(items, function(a, b) return a.date < b.date end)

    local result = table.move(items, 1, math.min(limit, #items), 1, {})
    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.OLD_MAIL,
        count = #items,
        total_size = self:_sum_sizes(items),
        items = result,
        recommendations = {
            string.format("可归档 %d 封旧邮件 (%.2f MB)", #items, self:_sum_sizes(items) / 1024 / 1024),
            "归档后可释放收件箱空间，同时保留历史邮件",
        },
    }
end

--- 分析重复附件
function XiYuanAnalyzer:find_duplicate_attachments(limit)
    limit = limit or 50

    -- 按附件名和大小分组
    local attachment_groups = {}

    for _, mail in ipairs(self._mails) do
        for _, att in ipairs(mail.attachments or {}) do
            local key = (att.filename or att.name or "") .. ":" .. (att.size or 0)
            attachment_groups[key] = attachment_groups[key] or {
                filename = att.filename or att.name or "未知",
                size = att.size or 0,
                count = 0,
                total_size = 0,
                mail_ids = {},
                subjects = {},
            }
            attachment_groups[key].count = attachment_groups[key].count + 1
            attachment_groups[key].total_size = attachment_groups[key].total_size + (att.size or 0)
            table.insert(attachment_groups[key].mail_ids, mail.id)
            table.insert(attachment_groups[key].subjects, mail.subject)
        end
    end

    -- 找出重复的（出现 2 次以上）
    local duplicates = {}
    for _, group in pairs(attachment_groups) do
        if group.count >= 2 then
            table.insert(duplicates, group)
        end
    end

    -- 按总大小排序
    table.sort(duplicates, function(a, b) return a.total_size > b.total_size end)

    local items = {}
    local wasted_space = 0
    for i, dup in ipairs(duplicates) do
        if i > limit then break end
        wasted_space = wasted_space + dup.total_size * (dup.count - 1) / dup.count
        table.insert(items, {
            filename = dup.filename,
            size = dup.size,
            count = dup.count,
            total_size = dup.total_size,
            wasted = dup.total_size * (dup.count - 1) / dup.count,
            sample_subject = dup.subjects[1],
            reason = string.format("附件 '%s' 重复 %d 次", dup.filename, dup.count),
        })
    end

    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.DUPLICATE_ATTACHMENTS,
        count = #duplicates,
        total_size = wasted_space,
        items = items,
        recommendations = {
            string.format("发现 %d 组重复附件，浪费约 %.2f MB", #duplicates, wasted_space / 1024 / 1024),
            "保留最新版本，删除其他重复副本",
        },
    }
end

--- 分析长期未读邮件
function XiYuanAnalyzer:find_unread_long(days, limit)
    days = days or self._options.unread_threshold_days
    limit = limit or self._options.max_results

    local cutoff = os.time() - (days * 24 * 3600)
    local items = {}

    for _, mail in ipairs(self._mails) do
        if not mail.is_read and mail.date > 0 and mail.date < cutoff then
            table.insert(items, {
                id = mail.id,
                subject = mail.subject,
                from = mail.from,
                date = mail.date,
                size = mail.size,
                folder = mail.folder,
                unread_days = math.floor((os.time() - mail.date) / 86400),
                reason = string.format("未读 %d 天", math.floor((os.time() - mail.date) / 86400)),
            })
        end
    end

    -- 按未读天数排序
    table.sort(items, function(a, b) return a.unread_days > b.unread_days end)

    local result = table.move(items, 1, math.min(limit, #items), 1, {})
    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.UNREAD_LONG,
        count = #items,
        total_size = self:_sum_sizes(items),
        items = result,
        recommendations = {
            string.format("%d 封邮件超过 %d 天未读", #items, days),
            "快速浏览或批量标记为已读/归档",
        },
    }
end

--- 分析订阅邮件
function XiYuanAnalyzer:find_newsletter(limit)
    limit = limit or self._options.max_results

    -- 识别Newsletter特征
    local newsletter_patterns = {
        "newsletter", "subscribe", "unsubscribe",
        "no-reply", "noreply", "bounce",
        "mailer-daemon", ".+@news", ".+@newsletter",
        ".+@updates?", ".+@notification",
    }

    local items = {}
    local sender_counts = {}

    -- 统计发件人
    for _, mail in ipairs(self._mails) do
        local sender = mail.from:lower()
        sender_counts[sender] = sender_counts[sender] or {
            count = 0,
            total_size = 0,
            subjects = {},
            sample = mail,
        }
        sender_counts[sender].count = sender_counts[sender].count + 1
        sender_counts[sender].total_size = sender_counts[sender].total_size + mail.size
        if #sender_counts[sender].subjects < 3 then
            table.insert(sender_counts[sender].subjects, mail.subject)
        end
    end

    -- 识别高频率发件人（可能是Newsletter）
    for sender, data in pairs(sender_counts) do
        if data.count >= 5 then  -- 至少 5 封
            local is_newsletter = false
            for _, pattern in ipairs(newsletter_patterns) do
                if sender:match(pattern) then
                    is_newsletter = true
                    break
                end
            end

            -- 也检查主题特征
            if not is_newsletter then
                for _, subject in ipairs(data.subjects) do
                    if subject:lower():match("newsletter") or 
                       subject:lower():match("update") or
                       subject:lower():match("weekly") or
                       subject:lower():match("monthly") then
                        is_newsletter = true
                        break
                    end
                end
            end

            if is_newsletter then
                table.insert(items, {
                    sender = sender,
                    count = data.count,
                    total_size = data.total_size,
                    sample_subjects = data.subjects,
                    reason = string.format("来自 %s 共 %d 封，可能是订阅邮件", sender, data.count),
                })
            end
        end
    end

    -- 按数量排序
    table.sort(items, function(a, b) return a.count > b.count end)

    local result = table.move(items, 1, math.min(limit, #items), 1, {})
    local total_count = 0
    local total_size = 0
    for _, item in ipairs(result) do
        total_count = total_count + item.count
        total_size = total_size + item.total_size
    end

    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.NEWSLETTER,
        count = total_count,
        total_size = total_size,
        sender_count = #items,
        items = result,
        recommendations = {
            string.format("发现 %d 个订阅来源，共 %d 封邮件 (%.2f MB)", 
                #items, total_count, total_size / 1024 / 1024),
            "考虑取消不再需要的订阅，或设置规则自动归档",
        },
    }
end

--- 分析可归档邮件
function XiYuanAnalyzer:find_archive_candidates(days, read_only, limit)
    days = days or 90
    read_only = read_only ~= false  -- 默认只选已读邮件
    limit = limit or self._options.max_results

    local cutoff = os.time() - (days * 24 * 3600)
    local items = {}

    for _, mail in ipairs(self._mails) do
        -- 跳过归档文件夹中的邮件
        if mail.folder:lower() ~= "archive" and mail.folder:lower() ~= "已归档" then
            -- 检查是否满足归档条件
            local is_old = mail.date > 0 and mail.date < cutoff
            local is_read_or_ignore = not read_only or mail.is_read

            if is_old and is_read_or_ignore then
                table.insert(items, {
                    id = mail.id,
                    subject = mail.subject,
                    from = mail.from,
                    date = mail.date,
                    size = mail.size,
                    folder = mail.folder,
                    is_read = mail.is_read,
                    age_days = math.floor((os.time() - mail.date) / 86400),
                    reason = string.format("%s超过 %d 天", 
                        mail.is_read and "已读" or "未读", days),
                })
            end
        end
    end

    -- 按日期排序
    table.sort(items, function(a, b) return a.date < b.date end)

    local result = table.move(items, 1, math.min(limit, #items), 1, {})
    return {
        type = XiYuanAnalyzer.ANALYSIS_TYPE.ARCHIVE_CANDIDATES,
        count = #items,
        total_size = self:_sum_sizes(items),
        items = result,
        recommendations = {
            string.format("建议归档 %d 封邮件 (%.2f MB)", 
                #items, self:_sum_sizes(items) / 1024 / 1024),
            "归档邮件仍可搜索，释放收件箱空间",
        },
    }
end

------------------------------------------------------------------------------
-- 综合分析
------------------------------------------------------------------------------

function XiYuanAnalyzer:analyze_all()
    return {
        storage = self:get_storage_report(),
        large_files = self:find_large_files(20),
        old_mail = self:find_old_mail(365, 50),
        duplicates = self:find_duplicate_attachments(20),
        unread_long = self:find_unread_long(30, 30),
        newsletter = self:find_newsletter(10),
        archive_candidates = self:find_archive_candidates(90, true, 50),
    }
end

function XiYuanAnalyzer:get_summary()
    local storage = self:get_storage_report()
    local old = self:find_old_mail(365, 1)
    local large = self:find_large_files(1)
    local duplicates = self:find_duplicate_attachments(1)
    local unread = self:find_unread_long(30, 1)

    return {
        total_mails = storage.total_count,
        total_size = storage.total_size,
        total_size_mb = math.floor(storage.total_size / 1024 / 1024),
        oldest_mail_age = old.count > 0 and old.items[1] and old.items[1].age_days or 0,
        potential_savings = old.total_size + large.total_size + duplicates.total_size,
        potential_savings_mb = math.floor((old.total_size + large.total_size + duplicates.total_size) / 1024 / 1024),
        unread_count = unread.count,
    }
end

------------------------------------------------------------------------------
-- 辅助方法
------------------------------------------------------------------------------

function XiYuanAnalyzer:_sum_sizes(items)
    local total = 0
    for _, item in ipairs(items) do
        total = total + (item.size or 0)
    end
    return total
end

function XiYuanAnalyzer:set_option(key, value)
    self._options[key] = value
end

function XiYuanAnalyzer:get_option(key)
    return self._options[key]
end

------------------------------------------------------------------------------
-- 便捷函数
------------------------------------------------------------------------------

function XiYuanAnalyzer.analyze_mails(mails, options)
    local analyzer = XiYuanAnalyzer.new(options)
    analyzer:add_mails(mails)
    return analyzer:analyze_all()
end

function XiYuanAnalyzer.get_summary_from_mails(mails, options)
    local analyzer = XiYuanAnalyzer.new(options)
    analyzer:add_mails(mails)
    return analyzer:get_summary()
end

return XiYuanAnalyzer
