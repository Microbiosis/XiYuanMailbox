---
--- 汐源邮箱桌面组件 - 标签页
---

local xiyuan_desktop_tab_control = {}
local _M = xiyuan_desktop_tab_control

_M._VERSION = "2.0.0"

-- ============================================
-- 标签页位置
-- ============================================

_M.POSITION = {
    TOP = "top",
    BOTTOM = "bottom",
    LEFT = "left",
    RIGHT = "right",
}

-- ============================================
-- 标签页
-- ============================================

local TabControl = {}
TabControl.__index = TabControl

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, TabControl)

    -- 标签
    self.tabs = options.tabs or {}
    self.selected_index = options.selected_index or 1

    -- 位置
    self.tab_position = options.tab_position or _M.POSITION.TOP

    -- 尺寸
    self.tab_height = options.tab_height or 32
    self.tab_width = options.tab_width or 120  -- 每个标签的最小宽度
    self.tab_spacing = options.tab_spacing or 0
    self.content_padding = options.content_padding or 8

    -- 样式
    self.colors = options.colors or {
        tab_bg = 0x2D2D2D,
        tab_fg = 0xA0A0A0,
        tab_selected_bg = 0x1E1E1E,
        tab_selected_fg = 0xFFFFFF,
        tab_hover_bg = 0x3D3D3D,
        tab_border = 0x3D3D3D,
        content_bg = 0x1E1E1E,
        content_border = 0x3D3D3D,
    }

    -- 可关闭
    self.closable = options.closable or false
    self.close_button_size = 16

    -- 可拖拽排序
    self.reorderable = options.reorderable or false
    self._dragging = false
    self._drag_index = nil

    -- 显示图标
    self.show_icons = options.show_icons ~= false
    self.icon_size = 16

    -- 回调
    self.on_tab_select = options.on_tab_select
    self.on_tab_close = options.on_tab_close
    self.on_tab_reorder = options.on_tab_reorder

    -- 父类属性
    self.focusable = true

    return self
end

function TabControl:add_tab(tab)
    -- tab: {title, content, icon?, closable?}
    table.insert(self.tabs, tab)
    return self
end

function TabControl:remove_tab(index)
    if index >= 1 and index <= #self.tabs then
        local removed = table.remove(self.tabs, index)

        if self.selected_index > #self.tabs then
            self.selected_index = #self.tabs
        elseif self.selected_index > index then
            self.selected_index = self.selected_index - 1
        end

        if self.on_tab_close then
            self.on_tab_close(self, index, removed)
        end

        return true
    end
    return false
end

function TabControl:get_tab(index)
    return self.tabs[index]
end

function TabControl:get_selected_tab()
    return self.tabs[self.selected_index]
end

function TabControl:select_tab(index)
    if index >= 1 and index <= #self.tabs then
        self.selected_index = index
        if self.on_tab_select then
            self.on_tab_select(self, index, self.tabs[index])
        end
        return true
    end
    return false
end

function TabControl:measure()
    local width = 0
    local height = 0

    if self.tab_position == _M.POSITION.TOP or self.tab_position == _M.POSITION.BOTTOM then
        height = self.tab_height + 100  -- 内容区最小高度
    else
        width = self.tab_width + 100
    end

    return width, height
end

function TabControl:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    if self.tab_position == _M.POSITION.TOP then
        self._tab_area_x = x
        self._tab_area_y = y
        self._tab_area_width = width
        self._tab_area_height = self.tab_height

        self._content_x = x
        self._content_y = y + self.tab_height
        self._content_width = width
        self._content_height = height - self.tab_height
    elseif self.tab_position == _M.POSITION.BOTTOM then
        self._content_x = x
        self._content_y = y
        self._content_width = width
        self._content_height = height - self.tab_height

        self._tab_area_x = x
        self._tab_area_y = y + height - self.tab_height
        self._tab_area_width = width
        self._tab_area_height = self.tab_height
    end

    -- 布局标签
    self:_layout_tabs()

    -- 布局内容
    self:_layout_content()
end

function TabControl:_layout_tabs()
    local tabs_count = #self.tabs
    if tabs_count == 0 then return end

    local tab_x = self._tab_area_x
    local tab_y = self._tab_area_y

    for i, tab in ipairs(self.tabs) do
        local tab_w = self.tab_width

        -- 如果有图标
        if self.show_icons and tab.icon then
            tab_w = tab_w + self.icon_size + 4
        end

        -- 如果可关闭
        if self.closable then
            tab_w = tab_w + self.close_button_size + 4
        end

        tab._x = tab_x
        tab._y = tab_y
        tab._width = tab_w
        tab._height = self.tab_height

        tab_x = tab_x + tab_w + self.tab_spacing
    end
end

function TabControl:_layout_content()
    local content = self.tabs[self.selected_index]
    if content and content.content then
        content.content:layout(
            self._content_x + self.content_padding,
            self._content_y + self.content_padding,
            self._content_width - self.content_padding * 2,
            self._content_height - self.content_padding * 2
        )
    end
end

