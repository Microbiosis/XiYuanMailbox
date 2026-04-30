--[[
  xiyuan_sync/smtp_sync.lua - SMTP 同步

  提供 SMTP 草稿同步功能
]]

local SMTPSync = {}
SMTPSync.__index = SMTPSync

-- 同步状态
local SYNC_STATE = {
    IDLE = "idle",
    SYNCING = "syncing",
    SENDING = "sending",
    PAUSED = "paused",
    ERROR = "error",
}

-- 创建同步器
function SMTPSync.new(client, account)
    local self = setmetatable({}, SMTPSync)

    self.client = client
    self.account = account

    -- 同步状态
    self.state = SYNC_STATE.IDLE

    -- 草稿队列
    self.draft_queue = {}
    self.sending_queue = {}
    self.sent_queue = {}
    self.failed_queue = {}

    -- 配置
    self.config = {
        auto_save_interval = 60,
        auto_send = false,
        retry_count = 3,
        retry_delay = 30,
    }

    -- 回调
    self.on_send_start = nil
    self.on_send_complete = nil
    self.on_send_failed = nil
    self.on_draft_saved = nil

    return self
end

-- 设置配置
function SMTPSync:configure(options)
    for key, value in pairs(options) do
        self.config[key] = value
    end
    return self
end

-- 添加草稿
function SMTPSync:add_draft(draft)
    local draft_id = draft.id or os.time() .. math.random(1000, 9999)

    local draft_entry = {
        id = draft_id,
        message = draft.message,
        recipients = draft.recipients,
        subject = draft.subject,
        created_at = os.time(),
        updated_at = os.time(),
        status = "draft",
        retry_count = 0,
    }

    self.draft_queue[draft_id] = draft_entry

    self:_save_drafts()

    return draft_id
end

-- 更新草稿
function SMTPSync:update_draft(draft_id, updates)
    local draft = self.draft_queue[draft_id]

    if not draft then
        return false, "Draft not found"
    end

    -- 更新字段
    for key, value in pairs(updates) do
        if key ~= "id" then
            draft[key] = value
        end
    end

    draft.updated_at = os.time()

    self:_save_drafts()

    if self.on_draft_saved then
        self.on_draft_saved(self, draft)
    end

    return true
end

-- 删除草稿
function SMTPSync:delete_draft(draft_id)
    if self.draft_queue[draft_id] then
        self.draft_queue[draft_id] = nil
        self:_save_drafts()
        return true
    end
    return false, "Draft not found"
end

-- 获取草稿
function SMTPSync:get_draft(draft_id)
    return self.draft_queue[draft_id]
end

-- 获取所有草稿
function SMTPSync:get_all_drafts()
    local drafts = {}
    for _, draft in pairs(self.draft_queue) do
        table.insert(drafts, draft)
    end
    table.sort(drafts, function(a, b)
        return (a.updated_at or 0) > (b.updated_at or 0)
    end)
    return drafts
end

-- 发送邮件
function SMTPSync:send(draft_id)
    if not self.client then
        return false, "No client"
    end

    if self.state == SYNC_STATE.SYNCING then
        return false, "Already syncing"
    end

    local draft = self.draft_queue[draft_id]

    if not draft then
        return false, "Draft not found"
    end

    self.state = SYNC_STATE.SENDING

    -- 触发开始回调
    if self.on_send_start then
        self.on_send_start(self, draft)
    end

    -- 发送邮件
    local ok, err = self:_send_message(draft)

    if ok then
        -- 移动到已发送队列
        self.sent_queue[draft_id] = draft
        self.sent_queue[draft_id].sent_at = os.time()
        self.sent_queue[draft_id].status = "sent"

        -- 从草稿队列移除
        self.draft_queue[draft_id] = nil

        -- 触发完成回调
        if self.on_send_complete then
            self.on_send_complete(self, draft)
        end

        self:_save_sent()
    else
        -- 记录失败
        draft.status = "failed"
        draft.last_error = err
        draft.retry_count = (draft.retry_count or 0) + 1

        if self.config.auto_send and draft.retry_count < self.config.retry_count then
            -- 重新加入队列
            table.insert(self.sending_queue, draft_id)
        else
            self.failed_queue[draft_id] = draft

            if self.on_send_failed then
                self.on_send_failed(self, draft, err)
            end
        end
    end

    self.state = SYNC_STATE.IDLE
    self:_save_drafts()

    return ok, err
