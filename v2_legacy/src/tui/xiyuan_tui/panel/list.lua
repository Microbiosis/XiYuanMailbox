---
--- 汐源邮箱 TUI - 邮件列表面板
---

local xiyuan_tui_list_panel = {}
local _M = xiyuan_tui_list_panel

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_panel = require("tui.xiyuan_tui.panel.panel")
local xiyuan_tui_style = require("tui.xiyuan_tui.style")

-- ============================================
-- 排序选项
-- ============================================

_M.SORT_OPTIONS = {
    DATE_DESC = {field = "date", order = "desc", label = "最新优先"},
    DATE_ASC = {field = "date", order = "asc", label = "最旧优先"},
    SUBJECT_ASC = {field = "subject", order = "asc", label = "主题 A-Z"},
    SUBJECT_DESC = {field = "subject", order = "desc", label = "主题 Z-A"},
    FROM_ASC = {field = "from", order = "asc", label = "发件人 A-Z"},
    FROM_DESC = {field = "from", order = "desc", label = "发件人 Z-A"},
    SIZE_DESC = {field = "size", order = "desc", label = "最大优先"},
    SIZE_ASC = {field = "size", order = "asc", label = "最小优先"},
}

-- ============================================
-- 邮件列表面板
-- ============================================

local ListPanel = {}
ListPanel.__index = ListPanel
setmetatable(ListPanel, {__index = xiyuan_tui_panel.create()})

function _M.create(options)
    options = options or {}
    options.type = xiyuan_tui_panel.PANEL_TYPES.LIST
    options.title = options.title or "邮件列表"

    local self = xiyuan_tui_panel.create(options)

    -- 邮件数据
    self.messages = options.messages or {}
    self.selected_index = options.selected_index or 1

    -- 分页
    self.page_size = options.page_size or 20
    self.current_page = 1
    self.total_pages = 1

    -- 排序
    self.sort_option = options.sort_option or _M.SORT_OPTIONS.DATE_DESC

    -- 可见性
    self.scroll_y = 0
    self.visible_count = 0

    -- 工具栏
    self.toolbar_height = 1
    self._show_toolbar = options.show_toolbar ~= false

    -- 快捷操作
    self.actions = {
        refresh = {key = "r", label = "刷新"},
        compose = {key = "c", label = "写邮件"},
        search = {key = "/", label = "搜索"},
        delete = {key = "d", label = "删除"},
        mark_read = {key = "m", label = "已读"},
    }

    -- 回调
    self.on_message_select = options.on_message_select
    self.on_message_activate = options.on_message_activate
    self.on_refresh = options.on_refresh
    self.on_compose = options.on_compose

    return self
end

-- ============================================
-- 内容渲染
-- ============================================

function ListPanel:_draw_content()
    -- 工具栏
    if self._show_toolbar then
        self:_draw_toolbar()
    end

    -- 邮件列表
    self:_draw_messages()
end

