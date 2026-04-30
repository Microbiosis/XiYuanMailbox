--[[
  xiyuan_desktop/xiyuan_mail_app.lua - 邮件桌面应用

  邮件客户端的桌面应用入口，整合所有邮件功能
]]

local EventBus = require("tui.desktop.xiyuan_desktop.event_bus")
local MailWindow = require("tui.desktop.xiyuan_desktop.xiyuan_mail_window")

local MailApp = {}
MailApp.__index = MailApp

-- 创建邮件应用
function MailApp.new(config)
    local self = setmetatable({}, MailApp)

    config = config or {}

    -- 应用名称
    self.name = config.name or "汐源邮箱"
    self.app_id = config.app_id or "com.xiyuan.mailbox"
    self.version = config.version or "2.0.1"

    -- 配置
    self.config = config
    self.theme = config.theme or "light"

    -- 核心组件
    self.mail_window = nil

    -- 邮件数据
    self.accounts = {}
    self.current_account = nil
    self.cache = {}

    -- 回调
    self.on_account_add = config.on_account_add
    self.on_account_remove = config.on_account_remove
    self.on_sync_start = config.on_sync_start
    self.on_sync_complete = config.on_sync_complete
    self.on_sync_error = config.on_sync_error

    -- 事件总线
    self.event_bus = EventBus.new()

    return self
end

-- ============================================
-- 生命周期
-- ============================================

-- 初始化
function MailApp:initialize()
    -- 创建邮件窗口
    self:_create_mail_window()

    return true
end

-- 创建邮件窗口
function MailApp:_create_mail_window()
    self.mail_window = MailWindow.new({
        title = self.name,
        width = self.config.window_width or 1200,
        height = self.config.window_height or 800,
        on_folder_change = function(folder_id)
            self:on_folder_change(folder_id)
        end,
        on_message_select = function(message)
            self:on_message_select(message)
        end,
        on_message_double_click = function(message)
            self:on_message_double_click(message)
        end,
        on_compose = function()
            self:on_compose()
        end,
        on_reply = function(message)
            self:on_reply(message)
        end,
        on_forward = function(message)
            self:on_forward(message)
        end,
        on_delete = function(message)
            self:on_delete(message)
        end,
        on_refresh = function(folder_id)
            self:on_refresh(folder_id)
        end,
        on_search = function(query)
            self:on_search(query)
        end,
        on_decrypt = function(message, password)
            return self:decrypt_message(message, password)
        end,
    })

    self.mail_window:initialize()
end

-- ============================================
-- 事件处理
-- ============================================

-- 文件夹切换
function MailApp:on_folder_change(folder_id)
    self:load_folder_messages(folder_id)
end

-- 邮件选择
function MailApp:on_message_select(message)
    -- 可用于记录阅读历史等
end

-- 邮件双击
function MailApp:on_message_double_click(message)
    -- 打开新窗口查看或编辑
end

-- 写邮件
function MailApp:on_compose()
    self:_open_compose_window()
end

-- 回复
function MailApp:on_reply(message)
    self:_open_compose_window({
        mode = "reply",
        original_message = message,
        to = message.reply_to or message.from,
        subject = "Re: " .. (message.subject or ""),
    })
end

-- 转发
function MailApp:on_forward(message)
    self:_open_compose_window({
        mode = "forward",
        original_message = message,
        subject = "Fwd: " .. (message.subject or ""),
    })
end

-- 删除
function MailApp:on_delete(message)
    self:move_message(message, "trash")
end

-- 刷新
function MailApp:on_refresh(folder_id)
    folder_id = folder_id or self.mail_window:get_current_folder_id()
    self:sync_folder(folder_id)
end

-- 搜索
function MailApp:on_search(query)
    if query and query ~= "" then
        self:search_messages(query)
    else
        self.mail_window:clear_search()
    end
end

-- ============================================
-- 数据操作
-- ============================================

-- 加载文件夹邮件
function MailApp:load_folder_messages(folder_id)
    local mock_messages = self:_generate_mock_messages(folder_id)
    self.mail_window:set_messages(mock_messages)
    self:_update_folder_counts()
end

-- 同步文件夹
function MailApp:sync_folder(folder_id)
    if self.on_sync_start then
        self.on_sync_start(folder_id)
    end

    self:load_folder_messages(folder_id)

    if self.on_sync_complete then
        self.on_sync_complete(folder_id)
    end
end

-- 搜索邮件
function MailApp:search_messages(query)
    local results = {}
    for _, msg in ipairs(self.cache.messages or {}) do
        if msg.subject and msg.subject:lower():find(query:lower()) then
            table.insert(results, msg)
        end
    end
    self.mail_window:set_search_results(results)
end

-- 移动邮件
function MailApp:move_message(message, target_folder)
    self.mail_window:remove_message(message.id)
end

-- 解密邮件
function MailApp:decrypt_message(message, password)
    return false, "解密功能待实现"
end

-- 更新文件夹计数
function MailApp:_update_folder_counts()
    local counts = {
        inbox = {unread = 5, total = 100},
        sent = {unread = 0, total = 50},
        drafts = {unread = 2, total = 5},
        trash = {unread = 0, total = 10},
        archive = {unread = 1, total = 30},
        spam = {unread = 3, total = 8},
        starred = {unread = 0, total = 10},
        important = {unread = 2, total = 15},
    }
    self.mail_window:update_folder_counts(counts)
end

-- 打开写邮件窗口
function MailApp:_open_compose_window(options)
    options = options or {}
    -- 创建写邮件窗口的逻辑
end

-- ============================================
-- 模拟数据
-- ============================================

function MailApp:_generate_mock_messages(folder_id)
    local messages = {}
    local senders = {"张三", "李四", "王五", "赵六", "钱七", "孙八", "周九", "吴十"}
    local subjects = {
        "会议通知：项目进度汇报",
        "关于 Q4 季度报告",
        "Re: 代码审查反馈",
        "重要：系统升级公告",
        "周末活动安排",
        "新功能开发计划",
        "客户反馈汇总",
        "月度工作总结",
    }

    for i = 1, 10 do
        table.insert(messages, {
            id = folder_id .. "_" .. i,
            from = senders[i % #senders + 1],
            from_email = senders[i % #senders + 1] .. "@example.com",
            to = "user@example.com",
            subject = subjects[i % #subjects + 1],
            date = os.time() - (i * 3600),
            unread = (i % 3 == 0),
            starred = (i % 5 == 0),
            has_attachment = (i % 4 == 0),
            snippet = "这是邮件的预览内容，展示了邮件的开头部分...",
            body_plain = "邮件正文内容...\n\n谢谢！",
            attachments = i % 4 == 0 and {
                {name = "附件" .. i .. ".pdf", size = 1024 * 100, mime_type = "application/pdf"}
            } or nil,
        })
    end

    return messages
end

-- ============================================
-- 导出
-- ============================================

return MailApp