function TabControl:_render_content()
    -- 内容背景
    self:_draw_rect(self._content_x, self._content_y, self._content_width, self._content_height, self.colors.content_bg)

    -- 内容边框
    self:_draw_rect_border(self._content_x, self._content_y, self._content_width, self._content_height, 1, self.colors.content_border)

    -- 渲染当前标签内容
    local content = self.tabs[self.selected_index]
    if content and content.content then
        content.content:render()
    end
end

function TabControl:_render_tabs()
    for i, tab in ipairs(self.tabs) do
        local is_selected = i == self.selected_index
        local is_hover = self._hovered_index == i

        -- 背景
        local bg = self.colors.tab_bg
        if is_selected then
            bg = self.colors.tab_selected_bg
        elseif is_hover then
            bg = self.colors.tab_hover_bg
        end

        -- 标签背景（选中的标签底部没有边框）
        local tab_h = self.tab_height
        if is_selected and self.tab_position == _M.POSITION.TOP then
            tab_h = tab_h + 1  -- 向下延伸覆盖内容边框
        end

        self:_draw_rect(tab._x, tab._y, tab._width, tab_h, bg)

        -- 计算文本位置
        local text_x = tab._x + 8
        local text_y = tab._y + (tab_h - 14) / 2

        -- 图标
        if self.show_icons and tab.icon then
            self:_draw_text(tab.icon, text_x, text_y, is_selected and self.colors.tab_selected_fg or self.colors.tab_fg)
            text_x = text_x + self.icon_size + 4
        end

        -- 标题
        local title = tab.title or "标签 " .. i
        local title_width = #title * 8
        if title_width > tab._width - 30 then
            title = title:sub(1, math.floor((tab._width - 35) / 8)) .. ".."
        end

        self:_draw_text(title, text_x, text_y, is_selected and self.colors.tab_selected_fg or self.colors.tab_fg)

        -- 关闭按钮
        if self.closable and (tab.closable ~= false) then
            local close_x = tab._x + tab._width - self.close_button_size - 4
            local close_y = tab._y + (tab_h - self.close_button_size) / 2

            if self._hovered_close == i then
                self:_draw_rect(close_x - 2, close_y - 2, self.close_button_size + 4, self.close_button_size + 4, 0x4D4D4D)
            end

            self:_draw_text("×", close_x, close_y + 2, self.colors.tab_fg)
        end
    end
end

function TabControl:render()
    -- 标签
    self:_render_tabs()

    -- 内容
    self:_render_content()
end

-- ============================================
-- 输入处理
-- ============================================

function TabControl:_on_mouse_press(event)
    -- 检查标签点击
    for i, tab in ipairs(self.tabs) do
        if event.x >= tab._x and event.x < tab._x + tab._width
           and event.y >= tab._y and event.y < tab._y + self.tab_height then

            -- 检查关闭按钮
            if self.closable and event.x >= tab._x + tab._width - self.close_button_size - 8 then
                self:remove_tab(i)
                return true
            end

            -- 选择标签
            self:select_tab(i)
            return true
        end
    end

    return false
end

function TabControl:_on_mouse_hover(event)
    -- 更新悬停状态
    self._hovered_index = nil
    self._hovered_close = nil

    for i, tab in ipairs(self.tabs) do
        if event.x >= tab._x and event.x < tab._x + tab._width
           and event.y >= tab._y and event.y < tab._y + self.tab_height then
            self._hovered_index = i

            -- 检查关闭按钮
            if self.closable and event.x >= tab._x + tab._width - self.close_button_size - 8 then
                self._hovered_close = i
            end

            break
        end
    end

    return false
end

function TabControl:_on_key_press(event)
    local key = event.key

    if key == "left" or key == "ctrl-pageup" then
        -- 上一个标签
        local new_index = self.selected_index - 1
        if new_index < 1 then new_index = #self.tabs end
        self:select_tab(new_index)
        return true
    elseif key == "right" or key == "ctrl-pagedown" then
        -- 下一个标签
        local new_index = self.selected_index + 1
        if new_index > #self.tabs then new_index = 1 end
        self:select_tab(new_index)
        return true
    elseif key == "home" then
        self:select_tab(1)
        return true
    elseif key == "end" then
        self:select_tab(#self.tabs)
        return true
    elseif key == "w" and event.modifiers and event.modifiers.ctrl then
        -- 关闭当前标签
        if self.closable then
            self:remove_tab(self.selected_index)
        end
        return true
    end

    return false
end

function TabControl:handle_event(event)
    local handled = false

    if event.type == "mouse_press" then
        handled = self:_on_mouse_press(event)
    elseif event.type == "mouse_move" then
        self:_on_mouse_hover(event)
    elseif event.type == "key_press" then
        handled = self:_on_key_press(event)
    end

    -- 分发给内容
    if not handled and self.tabs[self.selected_index] then
        local content = self.tabs[self.selected_index].content
        if content then
            handled = content:handle_event(event)
        end
    end

    return handled
end

-- ============================================
-- 绘制工具
-- ============================================

function TabControl:_draw_rect(x, y, w, h, color)
end

function TabControl:_draw_rect_border(x, y, w, h, bw, color)
end

function TabControl:_draw_text(text, x, y, color)
end

return _M
