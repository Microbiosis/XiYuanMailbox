---
--- 汐源邮箱桌面组件 - 工具提示和系统托盘
---

local xiyuan_desktop_tooltip = {}
local _M = xiyuan_desktop_tooltip

_M._VERSION = "2.0.0"

-- ============================================
-- 工具提示
-- ============================================

local Tooltip = {}
Tooltip.__index = Tooltip

function _M.create_tooltip(options)
    options = options or {}

    local self = setmetatable({}, Tooltip)

    -- 内容
    self.text = options.text or ""
    self.title = options.title or nil
    self.icon = options.icon or nil  -- "info", "warning", "error", "question"

    -- 延迟
    self.delay = options.delay or 500  -- 毫秒
    self.show_time = options.show_time or 0
    self.max_show_time = options.max_show_time or 10000  -- 最大显示时间

    -- 位置
    self.position = options.position or "top"  -- top, bottom, left, right
    self.offset_x = options.offset_x or 0
    self.offset_y = options.offset_y or 0

    -- 样式
    self.colors = {
        bg = 0x2D2D2D,
        border = 0x5C5C5C,
        title_fg = 0xFFFFFF,
        text_fg = 0xCCCCCC,
        shadow = 0x000000,
        icon_warning = 0xFFA500,
        icon_error = 0xFF6B6B,
        icon_info = 0x4DA6FF,
        icon_question = 0x90EE90,
    }

    -- 尺寸
    self.padding = {x = 8, y = 6}
    self.max_width = options.max_width or 300
    self.font_size = options.font_size or 12
    self.title_size = options.title_size or 13

    -- 状态
    self.visible = false
    self._x = 0
    self._y = 0
    self._start_time = 0

    -- 锚定目标
    self._target = nil
    self._target_rect = nil

    return self
end

