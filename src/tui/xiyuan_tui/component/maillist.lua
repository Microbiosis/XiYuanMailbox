---
--- 汐源邮箱 TUI - 邮件列表组件
---
--- 将 GUI maillist 组件适配到终端渲染

local xiyuan_tui_maillist = {}
local _M = xiyuan_tui_maillist

_M._VERSION = "2.0.0"
_M._NAME = "XiYuan TUI MailList"

-- ============================================
-- 排序选项
-- ============================================

_M.SORT = {
    DATE_DESC = {field = "date", order = "desc", label = "最新优先"},
    DATE_ASC = {field = "date", order = "asc", label = "最旧优先"},
    SUBJECT_ASC = {field = "subject", order = "asc", label = "主题 A-Z"},
    SUBJECT_DESC = {field = "subject", order = "desc", label = "主题 Z-A"},
    FROM_ASC = {field = "from_name", order = "asc", label = "发件人 A-Z"},
    FROM_DESC = {field = "from_name", order = "desc", label = "发件人 Z-A"},
}

-- ============================================
-- ANSI 属性常量
-- ============================================

local ATTR = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    UNDERLINE = 4,
    REVERSE = 7,
}

-- ============================================
-- 邮件列表组件
-- ============================================

local MailList = {}
MailList.__index = MailList

--- 创建 MailList 实例
function _M.create(options)
    options = options or {}

    local self = setmetatable({}, MailList)

    -- 邮件数据
    self.messages = options.messages or {}
    self.selected_index = options.selected_index or 1

    -- 排序
    self.sort_option = options.sort_option or _M.SORT.DATE_DESC

    -- 显示选项
    self.show_avatar = options.show_avatar ~= false
    self.show_preview = options.show_preview ~= false
    self.preview_length = options.preview_length or 50
    self.show_subject = options.show_subject ~= false
    self.show_snippet = options.show_snippet ~= false

    -- TUI 样式
    self.style = {
        normal = ATTR.NORMAL,
        selected = ATTR.REVERSE,
        unread = ATTR.BOLD,
        starred = ATTR.BOLD,
        header = ATTR.UNDERLINE,
        muted = ATTR.DIM,
    }

    -- 列配置
    self.columns = options.columns or {
        {title = "S", width = 1, field = "status"},      -- 状态图标
        {title = "发件人", width = 20, field = "from_name"},
        {title = "主题", width = nil, field = "subject"},
        {title = "时间", width = 10, field = "time"},
    }

    -- 回调
    self.on_message_select = options.on_message_select
    self.on_message_activate = options.on_message_activate
    self.on_context_menu = options.on_context_menu

    -- 状态
    self.scroll_y = 0
    self.visible_count = 10
    self.content_width = 80
    self.content_height = 20

    return self
end

--- 获取状态图标
function MailList:_get_status_icon(item)
    local icon = " "
    if item.is_starred then
        icon = "*"  -- 星标
    elseif item.is_unread or item.unread then
        icon = "+"  -- 未读
    else
        icon = " "  -- 已读
    end
    return icon
end

--- 格式化日期时间
function MailList:_format_time(timestamp)
    if not timestamp then return "" end

    local now = os.time()
    local diff = now - timestamp

    if diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        return math.floor(diff / 60) .. "分钟前"
    elseif diff < 86400 then
        return math.floor(diff / 3600) .. "小时前"
    elseif diff < 604800 then
        return math.floor(diff / 86400) .. "天前"
    else
        -- 显示日期
        local dt = os.date("*t", timestamp)
        return string.format("%02d/%02d", dt.month, dt.day)
    end
end

--- 截断文本
function MailList:_truncate(text, max_len)
    if not text then return "" end
    text = tostring(text)
    if max_len and #text > max_len then
        return text:sub(1, max_len - 1) .. "…"
    end
    return text
end

--- 绘制项（返回字符串）
function MailList:_render_item(item, is_selected)
    if not item then return "" end

    local width = self.content_width or 80

    -- 状态图标
    local status = self:_get_status_icon(item)

    -- 发件人
    local from = self:_truncate(item.from_name or item.from or "未知发件人", 20)

    -- 时间
    local time = self:_format_time(item.date or item.timestamp)

    -- 主题
    local subject = self:_truncate(item.subject or "(无主题)", width - 35)

    -- 组装行
    local line1 = string.format(" %s %-20s %10s", status, from, time)
    local line2 = "    " .. subject

    -- 预览
    local snippet = ""
    if self.show_snippet and item.snippet then
        snippet = "\n    " .. self:_truncate(item.snippet, width - 6)
    end

    return line1 .. "\n" .. line2 .. snippet
end

--- 获取选中的邮件
function MailList:get_selected_message()
    if self.messages and self.selected_index then
        return self.messages[self.selected_index]
    end
    return nil
end

--- 设置邮件数据
function MailList:set_messages(messages)
    self.messages = messages or {}
    self.selected_index = 1
    self.scroll_y = 0
end

--- 排序邮件
function MailList:sort(sort_option)
    sort_option = sort_option or self.sort_option
    if not sort_option then return end

    local field = sort_option.field
    local order = sort_option.order

    table.sort(self.messages, function(a, b)
        local val_a = a[field]
        local val_b = b[field]

        if order == "desc" then
            val_a, val_b = val_b, val_a
        end

        if type(val_a) == "string" then
            return val_a < val_b
        elseif type(val_a) == "number" then
            return val_a < val_b
        else
            return false
        end
    end)

    self.sort_option = sort_option
end

--- 获取排序选项
function MailList:get_sort_options()
    local options = {}
    for key, opt in pairs(_M.SORT) do
        table.insert(options, {key = key, label = opt.label})
    end
    return options
end

--- 移动选择（带边界检查）
function MailList:move_selection(delta)
    local old_index = self.selected_index
    self.selected_index = math.max(1, math.min(#self.messages, self.selected_index + delta))
    return self.selected_index ~= old_index
end

--- 标记为已读
function MailList:mark_read(index)
    index = index or self.selected_index
    if self.messages[index] then
        self.messages[index].is_unread = false
        self.messages[index].unread = false
    end
end

--- 标记为未读
function MailList:mark_unread(index)
    index = index or self.selected_index
    if self.messages[index] then
        self.messages[index].is_unread = true
        self.messages[index].unread = true
    end
end

--- 切换星标
function MailList:toggle_star(index)
    index = index or self.selected_index
    if self.messages[index] then
        self.messages[index].is_starred = not self.messages[index].is_starred
    end
end

return _M