function ListPanel:_draw_toolbar()
    local y = self.y + 1

    -- 工具栏背景
    self:_draw_box(self.x, y, self.width, self.toolbar_height, xiyuan_tui_style.Attribute.DIM)

    -- 排序信息
    local sort_text = string.format("排序: %s", self.sort_option.label)
    self:_draw_text(sort_text, self.x + 1, y, 20)

    -- 分页信息
    local page_text = string.format("第 %d/%d 页", self.current_page, self.total_pages)
    self:_draw_text(page_text, self.x + self.width - #page_text - 1, y, #page_text)
end

function ListPanel:_draw_messages()
    local start_y = self.y + 1 + (self._show_toolbar and self.toolbar_height or 0)
    local max_y = self.y + self.height - 2
    local content_height = max_y - start_y + 1

    self.visible_count = math.min(content_height, #self.messages)

    -- 计算可视范围
    local start_index = self.scroll_y + 1
    local end_index = math.min(start_index + self.visible_count - 1, #self.messages)

    for i = start_index, end_index do
        local msg = self.messages[i]
        local row = start_y + (i - start_index)
        self:_draw_message_row(msg, i, row)
    end

    -- 空状态
    if #self.messages == 0 then
        local empty_text = "暂无邮件"
        self:_draw_text(empty_text, self.x + math.floor((self.width - #empty_text) / 2), start_y + math.floor(content_height / 2), #empty_text)
    end
end

function ListPanel:_draw_message_row(msg, index, y)
    local is_selected = (index == self.selected_index)
    local is_unread = msg.unread or false
    local is_flagged = msg.flagged or false
    local has_attachment = msg.has_attachment or false

    -- 选中效果
    if is_selected and self._focused then
        self:_draw_box(self.x + 1, y, self.width - 2, 1, xiyuan_tui_style.Attribute.REVERSE)
    end

    -- 左边缘标记
    local edge = " "
    if is_unread then
        edge = "●"  -- 未读标记
    elseif is_flagged then
        edge = "★"  -- 旗标标记
    end
    self:_draw_text(edge, self.x + 1, y, 1)

    -- 发件人/主题
    local sender = msg.from_name or msg.from or "未知发件人"
    if #sender > 20 then
        sender = sender:sub(1, 18) .. ".."
    end
    self:_draw_text(sender, self.x + 3, y, 22)

    -- 主题
    local subject = msg.subject or "(无主题)"
    if #subject > 30 then
        subject = subject:sub(1, 28) .. ".."
    end
    self:_draw_text(subject, self.x + 26, y, 35)

    -- 附件标记
    if has_attachment then
        self:_draw_text("📎", self.x + self.width - 12, y, 2)
    end

    -- 时间
    local time_text = self:_format_time(msg.date)
    self:_draw_text(time_text, self.x + self.width - #time_text - 1, y, #time_text)

    -- 重要标记
    if msg.important then
        self:_draw_text("!", self.x + 2, y, 1)
    end
end

function ListPanel:_format_time(timestamp)
    if not timestamp then
        return ""
    end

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
        local days = {"日", "一", "二", "三", "四", "五", "六"}
        local t = os.date("*t", timestamp)
        return string.format("周%s", days[t.wday])
    else
        -- 更早
        return os.date("%m-%d", timestamp)
    end
end

-- ============================================
-- 输入处理
-- ============================================

function ListPanel:_on_input(ch, key)
    if key == "up" or key == "k" then
        if self.selected_index > 1 then
            self.selected_index = self.selected_index - 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "down" or key == "j" then
        if self.selected_index < #self.messages then
            self.selected_index = self.selected_index + 1
            self:_ensure_visible()
            self:_trigger_select()
        end
        return true
    elseif key == "pageup" then
        self:_page_up()
        return true
    elseif key == "pagedown" then
        self:_page_down()
        return true
    elseif key == "home" then
        self.selected_index = 1
        self.scroll_y = 0
        self:_trigger_select()
        return true
    elseif key == "end" then
        self.selected_index = #self.messages
        self.scroll_y = math.max(0, #self.messages - self.visible_count)
        self:_trigger_select()
        return true
    elseif key == "enter" then
        self:_trigger_activate()
        return true
    elseif key == " " then
        self:_trigger_select()
        return true
    elseif key == "r" and self.on_refresh then
        self.on_refresh()
        return true
    elseif key == "c" and self.on_compose then
        self.on_compose()
        return true
    elseif key == "/" then
        -- 聚焦搜索
        return true
    end

    return false
end

function ListPanel:_ensure_visible()
    if self.selected_index <= self.scroll_y then
        self.scroll_y = math.max(0, self.selected_index - 1)
    elseif self.selected_index > self.scroll_y + self.visible_count then
        self.scroll_y = self.selected_index - self.visible_count
    end
end

function ListPanel:_page_up()
    self.scroll_y = math.max(0, self.scroll_y - self.visible_count)
    self.selected_index = math.max(1, self.selected_index - self.visible_count)
    self:_trigger_select()
end

function ListPanel:_page_down()
    self.scroll_y = math.min(#self.messages - self.visible_count, self.scroll_y + self.visible_count)
    self.selected_index = math.min(#self.messages, self.selected_index + self.visible_count)
    self:_trigger_select()
end

function ListPanel:_trigger_select()
    local msg = self.messages[self.selected_index]
    if msg and self.on_message_select then
        self.on_message_select(msg, self.selected_index)
    end
    self._event.emit("message:select", {message = msg, panel = self})
end

function ListPanel:_trigger_activate()
    local msg = self.messages[self.selected_index]
    if msg and self.on_message_activate then
        self.on_message_activate(msg, self.selected_index)
    end
    self._event.emit("message:activate", {message = msg, panel = self})
end

-- ============================================
-- 方法
-- ============================================

function ListPanel:set_messages(messages)
    self.messages = messages or {}
    self.selected_index = math.min(self.selected_index, #self.messages)
    self.scroll_y = 0
    self:_update_pagination()
end

function ListPanel:get_selected_message()
    return self.messages[self.selected_index]
end

function ListPanel:get_selected_index()
    return self.selected_index
end

function ListPanel:select_message(index)
    if index >= 1 and index <= #self.messages then
        self.selected_index = index
        self:_ensure_visible()
        self:_trigger_select()
        return true
    end
    return false
end

function ListPanel:sort_by(option)
    if _M.SORT_OPTIONS[option] then
        self.sort_option = _M.SORT_OPTIONS[option]
        self:_do_sort()
    end
end

function ListPanel:_do_sort()
    local field = self.sort_option.field
    local order = self.sort_option.order

    table.sort(self.messages, function(a, b)
        local va = type(a[field]) == "string" and a[field]:lower() or a[field] or 0
        local vb = type(b[field]) == "string" and b[field]:lower() or b[field] or 0

        if order == "asc" then
            return va < vb
        else
            return va > vb
        end
    end)
end

function ListPanel:_update_pagination()
    self.total_pages = math.max(1, math.ceil(#self.messages / self.page_size))
    self.current_page = math.min(self.current_page, self.total_pages)
end

function ListPanel:set_page(page)
    self.current_page = math.max(1, math.min(page, self.total_pages))
    self.scroll_y = (self.current_page - 1) * self.page_size
    self.selected_index = math.min(self.selected_index, #self.messages)
end

function ListPanel:next_page()
    self:set_page(self.current_page + 1)
end

function ListPanel:prev_page()
    self:set_page(self.current_page - 1)
end

return _M
