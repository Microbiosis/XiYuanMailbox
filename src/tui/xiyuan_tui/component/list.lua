---
--- 汐源邮箱 TUI - 列表组件
---

local xiyuan_tui_list = {}
local _M = xiyuan_tui_list

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_tui_widget = require("tui.xiyuan_tui.widget")
local xiyuan_tui_style = require("tui.xiyuan_tui.style")

-- ============================================
-- 列表组件
-- ============================================

local List = {}
List.__index = List

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, List)

    self.items = options.items or {}
    self.selected_index = options.selected_index or 1
    self.multi_select = options.multi_select or false
    self.selected = {}
    self.sort_by = options.sort_by or nil
    self.sort_order = options.sort_order or "asc"
    self.item_height = options.item_height or 1
    self.scroll_y = 0
    self.visible_count = 0

    -- 回调
    self.on_select = options.on_select
    self.on_activate = options.on_activate
    self.on_render = options.on_render

    self:focusable(true)

    return self
end

function List:on_draw()
    local width = self.content_width or 10
    local height = self.content_height or 10

    self.visible_count = math.floor(height / self.item_height)

    -- 计算可视范围
    local start_index = self.scroll_y + 1
    local end_index = math.min(start_index + self.visible_count - 1, #self.items)

    for i = start_index, end_index do
        local item = self.items[i]
        local row = (i - start_index) * self.item_height

        local is_selected = (self.multi_select and self.selected[i]) or (i == self.selected_index)
        local is_focused = self.focused

        -- 渲染项
        self:_draw_item(item, i, row, width, is_selected, is_focused)
    end
end

function List:_draw_item(item, index, row, width, is_selected, is_focused)
    -- 背景
    if is_selected then
        self:_draw_box(0, row, width, self.item_height, xiyuan_tui_style.Attribute.REVERSE)
    end

    -- 内容
    local text
    if self.on_render then
        text = self.on_render(item, index)
    elseif type(item) == "table" then
        text = item.text or item.name or tostring(item)
    else
        text = tostring(item)
    end

    -- 截断
    if #text > width then
        text = text:sub(1, width - 1) .. ">"
    end

    -- 选择标记
    if self.multi_select then
        local mark = self.selected[index] and "[x]" or "[ ]"
        text = mark .. " " .. text
    elseif is_selected then
        text = "> " .. text
    end

    self:_draw_text(text, 0, row, width, 0)
end

function List:on_input(ch, key)
    if key == "up" or key == "k" then
        if self.selected_index > 1 then
            self.selected_index = self.selected_index - 1
            self:_ensure_visible()
        end
        return true
    elseif key == "down" or key == "j" then
        if self.selected_index < #self.items then
            self.selected_index = self.selected_index + 1
            self:_ensure_visible()
        end
        return true
    elseif key == "pageup" then
        self.selected_index = math.max(1, self.selected_index - self.visible_count)
        self:_ensure_visible()
        return true
    elseif key == "pagedown" then
        self.selected_index = math.min(#self.items, self.selected_index + self.visible_count)
        self:_ensure_visible()
        return true
    elseif key == "home" then
        self.selected_index = 1
        self.scroll_y = 0
        return true
    elseif key == "end" then
        self.selected_index = #self.items
        self.scroll_y = math.max(0, #self.items - self.visible_count)
        return true
    elseif key == "space" and self.multi_select then
        self.selected[self.selected_index] = not self.selected[self.selected_index]
        if self.on_select then
            self.on_select(self.items[self.selected_index], self.selected_index, self:get_selected_items())
        end
        return true
    elseif key == "enter" then
        if self.on_activate then
            self.on_activate(self.items[self.selected_index], self.selected_index)
        end
        return true
    end

    return false
end

function List:_ensure_visible()
    if self.selected_index <= self.scroll_y then
        self.scroll_y = self.selected_index - 1
    elseif self.selected_index > self.scroll_y + self.visible_count then
        self.scroll_y = self.selected_index - self.visible_count
    end
end

-- ============================================
-- 方法
-- ============================================

function List:get_selected_item()
    return self.items[self.selected_index]
end

function List:get_selected_items()
    if self.multi_select then
        local selected = {}
        for i, item in ipairs(self.items) do
            if self.selected[i] then
                table.insert(selected, item)
            end
        end
        return selected
    else
        return {self.items[self.selected_index]}
    end
end

function List:set_items(items)
    self.items = items or {}
    self.selected_index = math.min(self.selected_index, #self.items)
    self.scroll_y = 0
    self.selected = {}
end

function List:select(index)
    if index >= 1 and index <= #self.items then
        self.selected_index = index
        self:_ensure_visible()
    end
end

function List:clear_selection()
    self.selected = {}
end

function List:sort(sort_by, sort_order)
    self.sort_by = sort_by or self.sort_by
    self.sort_order = sort_order or self.sort_order

    if self.sort_by then
        table.sort(self.items, function(a, b)
            local va = type(a) == "table" and a[self.sort_by] or a
            local vb = type(b) == "table" and b[self.sort_by] or b

            if self.sort_order == "asc" then
                return va < vb
            else
                return va > vb
            end
        end)
    end
end

return _M
