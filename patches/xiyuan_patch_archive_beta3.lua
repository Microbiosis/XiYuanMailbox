--- 补丁: D-006 邮件归档快捷键
--- 文件: src/service/xiyuan_mailbox/archive.lua
--- 功能: 添加邮件归档快捷键和自动化

local M = {}
M.__index = M

--- 归档操作常量
local ARCHIVE_FOLDER = "INBOX.Archive"

--- 创建归档管理器
-- @param mailbox XiyuanMailbox 邮箱实例
function M.new(mailbox)
    local self = setmetatable({}, M)
    self.mailbox = mailbox
    self.account = mailbox.account
    self.archive_folders = {
        "Archive",
        "[Gmail]/All Mail",
        "INBOX.Archive",
    }
    self.auto_archive_rules = {} -- 自动归档规则
    return self
end

--- 归档单封邮件
-- @param mail XiyuanMail 邮件对象
-- @return boolean, string 是否成功
function M:archive_mail(mail)
    -- 查找可用的归档文件夹
    local archive_folder = self:_find_archive_folder()
    if not archive_folder then
        return false, "未找到归档文件夹"
    end

    -- 移动邮件到归档
    local ok, err = self.mailbox:move(mail, archive_folder)
    if not ok then
        return false, err
    end

    return true, archive_folder
end

--- 批量归档邮件
-- @param mails table 邮件列表
-- @return table 成功/失败统计
function M:archive_batch(mails)
    local result = {
        total = #mails,
        success = 0,
        failed = 0,
        errors = {}
    }

    for _, mail in ipairs(mails) do
        local ok, err = self:archive_mail(mail)
        if ok then
            result.success = result.success + 1
        else
            result.failed = result.failed + 1
            table.insert(result.errors, {
                uid = mail:get_uid(),
                error = err
            })
        end
    end

    return result
end

--- 自动归档规则
-- @param rule table 规则 { name, conditions, target }
-- @return function 取消函数
function M:add_auto_archive_rule(rule)
    table.insert(self.auto_archive_rules, rule)

    -- 返回取消函数
    local self_ref = self
    return function()
        for i, r in ipairs(self_ref.auto_archive_rules) do
            if r == rule then
                table.remove(self_ref.auto_archive_rules, i)
                break
            end
        end
    end
end

--- 执行自动归档
-- @param folder string 源文件夹
-- @return table 归档结果
function M:run_auto_archive(folder)
    local result = {
        processed = 0,
        archived = 0,
        rules_matched = {}
    }

    -- 获取文件夹中的邮件
    local mails = self.mailbox:get_emails(folder)
    local archive_folder = self:_find_archive_folder()

    if not archive_folder then
        return nil, "未找到归档文件夹"
    end

    for _, mail in ipairs(mails) do
        result.processed = result.processed + 1

        -- 检查每条规则
        for _, rule in ipairs(self.auto_archive_rules) do
            if self:_match_rule(mail, rule) then
                local ok = self.mailbox:move(mail, archive_folder)
                if ok then
                    result.archived = result.archived + 1
                    table.insert(result.rules_matched, {
                        uid = mail:get_uid(),
                        rule = rule.name
                    })
                end
                break -- 只匹配第一条规则
            end
        end
    end

    return result
end

--- 创建默认归档规则
function M:setup_default_rules()
    -- 已读超过 30 天的邮件自动归档
    self:add_auto_archive_rule({
        name = "已读旧邮件",
        conditions = {
            { field = "flags", op = "contains", value = "\\SEEN" },
            { field = "age", op = "gt", value = 30 } -- 天
        },
        target = "archive"
    })

    -- 来自新闻邮件列表的邮件
    self:add_auto_archive_rule({
        name = "新闻邮件列表",
        conditions = {
            { field = "from", op = "contains", value = "-subscribe@" }
        },
        target = "archive"
    })

    -- 系统通知邮件
    self:add_auto_archive_rule({
        name = "系统通知",
        conditions = {
            { field = "from", op = "contains", value = "noreply@" }
        },
        target = "archive"
    })
end

--- 查找可用的归档文件夹
function M:_find_archive_folder()
    local folders = self.mailbox:get_folders()

    for _, name in ipairs(self.archive_folders) do
        for _, folder in ipairs(folders) do
            if folder.name == name or folder.path == name then
                return name
            end
        end
    end

    -- 如果没有归档文件夹，创建默认
    return self:_create_archive_folder()
end

--- 创建归档文件夹
function M:_create_archive_folder()
    local ok, err = self.mailbox:create_folder("Archive")
    if ok then
        return "Archive"
    end
    return nil, err
end

--- 检查邮件是否匹配规则
function M:_match_rule(mail, rule)
    for _, condition in ipairs(rule.conditions) do
        local field_value = self:_get_mail_field(mail, condition.field)
        local matched = self:_compare(field_value, condition.op, condition.value)

        if not matched then
            return false
        end
    end
    return true
end

--- 获取邮件字段值
function M:_get_mail_field(mail, field)
    if field == "flags" then
        return mail:get_flags()
    elseif field == "from" then
        return mail:get_from()
    elseif field == "subject" then
        return mail:get_subject()
    elseif field == "age" then
        local date = mail:get_internal_date()
        local now = os.time()
        return math.floor((now - date) / 86400) -- 天数
    end
    return nil
end

--- 比较操作
function M:_compare(value, op, target)
    if op == "contains" then
        return value and value:lower():find(target:lower()) ~= nil
    elseif op == "equals" then
        return value == target
    elseif op == "gt" then
        return tonumber(value) > tonumber(target)
    elseif op == "lt" then
        return tonumber(value) < tonumber(target)
    end
    return false
end

--- 获取归档统计
-- @return table 统计信息
function M:get_stats()
    local archive_folder = self:_find_archive_folder()
    if not archive_folder then
        return nil
    end

    local mails = self.mailbox:get_emails(archive_folder)
    local oldest = nil
    local newest = nil

    for _, mail in ipairs(mails) do
        local date = mail:get_internal_date()
        if not oldest or date < oldest then
            oldest = date
        end
        if not newest or date > newest then
            newest = date
        end
    end

    return {
        folder = archive_folder,
        total = #mails,
        oldest_date = oldest,
        newest_date = newest,
        rules_count = #self.auto_archive_rules
    }
end

return M