end

-- 发送消息
function SMTPSync:_send_message(draft)
    local MIME = require("src.protocol.xiyuan_smtp.mime")
    local Command = require("src.protocol.xiyuan_smtp.command")

    local message = draft.message

    if type(message) == "table" then
        message = message:build()
    end

    -- 获取收件人
    local recipients = {}

    if draft.recipients.to then
        for _, to in ipairs(draft.recipients.to) do
            table.insert(recipients, to)
        end
    end

    if draft.recipients.cc then
        for _, cc in ipairs(draft.recipients.cc) do
            table.insert(recipients, cc)
        end
    end

    if draft.recipients.bcc then
        for _, bcc in ipairs(draft.recipients.bcc) do
            table.insert(recipients, bcc)
        end
    end

    -- 获取发件人
    local from = self.account.email

    if draft.from then
        from = draft.from
    end

    -- 构建命令
    local commands = Command.build_message(from, recipients, message)

    -- 发送
    for _, cmd in ipairs(commands) do
        local cmd_str

        if type(cmd) == "table" and cmd.is_data then
            cmd_str = cmd.content
        else
            cmd_str = cmd:build()
        end

        local response = self.client:send_command(cmd_str)

        if response and not response.is_success then
            return false, response.message
        end
    end

    return true
end

-- 重试失败的消息
function SMTPSync:retry_failed()
    for draft_id, draft in pairs(self.failed_queue) do
        if draft.retry_count < self.config.retry_count then
            table.insert(self.sending_queue, draft_id)
            self.failed_queue[draft_id] = nil
        end
    end

    -- 处理队列
    return self:_process_queue()
end

-- 处理发送队列
function SMTPSync:_process_queue()
    if #self.sending_queue == 0 then
        return true
    end

    local results = {}

    while #self.sending_queue > 0 do
        local draft_id = table.remove(self.sending_queue, 1)
        local ok, err = self:send(draft_id)

        table.insert(results, {
            id = draft_id,
            ok = ok,
            error = err,
        })
    end

    return results
end

-- 保存草稿到本地
function SMTPSync:_save_drafts()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    storage:save("drafts.json", self.draft_queue)
end

-- 保存已发送
function SMTPSync:_save_sent()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    storage:save("sent.json", self.sent_queue)
end

-- 加载本地草稿
function SMTPSync:_load_drafts()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    local drafts = storage:load("drafts.json")

    if drafts and type(drafts) == "table" then
        self.draft_queue = drafts
    end
end

-- 加载已发送
function SMTPSync:_load_sent()
    local Storage = require("src.storage.xiyuan_storage")
    local storage = Storage.new({
        data_dir = "~/.xiyuan/data/" .. self.account.id,
    })

    local sent = storage:load("sent.json")

    if sent and type(sent) == "table" then
        self.sent_queue = sent
    end
end

-- 获取状态
function SMTPSync:get_status()
    return {
        state = self.state,
        draft_count = #self.draft_queue,
        queue_count = #self.sending_queue,
        sent_count = #self.sent_queue,
        failed_count = #self.failed_queue,
    }
end

-- 清理旧草稿
function SMTPSync:cleanup_old_drafts(days)
    days = days or 30
    local cutoff = os.time() - (days * 24 * 60 * 60)

    local removed = 0

    for draft_id, draft in pairs(self.draft_queue) do
        if (draft.updated_at or draft.created_at) < cutoff then
            self.draft_queue[draft_id] = nil
            removed = removed + 1
        end
    end

    self:_save_drafts()

    return removed
end

SMTPSync.STATE = SYNC_STATE

return SMTPSync
