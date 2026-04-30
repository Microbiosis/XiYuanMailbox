--[[
  xiyuan_mailbox/archive.lua - 邮件归档服务

  提供邮件归档、移动、批量操作功能
]]

local xiyuan_mailbox_archive = {
    version = "2.0.0",
}

-- 归档状态
local ARCHIVE_STATUS = {
    PENDING = "pending",
    RUNNING = "running",
    COMPLETED = "completed",
    FAILED = "failed",
}

-- 归档规则
local ArchiveRule = {}
ArchiveRule.__index = ArchiveRule

function ArchiveRule.new(config)
    local self = setmetatable({}, ArchiveRule)
    self.id = config.id
    self.name = config.name or "Unnamed Rule"
    self.folder = config.folder or "Archive"
    self.age_days = config.age_days or 0
    self.from = config.from or {}
    self.to = config.to or {}
    self.subject = config.subject or ""
    self.has_attachment = config.has_attachment
    self.labels = config.labels or {}
    self.enabled = config.enabled ~= false
    return self
end

function ArchiveRule:matches(email)
    -- 检查年龄
    if self.age_days > 0 then
        local age = os.time() - email.date
        local age_days = age / 86400
        if age_days < self.age_days then
            return false
        end
    end

    -- 检查发件人
    if #self.from > 0 then
        local found = false
        for _, pattern in ipairs(self.from) do
            if email.from:match(pattern) then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end

    -- 检查收件人
    if #self.to > 0 then
        local found = false
        for _, pattern in ipairs(self.to) do
            if email.to:match(pattern) then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end

    -- 检查主题
    if self.subject and #self.subject > 0 then
        if not email.subject:match(self.subject) then
            return false
        end
    end

    -- 检查附件
    if self.has_attachment ~= nil then
        if self.has_attachment and not email.has_attachment then
            return false
        end
        if not self.has_attachment and email.has_attachment then
            return false
        end
    end

    -- 检查标签
    if #self.labels > 0 then
        local found = false
        for _, label in ipairs(self.labels) do
            if email.labels and email.labels[label] then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end

    return true
end

-- 归档管理器
local ArchiveManager = {}
ArchiveManager.__index = ArchiveManager

function ArchiveManager.new(config)
    local self = setmetatable({}, ArchiveManager)
    self.rules = {}
    self.status = ARCHIVE_STATUS.PENDING
    self.progress = 0
    self.total = 0
    self.processed = 0
    self.failed = 0
    self.on_progress = config.on_progress
    self.on_complete = config.on_complete
    self.on_error = config.on_error
    self.storage = config.storage
    return self
end

-- 添加归档规则
function ArchiveManager:add_rule(rule)
    table.insert(self.rules, rule)
end

-- 移除归档规则
function ArchiveManager:remove_rule(rule_id)
    for i, rule in ipairs(self.rules) do
        if rule.id == rule_id then
            table.remove(self.rules, i)
            return true
        end
    end
    return false
end

-- 执行归档
function ArchiveManager:archive(emails)
    self.status = ARCHIVE_STATUS.RUNNING
    self.progress = 0
    self.total = #emails
    self.processed = 0
    self.failed = 0

    local results = {
        archived = {},
        failed = {},
        skipped = {},
    }

    for i, email in ipairs(emails) do
        local archived = false

        -- 检查匹配规则
        for _, rule in ipairs(self.rules) do
            if rule.enabled and rule:matches(email) then
                local ok, err = self:_archive_email(email, rule)
                if ok then
                    table.insert(results.archived, {
                        email_id = email.id,
                        rule_id = rule.id,
                        folder = rule.folder,
                    })
                    archived = true
                else
                    table.insert(results.failed, {
                        email_id = email.id,
                        rule_id = rule.id,
                        error = err,
                    })
                    self.failed = self.failed + 1
                end
                break
            end
        end

        if not archived then
            table.insert(results.skipped, email.id)
        end

        self.processed = self.processed + 1
        self.progress = self.processed / self.total

        if self.on_progress then
            self.on_progress(self.progress, self.processed, self.total)
        end
    end

    self.status = ARCHIVE_STATUS.COMPLETED

    if self.on_complete then
        self.on_complete(results)
    end

    return results
end

-- 归档单个邮件
function ArchiveManager:_archive_email(email, rule)
    if not self.storage then
        return false, "存储未配置"
    end

    -- 移动到归档文件夹
    return self.storage:move_email(email.id, rule.folder)
end

-- 手动归档
function ArchiveManager:archive_single(email_id, target_folder)
    target_folder = target_folder or "Archive"
    if not self.storage then
        return false, "存储未配置"
    end
    return self.storage:move_email(email_id, target_folder)
end

-- 批量归档（按年龄）
function ArchiveManager:archive_by_age(folder, days)
    days = days or 365

    if not self.storage then
        return false, "存储未配置"
    end

    local cutoff = os.time() - (days * 86400)
    local emails = self.storage:get_emails({
        folder = folder,
        older_than = cutoff,
    })

    return self:archive(emails)
end

-- 获取状态
function ArchiveManager:get_status()
    return {
        status = self.status,
        progress = self.progress,
        total = self.total,
        processed = self.processed,
        failed = self.failed,
    }
end

-- 创建预设规则
function ArchiveManager.create_preset_rules()
    return {
        ArchiveRule.new({
            id = "newsletter",
            name = "Newsletter 自动归档",
            age_days = 30,
            from = {
                "@newsletter%.",
                "-newsletter@",
                "-announce@",
                "-updates@",
            },
            folder = "Archive/Newsletter",
            enabled = true,
        }),
        ArchiveRule.new({
            id = "social",
            name = "社交媒体通知归档",
            age_days = 14,
            from = {
                "@facebook%.",
                "@twitter%.",
                "@instagram%.",
                "@linkedin%.",
                "-notification@",
                "-noreply@",
            },
            folder = "Archive/Social",
            enabled = true,
        }),
        ArchiveRule.new({
            id = "receipt",
            name = "收据和账单归档",
            age_days = 90,
            has_attachment = true,
            subject = "[Receipt|Invoice|Bill|账单|收据|发票]",
            folder = "Archive/Receipts",
            enabled = true,
        }),
    }
end

xiyuan_mailbox_archive.Rule = ArchiveRule
xiyuan_mailbox_archive.Manager = ArchiveManager
xiyuan_mailbox_archive.STATUS = ARCHIVE_STATUS

return xiyuan_mailbox_archive
