---
--- 汐源邮箱桌面组件 - 下拉框
---

local xiyuan_desktop_combobox = {}
local _M = xiyuan_desktop_combobox

_M._VERSION = "2.0.0"

-- ============================================
-- 下拉框
-- ============================================

local ComboBox = {}
ComboBox.__index = ComboBox

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, ComboBox)

    -- 选项
    self.items = options.items or {}
    self.selected_index = options.selected_index or 0
    self.editable = options.editable or false

    -- 输入
    self.text = options.text or ""
    self.placeholder = options.placeholder or "请选择..."

    -- 下拉列表
    self.dropdown_open = false
    self.dropdown_height = options.dropdown_height or 200
    self.max_visible_items = options.max_visible_items or 8

    -- 尺寸
    self.button_width = 24
    self.padding = {x = 8, y = 4}
    self.min_width = options.min_width or 150
    self.min_height = options.min_height or 28

    -- 滚动
    self.scroll_y = 0

    -- 样式
    self.colors = {
        bg = 0x1E1E1E,
        fg = 0xFFFFFF,
        placeholder = 0x808080,
        border = 0x3D3D3D,
        focus_border = 0x194D7E,
        dropdown_bg = 0x2D2D2D,
        dropdown_hover_bg = 0x3D3D3D,
        dropdown_selected_bg = 0x194D7E,
        button_bg = 0x2D2D2D,
    }

    -- 回调
    self.on_select = options.on_select
    self.on_change = options.on_change

    -- 父类属性
    self.focusable = true
    self.enabled = options.enabled ~= false

    return self
end

function ComboBox:add_item(item)
    -- item: string 或 {text, value, icon?}
    if type(item) == "string" then
        item = {text = item, value = item}
    end
    table.insert(self.items, item)

    if self.selected_index == 0 and #self.items == 1 then
        self.selected_index = 1
        self.text = item.text
    end
end

function ComboBox:add_items(items)
    for _, item in ipairs(items) do
        self:add_item(item)
    end
end

function ComboBox:clear()
    self.items = {}
    self.selected_index = 0
    self.text = ""
end

function ComboBox:measure()
    return math.max(self.min_width, 150), self.min_height
end

function ComboBox:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    self._button_x = x + width - self.button_width
    self._button_y = y
    self._button_width = self.button_width
    self._button_height = height

    self._input_x = x
    self._input_y = y
    self._input_width = width - self.button_width
    self._input_height = height
end

function ComboBox:_render_content()
    -- 输入区域背景
    self:_draw_rect(self._input_x, self._input_y, self._input_width, self._input_height, self.colors.bg)

    -- 边框
    local border_color = self._focused and self.colors.focus_border or self.colors.border
    self:_draw_rect_border(self._input_x, self._input_y, self._input_width, self._input_height, 1, border_color)

    -- 文本
    local text_x = self._input_x + self.padding.x
    local text_y = self._input_y + (self._input_height - 14) / 2
    local display_text = self.selected_index > 0 and (self.items[self.selected_index].text or "") or self.text

    if display_text == "" then
        display_text = self.placeholder
        self:_draw_text(display_text, text_x, text_y, self.colors.placeholder)
    else
        self:_draw_text(display_text, text_x, text_y, self.colors.fg)
    end

    -- 按钮区域
    self:_draw_rect(self._button_x, self._button_y, self._button_width, self._button_height, self.colors.button_bg)
    self:_draw_text("▼", self._button_x + 4, self._button_y + (self._button_height - 14) / 2, self.colors.fg)

    -- 按钮边框
    self:_draw_rect(self._button_x, self._button_y, 1, self._button_height, border_color)

    -- 下拉列表
    if self.dropdown_open then
        self:_render_dropdown()
    end
end

