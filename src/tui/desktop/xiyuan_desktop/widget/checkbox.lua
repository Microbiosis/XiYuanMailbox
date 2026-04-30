---
--- 汐源邮箱桌面组件 - 复选框
---

local xiyuan_desktop_checkbox = {}
local _M = xiyuan_desktop_checkbox

_M._VERSION = "2.0.0"

-- ============================================
-- 复选框
-- ============================================

local CheckBox = {}
CheckBox.__index = CheckBox

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, CheckBox)

    -- 状态
    self.checked = options.checked or false
    self.indeterminate = options.indeterminate or false

    -- 内容
    self.text = options.text or ""
    self.description = options.description or nil  -- 描述文本

    -- 尺寸
    self.box_size = options.box_size or 18
    self.spacing = options.spacing or 8
    self.padding = options.padding or 4

    -- 样式
    self.colors = options.colors or {
        box_bg = 0x1E1E1E,
        box_border = 0x5C5C5C,
        box_hover_border = 0x7C7C7C,
        check_color = 0x194D7E,
        text_fg = 0xFFFFFF,
        text_hover_fg = 0xFFFFFF,
        desc_fg = 0x808080,
        disabled_fg = 0x666666,
    }

    -- 三态
    self.tristate = options.tristate or false

    -- 回调
    self.on_change = options.on_change

    -- 父类属性
    self.focusable = true
    self.enabled = options.enabled ~= false

    return self
end

function CheckBox:measure()
    local text_width = #self.text * 8
    local desc_width = self.description and #self.description * 7 or 0

    local width = self.box_size + self.spacing + math.max(text_width, desc_width) + self.padding * 2
    local height = self.box_size

    if self.description then
        height = height + 14 + 2
    end

    return width, height
end

function CheckBox:_render_content()
    local box_x = self._x + self.padding
    local box_y = self._y + (self._height - self.box_size) / 2

    -- 复选框背景
    self:_draw_rect(box_x, box_y, self.box_size, self.box_size, self.colors.box_bg)

    -- 复选框边框
    local border_color = self.colors.box_border
    if self._hovered and self.enabled then
        border_color = self.colors.box_hover_border
    end
    self:_draw_rect_border(box_x, box_y, self.box_size, self.box_size, 1, border_color)

    -- 勾选或不确定状态
    if self.enabled then
        if self.checked then
            -- 绘制勾选
            self:_draw_check(box_x, box_y, self.box_size)
        elseif self.indeterminate then
            -- 绘制不确定状态
            self:_draw_indeterminate(box_x, box_y, self.box_size)
        end
    end

    -- 文字
    local text_x = box_x + self.box_size + self.spacing
    local text_y = box_y + (self.box_size - 14) / 2
    local text_color = self.enabled and self.colors.text_fg or self.colors.disabled_fg

    self:_draw_text(self.text, text_x, text_y, text_color)

    -- 描述
    if self.description then
        local desc_y = box_y + self.box_size + 2
        self:_draw_text(self.description, text_x, desc_y, self.colors.desc_fg)
    end

    -- 焦点指示器
    if self._focused and self.enabled then
        self:_draw_rect_border(box_x - 2, box_y - 2, self.box_size + 4, self.box_size + 4, 1, self.colors.check_color)
    end
end

function CheckBox:_draw_check(x, y, size)
    local color = self.colors.check_color

    -- 简化：绘制对勾符号
    local check = "✓"
    local font_size = size - 6
    self:_draw_text(check, x + 3, y + 3, 0xFFFFFF)
end

function CheckBox:_draw_indeterminate(x, y, size)
    -- 绘制中间横线
    local line_x = x + 4
    local line_y = y + size / 2
    local line_w = size - 8
    local line_h = 2
    self:_draw_rect(line_x, line_y - 1, line_w, line_h, self.colors.check_color)
end

-- ============================================
-- 输入处理
-- ============================================

function CheckBox:_on_mouse_press(event)
    if not self.enabled then return false end

    self.checked = not self.checked
    if self.tristate and self.checked then
        -- 三态切换
    end

    if self.on_change then
        self.on_change(self, self.checked)
    end

    return true
end

function CheckBox:_on_key_press(event)
    if not self.enabled then return false end

    if event.key == "space" or event.key == "enter" then
        self.checked = not self.checked

        if self.on_change then
            self.on_change(self, self.checked)
        end

        return true
    end

    return false
end

-- ============================================
-- 方法
-- ============================================

function CheckBox:set_checked(checked)
    self.checked = checked
    if self.on_change then
        self.on_change(self, self.checked)
    end
end

function CheckBox:is_checked()
    return self.checked
end

function CheckBox:toggle()
    self:set_checked(not self.checked)
end

function CheckBox:set_indeterminate(indeterminate)
    self.indeterminate = indeterminate
end

function CheckBox:is_indeterminate()
    return self.indeterminate
end

-- ============================================
-- 绘制工具
-- ============================================

function CheckBox:_draw_rect(x, y, w, h, color)
end

function CheckBox:_draw_rect_border(x, y, w, h, bw, color)
end

function CheckBox:_draw_text(text, x, y, color)
end

return _M