function Tooltip:measure()
    -- 测量文本尺寸
    local text_width = 0
    local text_height = self.font_size + 4

    -- 简单计算，假设每个字符约 8 像素
    local max_line_width = self.max_width - self.padding.x * 2
    local line_count = math.ceil(#self.text * 8 / max_line_width)
    local width = math.min(#self.text * 8 + self.padding.x * 2, self.max_width)

    if self.title then
        text_height = text_height + self.title_size + 4
    end

    return width, text_height * line_count + self.padding.y * 2
end

function Tooltip:show(target, target_rect)
    self._target = target
    self._target_rect = target_rect
    self._start_time = os.time() * 1000
    self.visible = true
end

function Tooltip:hide()
    self.visible = false
    self._target = nil
end

function Tooltip:render()
    if not self.visible then return end

    -- 计算位置
    self:_calculate_position()

    -- 阴影
    self:_draw_rect(self._x + 2, self._y + 2, self._width, self._height, self.colors.shadow)

    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self._height, self.colors.bg)

    -- 边框
    self:_draw_rect_border(self._x, self._y, self._width, self._height, 1, self.colors.border)

    -- 内容
    local content_x = self._x + self.padding.x
    local content_y = self._y + self.padding.y

    -- 图标
    if self.icon then
        local icon_text
        local icon_color = self.colors.text_fg

        if self.icon == "warning" then
            icon_text = "⚠"
            icon_color = self.colors.icon_warning
        elseif self.icon == "error" then
            icon_text = "✕"
            icon_color = self.colors.icon_error
        elseif self.icon == "info" then
            icon_text = "ℹ"
            icon_color = self.colors.icon_info
        elseif self.icon == "question" then
            icon_text = "?"
            icon_color = self.colors.icon_question
        end

        if icon_text then
            self:_draw_text(icon_text, content_x, content_y, icon_color)
            content_x = content_x + 20
        end
    end

    -- 标题
    if self.title then
        self:_draw_text(self.title, content_x, content_y, self.colors.title_fg, self.title_size)
        content_y = content_y + self.title_size + 4
    end

    -- 文本（换行处理）
    self:_draw_wrapped_text(self.text, content_x, content_y, self._width - self.padding.x * 2, self.colors.text_fg)

    -- 检查超时
    local elapsed = os.time() * 1000 - self._start_time
    if self.max_show_time > 0 and elapsed > self.max_show_time then
        self:hide()
    end
end

function Tooltip:_calculate_position()
    local tw = self:_get_text_size(self.text)
    self._width = math.min(tw.width + self.padding.x * 2, self.max_width)
    self._height = tw.height + self.padding.y * 2

    if self.title then
        self._height = self._height + self.title_size + 4
    end

    -- 屏幕边界（假设在窗口内）
    local screen_width = 1920
    local screen_height = 1080

    if self.position == "top" then
        self._x = self._target_rect.x + (self._target_rect.width - self._width) / 2 + self.offset_x
        self._y = self._target_rect.y - self._height - 8 + self.offset_y
    elseif self.position == "bottom" then
        self._x = self._target_rect.x + (self._target_rect.width - self._width) / 2 + self.offset_x
        self._y = self._target_rect.y + self._target_rect.height + 8 + self.offset_y
    elseif self.position == "left" then
        self._x = self._target_rect.x - self._width - 8 + self.offset_x
        self._y = self._target_rect.y + (self._target_rect.height - self._height) / 2 + self.offset_y
    else -- right
        self._x = self._target_rect.x + self._target_rect.width + 8 + self.offset_x
        self._y = self._target_rect.y + (self._target_rect.height - self._height) / 2 + self.offset_y
    end

    -- 边界检查
    if self._x < 0 then self._x = 0 end
    if self._y < 0 then self._y = 0 end
    if self._x + self._width > screen_width then
        self._x = screen_width - self._width
    end
    if self._y + self._height > screen_height then
        self._y = screen_height - self._height
    end
end

function Tooltip:_get_text_size(text)
    local max_line_width = self.max_width - self.padding.x * 2
    local char_width = 8
    local lines = {}
    local current_line = ""

    for i = 1, #text do
        local char = text:sub(i, i)
        if #current_line * char_width + char_width > max_line_width then
            table.insert(lines, current_line)
            current_line = char
        else
            current_line = current_line .. char
        end
    end
    if #current_line > 0 then
        table.insert(lines, current_line)
    end

    return {
        width = math.min(#text * char_width, max_line_width),
        height = #lines * (self.font_size + 4)
    }
end

function Tooltip:_draw_wrapped_text(text, x, y, max_width, color)
    local char_width = 8
    local line_height = self.font_size + 4
    local current_line = ""
    local current_y = y

    for i = 1, #text do
        local char = text:sub(i, i)
        if #current_line * char_width + char_width > max_width then
            self:_draw_text(current_line, x, current_y, color)
            current_y = current_y + line_height
            current_line = char
        else
            current_line = current_line .. char
        end
    end

    if #current_line > 0 then
        self:_draw_text(current_line, x, current_y, color)
    end
end

-- ============================================
-- 绘制工具
-- ============================================

function Tooltip:_draw_rect(x, y, w, h, color)
end

function Tooltip:_draw_rect_border(x, y, w, h, bw, color)
end

function Tooltip:_draw_text(text, x, y, color, size)
end

-- ============================================
-- 系统托盘
-- ============================================

local TrayIcon = {}
TrayIcon.__index = TrayIcon

function _M.create_tray_icon(options)
    local self = setmetatable({}, TrayIcon)

    -- 图标
    self.icon = options.icon or nil  -- 图标路径或图标数据
    self.icon_hover = options.icon_hover or self.icon
    self.icon_active = options.icon_active or self.icon

    -- 提示
    self.tooltip = options.tooltip or "汐源邮箱"

    -- 状态
    self._hovered = false
    self._active = false
    self._has_badge = false
    self._badge_count = 0

    -- 菜单
    self.menu = nil

    -- 回调
    self.on_click = options.on_click
    self.on_double_click = options.on_double_click
    self.on_right_click = options.on_right_click
    self.on_middle_click = options.on_middle_click

    -- 尺寸
    self.size = options.size or 24
    self.padding = options.padding or 4

    return self
end

function TrayIcon:get_tooltip()
    local tooltip = self.tooltip
    if self._badge_count > 0 then
        tooltip = tooltip .. " (" .. self._badge_count .. ")"
    end
    return tooltip
end

function TrayIcon:set_tooltip(tooltip)
    self.tooltip = tooltip
end

function TrayIcon:set_badge(count)
    self._badge_count = count
    self._has_badge = count > 0
end

function TrayIcon:set_icon(icon)
    self.icon = icon
    if not self._hovered and not self._active then
        -- 更新实际显示的图标
    end
end

function TrayIcon:set_menu(menu)
    self.menu = menu
end

function TrayIcon:popup_menu()
    if self.menu then
        self.menu:show(self)
    end
end

-- 托盘菜单项
local TrayMenuItem = {}
TrayMenuItem.__index = TrayMenuItem

function _M.create_menu_item(options)
    options = options or {}

    local self = setmetatable({}, TrayMenuItem)

    self.text = options.text or ""
    self.icon = options.icon or nil
    self.separator = options.separator or false
    self.enabled = options.enabled ~= false
    self.checked = options.checked or false
    self.radio = options.radio or false  -- 单选组
    self.group = options.group or nil

    self.on_click = options.on_click

    return self
end

function TrayMenuItem:click()
    if not self.enabled then return end

    if self.on_click then
        self.on_click(self)
    end

    if self.menu and self.menu.on_item_click then
        self.menu:on_item_click(self)
    end
end

function TrayMenuItem:set_enabled(enabled)
    self.enabled = enabled
end

function TrayMenuItem:set_checked(checked)
    self.checked = checked
end

-- 托盘菜单
local TrayMenu = {}
TrayMenu.__index = TrayMenu

function _M.create_tray_menu()
    local self = setmetatable({}, TrayMenu)

    self.items = {}
    self._hovered_index = 0

    return self
end

function TrayMenu:add_item(item)
    if type(item) == "string" then
        if item == "-" then
            item = _M.create_menu_item({separator = true})
        else
            item = _M.create_menu_item({text = item})
        end
    end

    table.insert(self.items, item)
    item.menu = self
    return item
end

function TrayMenu:add_separator()
    return self:add_item(_M.create_menu_item({separator = true}))
end

function TrayMenu:clear()
    self.items = {}
end

function TrayMenu:get_item(index)
    return self.items[index]
end

function TrayMenu:get_item_count()
    return #self.items
end

function TrayMenu:show(tray_icon)
    -- 实际显示由平台层处理
end

function TrayMenu:hide()
    self._hovered_index = 0
end

function TrayMenu:on_item_click(item)
    -- 菜单项点击后隐藏
    self:hide()
end

function TrayMenu:handle_mouse_move(y)
    local item_height = 24
    local index = math.floor(y / item_height) + 1

    if index >= 1 and index <= #self.items then
        local item = self.items[index]
        if item.enabled and not item.separator then
            self._hovered_index = index
        end
    end
end

function TrayMenu:handle_mouse_press(y)
    local item_height = 24
    local index = math.floor(y / item_height) + 1

    if index >= 1 and index <= #self.items then
        local item = self.items[index]
        if item.enabled and not item.separator then
            item:click()
            return true
        end
    end

    return false
end

return _M
