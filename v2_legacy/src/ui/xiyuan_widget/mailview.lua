--[[
  xiyuan_widget/mailview.lua - GUI 邮件阅读器组件

  提供邮件内容显示 UI 组件，支持加密邮件解锁

  功能：
  - 邮件头部显示（发件人、收件人、主题、时间）
  - HTML/纯文本内容渲染
  - 附件显示和下载
  - 加密邮件解锁界面
  - 回复/转发/更多操作
  - 事件回调

  Author: XiYuan Mail Team
  Version: 2.0.0
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local Button = require("src.ui.xiyuan_widget.button")
local Label = require("src.ui.xiyuan_widget.label")
local ScrollView = require("src.ui.xiyuan_widget.scroll_view")

local MailView = setmetatable({}, { __index = Widget })
MailView.__index = MailView

-- 显示模式
MailView.MODE = {
    PLAIN = "plain",       -- 纯文本
    HTML = "html",         -- HTML
    RAW = "raw",           -- 原始
}

-- 加密状态
MailView.ENCRYPT_STATE = {
    NONE = "none",         -- 未加密
    LOCKED = "locked",     -- 已加密未解锁
    UNLOCKED = "unlocked", -- 已解锁
}

-- 创建 MailView 实例
function MailView.new(options)
    local self = setmetatable(Widget.new(options), MailView)

    options = options or {}

    -- 邮件数据
    self.message = options.message or nil
    self.decrypted_content = nil

    -- 显示选项
    self.mode = options.mode or MailView.MODE.PLAIN
    self.show_headers = options.show_headers ~= false
    self.show_attachments = options.show_attachments ~= false
    self.show_avatars = options.show_avatars ~= false

    -- 工具栏按钮
    self.show_toolbar = options.show_toolbar ~= false
    self.toolbar_buttons = {
        {id = "reply", icon = "↩", label = "回复"},
        {id = "reply_all", icon = "↪", label = "全部回复"},
        {id = "forward", icon = "→", label = "转发"},
        {id = "archive", icon = "📦", label = "存档"},
        {id = "delete", icon = "🗑", label = "删除"},
        {id = "more", icon = "⋮", label = "更多"},
    }

    -- 颜色配置
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        header_background = options.header_background or "#f8f9fa",
        header_foreground = options.header_foreground or "#202124",
        sender_color = options.sender_color or "#1a73e8",
        subject_color = options.subject_color or "#202124",
        time_color = options.time_color or "#5f6368",
        border = options.border_color or "#dadce0",
        attachment_background = options.attachment_background or "#f1f3f4",
        toolbar_background = options.toolbar_background or "#ffffff",
        button_hover = options.button_hover or "#e8eaed",
    }

    -- 回调
    self.on_reply = options.on_reply
    self.on_reply_all = options.on_reply_all
    self.on_forward = options.on_forward
    self.on_delete = options.on_delete
    self.on_archive = options.on_archive
    self.on_attachment_click = options.on_attachment_click
    self.on_decrypt = options.on_decrypt  -- 加密邮件解锁回调

    -- 布局尺寸
    self.header_height = options.header_height or 120
    self.toolbar_height = options.toolbar_height or 40
    self.attachment_bar_height = options.attachment_bar_height or 50

    -- 可聚焦
    self.focusable = true

    return self
end

-- 设置邮件
function MailView:set_message(message)
    self.message = message
    self.decrypted_content = nil
    self:invalidate()
end

-- 获取邮件
function MailView:get_message()
    return self.message
end

-- 清除邮件
function MailView:clear()
    self.message = nil
    self.decrypted_content = nil
    self:invalidate()
end

-- 获取加密状态
function MailView:get_encrypt_state()
    if not self.message then
        return MailView.ENCRYPT_STATE.NONE
    end
    if self.message.encrypted then
        return self.decrypted_content and MailView.ENCRYPT_STATE.UNLOCKED or MailView.ENCRYPT_STATE.LOCKED
    end
    return MailView.ENCRYPT_STATE.NONE
end

-- 解锁加密邮件
function MailView:decrypt(password)
    if not self.message or not self.message.encrypted then
        return false, "邮件未加密"
    end

    -- 调用回调进行解密
    if self.on_decrypt then
        local success, result = self:on_decrypt(self.message, password)
        if success then
            self.decrypted_content = result
            self:invalidate()
            return true
        else
            return false, result or "解密失败"
        end
    end

    return false, "未配置解密回调"
end

-- 锁定邮件
function MailView:lock()
    self.decrypted_content = nil
    self:invalidate()
end

-- 切换显示模式
function MailView:toggle_mode()
    if self.mode == MailView.MODE.PLAIN then
        self.mode = MailView.MODE.HTML
    else
        self.mode = MailView.MODE.PLAIN
    end
    self:invalidate()
end

-- 设置显示模式
function MailView:set_mode(mode)
    if mode == MailView.MODE.PLAIN or mode == MailView.MODE.HTML or mode == MailView.MODE.RAW then
        self.mode = mode
        self:invalidate()
    end
end

-- 获取邮件正文
function MailView:get_body()
    if not self.message then return "" end

    local state = self:get_encrypt_state()
    if state == MailView.ENCRYPT_STATE.LOCKED then
        return nil  -- 加密状态不返回正文
    end

    -- 返回解密后的内容或原始内容
    if state == MailView.ENCRYPT_STATE.UNLOCKED and self.decrypted_content then
        return self.decrypted_content.body or self.decrypted_content.html or self.message.body
    end

    -- 根据模式返回不同内容
    if self.mode == MailView.MODE.HTML and self.message.body_html then
        return self.message.body_html
    end

    return self.message.body_plain or self.message.body or ""
end

-- 获取附件列表
function MailView:get_attachments()
    if not self.message then return {} end
    return self.message.attachments or {}
end

-- 是否显示正文（根据加密状态）
function MailView:can_show_body()
    return self:get_encrypt_state() ~= MailView.ENCRYPT_STATE.LOCKED
end

-- 工具栏点击处理
function MailView:handle_toolbar_action(action_id)
    if not self.message then return end

    local handlers = {
        reply = self.on_reply,
        reply_all = self.on_reply_all,
        forward = self.on_forward,
        delete = self.on_delete,
        archive = self.on_archive,
    }

    local handler = handlers[action_id]
    if handler then
        handler(self.message)
    end
end

-- 附件图标映射
function MailView:get_attachment_icon(mime_type)
    if not mime_type then return "📎" end

    local lower = mime_type:lower()

    if lower:match("^image/") then
        return "🖼️"
    elseif lower:match("^video/") then
        return "🎬"
    elseif lower:match("^audio/") then
        return "🎵"
    elseif lower:match("pdf") then
        return "📄"
    elseif lower:match("zip") or lower:match("rar") or lower:match("tar") or lower:match("gz") then
        return "📦"
    elseif lower:match("doc") or lower:match("docx") then
        return "📝"
    elseif lower:match("xls") or lower:match("xlsx") then
        return "📊"
    elseif lower:match("ppt") or lower:match("pptx") then
        return "📊"
    elseif lower:match("text/") or lower:match("txt") or lower:match("plain") then
        return "📃"
    elseif lower:match("html") or lower:match("css") or lower:match("javascript") then
        return "💻"
    else
        return "📎"
    end
end

-- 格式化日期
function MailView:format_date(timestamp)
    if not timestamp then return "" end

    local now = os.time()
    local diff = now - timestamp
    local t = os.date("*t", timestamp)

    if diff < 86400 then
        -- 今天
        return os.date("%H:%M", timestamp)
    elseif diff < 172800 then
        -- 昨天
        return "昨天 " .. os.date("%H:%M", timestamp)
    elseif diff < 604800 then
        -- 本周
        local days = {"周日", "周一", "周二", "周三", "周四", "周五", "周六"}
        return days[t.wday] .. " " .. os.date("%H:%M", timestamp)
    else
        return os.date("%Y-%m-%d %H:%M", timestamp)
    end
end

-- 获取首选尺寸
function MailView:get_preferred_size()
    return {
        width = 600,
        height = 500,
    }
end

-- 导出
return MailView