function ComboBox:_render_dropdown()
    local dropdown_x = self._x
    local dropdown_y = self._y + self._height + 1
    local dropdown_width = self._width

    -- 计算下拉高度
    local visible_count = math.min(#self.items, self.max_visible_items)
    local item_height = 28
    local dropdown_height = visible_count * item_height + 2

    -- 限制最大高度
    if dropdown_height > self.dropdown_height then
        dropdown_height = self.dropdown_height
        visible_count = math.floor((dropdown_height - 2) / item_height)
    end

    -- 绘制背景
    self:_draw_rect(dropdown_x, dropdown_y, dropdown_width, dropdown_height, self.colors.dropdown_bg)
    self:_draw_rect_border(dropdown_x, dropdown_y, dropdown_width, dropdown_height, 1, self.colors.border)

    -- 绘制选项
    local start_index = self.scroll_y + 1
    local end_index = math.min(start_index + visible_count - 1, #self.items)

    for i = start_index, end_index do
        local item = self.items[i]
        local item_y = dropdown_y + 1 + (i - start_index) * item_height

        -- 背景
        local bg = self.colors.dropdown_bg
        if i == self.selected_index then
            bg = self.colors.dropdown_selected_bg
        elseif i == self._hovered_index then
            bg = self.colors.dropdown_hover_bg
        end

        self:_draw_rect(dropdown_x + 1, item_y, dropdown_width - 2, item_height - 1, bg)

        -- 文本
        local text_x = dropdown_x + self.padding.x
        if item.icon then
            self:_draw_text(item.icon, text_x, item_y + (item_height - 14) / 2, self.colors.fg)
            text_x = text_x + 20
        end

        self:_draw_text(item.text or "", text_x, item_y + (item_height - 14) / 2, self.colors.fg)

        -- 选中标记
        if i == self.selected_index then
            self:_draw_text("✓", dropdown_x + dropdown_width - 20, item_y + (item_height - 14) / 2, self.colors.fg)
        end
    end

    -- 滚动条
    if #self.items > visible_count then
        local scrollbar_width = 8
        local scrollbar_x = dropdown_x + dropdown_width - scrollbar_width

        -- 轨道
        self:_draw_rect(scrollbar_x, dropdown_y + 1, scrollbar_width, dropdown_height - 2, 0x1A1A1A)

        -- 滑块
        local slider_height = math.max(20, dropdown_height * visible_count / #self.items)
        local slider_y = dropdown_y + 1 + (self.scroll_y / (#self.items - visible_count)) * (dropdown_height - slider_height - 2)
        self:_draw_rect(scrollbar_x + 1, slider_y, scrollbar_width - 2, slider_height, 0x4D4D4D)
    end
end

-- ============================================
-- 输入处理
-- ============================================

function ComboBox:_on_mouse_press(event)
    -- 检查下拉按钮
    if event.x >= self._button_x and event.x < self._button_x + self._button_width then
        self:toggle_dropdown()
        return true
    end

    -- 检查下拉列表
    if self.dropdown_open then
        local dropdown_x = self._x
        local dropdown_y = self._y + self._height + 1
        local dropdown_width = self._width
        local dropdown_height = math.min(#self.items, self.max_visible_items) * 28 + 2

        if event.x >= dropdown_x and event.x < dropdown_x + dropdown_width
           and event.y >= dropdown_y and event.y < dropdown_y + dropdown_height then
            local item_index = math.floor((event.y - dropdown_y - 1) / 28) + self.scroll_y + 1
            if item_index >= 1 and item_index <= #self.items then
                self:select_index(item_index)
            end
            return true
        else
            self.dropdown_open = false
            return true
        end
    end

    return false
end

function ComboBox:_on_mouse_hover(event)
    if self.dropdown_open then
        local dropdown_x = self._x
        local dropdown_y = self._y + self._height + 1
        local item_height = 28

        if event.x >= dropdown_x and event.x < dropdown_x + self._width
           and event.y >= dropdown_y then

            local item_index = math.floor((event.y - dropdown_y - 1) / item_height) + self.scroll_y + 1
            if item_index >= 1 and item_index <= #self.items then
                self._hovered_index = item_index
            end
        end
    end
end

function ComboBox:_on_key_press(event)
    if event.key == "down" then
        if not self.dropdown_open then
            self:toggle_dropdown()
        else
            -- 下一个选项
            local new_index = math.min(self.selected_index + 1, #self.items)
            if new_index ~= self.selected_index then
                self:select_index(new_index)
            end
        end
        return true
    elseif event.key == "up" then
        if self.dropdown_open and self.selected_index > 1 then
            self:select_index(self.selected_index - 1)
        end
        return true
    elseif event.key == "enter" or event.key == " " then
        if self.dropdown_open then
            self.dropdown_open = false
        else
            self:toggle_dropdown()
        end
        return true
    elseif event.key == "escape" then
        self.dropdown_open = false
        return true
    elseif event.key == "home" and self.dropdown_open then
        self:select_index(1)
        return true
    elseif event.key == "end" and self.dropdown_open then
        self:select_index(#self.items)
        return true
    end

    return false
end

-- ============================================
-- 方法
-- ============================================

function ComboBox:toggle_dropdown()
    self.dropdown_open = not self.dropdown_open
    if self.dropdown_open then
        -- 确保选中项可见
        self:_ensure_selected_visible()
    end
end

function ComboBox:select_index(index)
    if index >= 1 and index <= #self.items then
        self.selected_index = index
        self.text = self.items[index].text or ""

        if self.on_select then
            self.on_select(self, index, self.items[index])
        end

        if self.on_change then
            self.on_change(self, self.text, self.items[index].value)
        end

        self.dropdown_open = false
    end
end

function ComboBox:get_selected_item()
    if self.selected_index > 0 then
        return self.items[self.selected_index]
    end
    return nil
end

function ComboBox:get_selected_index()
    return self.selected_index
end

function ComboBox:set_selected_index(index)
    self:select_index(index)
end

function ComboBox:get_value()
    local item = self:get_selected_item()
    return item and item.value or nil
end

function ComboBox:set_value(value)
    for i, item in ipairs(self.items) do
        if item.value == value then
            self:select_index(i)
            return true
        end
    end
    return false
end

function ComboBox:_ensure_selected_visible()
    if self.selected_index == 0 then return end

    local visible_count = math.min(#self.items, self.max_visible_items)

    if self.selected_index <= self.scroll_y then
        self.scroll_y = self.selected_index - 1
    elseif self.selected_index > self.scroll_y + visible_count then
        self.scroll_y = self.selected_index - visible_count
    end
end

-- ============================================
-- 绘制工具
-- ============================================

function ComboBox:_draw_rect(x, y, w, h, color)
end

function ComboBox:_draw_rect_border(x, y, w, h, bw, color)
end

function ComboBox:_draw_text(text, x, y, color)
end

return _M
