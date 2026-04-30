--[[
  xiyuan_widget/maillist.lua - GUI 邮件列表面件

  提供 ProtonMail 风格的邮件列表 UI 组件

  功能：
  - 邮件列表展示（发件人、主题、预览、时间）
  - 未读/已读/星标状态显示
  - 多选支持
  - 按日期/发件人/主题排序
  - 键盘导航
  - 事件回调

  Author: XiYuan Mail Team
  Version: 2.0.0
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local List = require("src.ui.xiyuan_widget.list")

local MailList = setmetatable({}, { __index = Widget })
MailList.__index = MailList

-- 排序选项
MailList.SORT = {
    DATE_DESC = {field = "date", order = "desc", label = "最新优先"},
    DATE_ASC = {field = "date", order = "asc", label = "最旧优先"},
    SUBJECT_ASC = {field = "subject", order = "asc", label = "主题 A-Z"},
    SUBJECT_DESC = {field = "subject", order = "desc", label = "主题 Z-A"},
    FROM_ASC = {field = "from_name", order = "asc", label = "发件人 A-Z"},
    FROM_DESC = {field = "from_name", order = "desc", label = "发件人 Z-A"},
}

-- 创建 MailList 实例
function MailList.new(options)
    local self = setmetatable(Widget.new(options), MailList)

    options = options or {}

    -- 邮件数据
    self.messages = options.messages or {}
    self.selected_index = 1

    -- 排序
    self.sort_option = options.sort_option or MailList.SORT.DATE_DESC

    -- 列表配置
    self.columns = options.columns or {
        {title = "", width = 40, field = "icon"},
        {title = "发件人", width = 150, field = "from_name"},
        {title = "主题", width = nil, flex = 1, field = "subject"},
        {title = "", width = 80, field = "time"},
    }

    -- 显示选项
    self.show_avatar = options.show_avatar ~= false
    self.show_preview = options.show_preview ~= false
    self.preview_length = options.preview_length or 50

    -- 颜色配置
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        unread_background = options.unread_background or "#e8f0fe",
        unread_foreground = options.unread_foreground or "#1a73e8",
        selected_background = options.selected_background or "#1a73e8",
        selected_foreground = options.selected_foreground or "#ffffff",
        hover_background = options.hover_background or "#f1f3f4",
        starred_color = options.starred_color or "#f9ab00",
        attachment_color = options.attachment_color or "#5f6368",
        time_color = options.time_color or "#5f6368",
        border = options.border_color or "#dadce0",
    }

    -- 回调
    self.on_message_select = options.on_message_select
    self.on_message_activate = options.on_message_activate  -- 双击/回车
    self.on_context_menu = options.on_context_menu

    -- 可聚焦
    self.focusable = true
    self._focused = false

    -- 注册事件
    if self.on_message_select then
        self:on("message_select", self.on_message_select)
    end

    if self.on_message_activate then
        self:on("message_activate", self.on_message_activate)
    end

    return self
end

-- 获取邮件项的显示文本
function MailList:_get_item_text(item, column)
    if column.field == "icon" then
        return self:_get_status_icon(item)
    elseif column.field == "from_name" then
        return item.from_name or item.from or "未知发件人"
    elseif column.field == "subject" then
        local text = item.subject or "(无主题)"
        if self.show_preview and item.snippet then
            text = text .. " - " .. item.snippet:sub(1, self.preview_length)
        end
        return text
    elseif column.field == "time" then
        return self:_format_time(item.date)
    end
    return ""
end

-- 获取状态图标
function MailList:_get_status_icon(item)
    local icons = {}
    if item.unread then
        table.insert(icons, "●")  -- 未读
    end
    if item.starred then
        table.insert(icons, "★")
    end
    if item.has_attachment then
        table.insert(icons, "📎")
    end
    return table.concat(icons, " ")
end

-- 格式化时间
function MailList:_format_time(timestamp)
    if not timestamp then return "" end

    local now = os.time()
    local diff = now - timestamp

    if diff < 60 then
        return "刚刚"
    elseif diff < 3600 then
        return string.format("%d分钟前", math.floor(diff / 60))
    elseif diff < 86400 then
        return string.format("%d小时前", math.floor(diff / 3600))
    elseif diff < 604800 then
        -- 本周
        local days = {"周日", "周一", "周二", "周三", "周四", "周五", "周六"}
        local t = os.date("*t", timestamp)
        return days[t.wday]
    else
        return os.date("%m-%d", timestamp)
    end
end

-- 获取选中邮件
function MailList:get_selected_message()
    if self.selected_index > 0 and self.selected_index <= #self.messages then
        return self.messages[self.selected_index]
    end
    return nil
end

-- 获取选中索引
function MailList:get_selected_index()
    return self.selected_index
end

-- 设置选中索引
function MailList:set_selected_index(index)
    if index >= 1 and index <= #self.messages then
        self.selected_index = index
        local message = self.messages[index]
        self:emit("message_select", message, index)
        self:invalidate()
    end
end

-- 获取选中的邮件 ID
function MailList:get_selected_ids()
    local ids = {}
    for i, msg in ipairs(self.messages) do
        if msg.selected then
            table.insert(ids, msg.id)
        end
    end
    return ids
end

-- 切换邮件选中状态
function MailList:toggle_select(index)
    if index >= 1 and index <= #self.messages then
        self.messages[index].selected = not self.messages[index].selected
        self:invalidate()
    end
end

-- 全选
function MailList:select_all()
    for _, msg in ipairs(self.messages) do
        msg.selected = true
    end
    self:invalidate()
end

-- 取消全选
function MailList:deselect_all()
    for _, msg in ipairs(self.messages) do
        msg.selected = false
    end
    self:invalidate()
end

-- 获取选中的邮件
function MailList:get_selected_messages()
    local selected = {}
    for _, msg in ipairs(self.messages) do
        if msg.selected then
            table.insert(selected, msg)
        end
    end
    return selected
end

-- 排序邮件
function MailList:apply_sort()
    local sort_opt = self.sort_option
    table.sort(self.messages, function(a, b)
        local a_val = a[sort_opt.field] or ""
        local b_val = b[sort_opt.field] or ""

        if sort_opt.order == "asc" then
            return a_val < b_val
        else
            return a_val > b_val
        end
    end)
    self:invalidate()
end

-- 设置排序选项
function MailList:set_sort_option(option)
    self.sort_option = option
    self:apply_sort()
end

-- 设置邮件列表
function MailList:set_messages(messages)
    self.messages = messages or {}
    self.selected_index = 1
    self:apply_sort()
end

-- 添加邮件
function MailList:add_message(message)
    table.insert(self.messages, message)
    self:apply_sort()
end

-- 移除邮件
function MailList:remove_message(message_id)
    for i, msg in ipairs(self.messages) do
        if msg.id == message_id then
            table.remove(self.messages, i)
            if self.selected_index > #self.messages then
                self.selected_index = math.max(1, #self.messages)
            end
            self:invalidate()
            return true
        end
    end
    return false
end

-- 获取邮件数量
function MailList:get_count()
    return #self.messages
end

-- 获取未读数量
function MailList:get_unread_count()
    local count = 0
    for _, msg in ipairs(self.messages) do
        if msg.unread then
            count = count + 1
        end
    end
    return count
end

-- 标记为已读
function MailList:mark_as_read(message_id)
    for _, msg in ipairs(self.messages) do
        if msg.id == message_id then
            msg.unread = false
            self:invalidate()
            return true
        end
    end
    return false
end

-- 标记为未读
function MailList:mark_as_unread(message_id)
    for _, msg in ipairs(self.messages) do
        if msg.id == message_id then
            msg.unread = true
            self:invalidate()
            return true
        end
    end
    return false
end

-- 切换星标
function MailList:toggle_star(message_id)
    for _, msg in ipairs(self.messages) do
        if msg.id == message_id then
            msg.starred = not msg.starred
            self:invalidate()
            return msg.starred
        end
    end
    return false
end

-- 键盘事件处理
function MailList:handle_key(key)
    if not self._focused then return false end

    if key == "up" or key == "k" then
        -- 上移
        if self.selected_index > 1 then
            self:set_selected_index(self.selected_index - 1)
        end
        return true
    elseif key == "down" or key == "j" then
        -- 下移
        if self.selected_index < #self.messages then
            self:set_selected_index(self.selected_index + 1)
        end
        return true
    elseif key == "home" then
        -- 首页
        self:set_selected_index(1)
        return true
    elseif key == "end" then
        -- 末页
        self:set_selected_index(#self.messages)
        return true
    elseif key == "pageup" then
        -- 上翻页
        local page_size = math.floor(self.height / 40)  -- 假设每行 40px
        self:set_selected_index(math.max(1, self.selected_index - page_size))
        return true
    elseif key == "pagedown" then
        -- 下翻页
        local page_size = math.floor(self.height / 40)
        self:set_selected_index(math.min(#self.messages, self.selected_index + page_size))
        return true
    elseif key == "space" then
        -- 空格选择
        self:toggle_select(self.selected_index)
        return true
    elseif key == "enter" then
        -- 回车打开
        local message = self:get_selected_message()
        if message then
            self:emit("message_activate", message, self.selected_index)
        end
        return true
    elseif key == "a" then
        -- 全选 (Ctrl+A)
        self:select_all()
        return true
    end

    return false
end

-- 获取首选尺寸
function MailList:get_preferred_size()
    local row_height = 40
    local header_height = 30
    return {
        width = 600,
        height = math.max(200, math.min(#self.messages * row_height + header_height, 600))
    }
end

-- 导出
return MailList
