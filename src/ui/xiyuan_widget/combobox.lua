--[[
  xiyuan_widget/combobox.lua - 下拉框组件

  提供下拉选择 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local List = require("src.ui.xiyuan_widget.list")

local ComboBox = setmetatable({}, { __index = Widget })
ComboBox.__index = ComboBox

-- 创建 ComboBox 实例
function ComboBox.new(options)
    local self = setmetatable(Widget.new(options), ComboBox)

    options = options or {}

    -- 选项
    self.items = options.items or {}
    self.selected_index = nil
    self.placeholder = options.placeholder or ""

    -- 下拉列表
    self.dropdown_height = options.dropdown_height or 200
    self.show_dropdown_on_click = options.show_dropdown_on_click ~= false

    -- 下拉状态
    self.is_dropdown_open = false
    self.dropdown_widget = nil

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        placeholder = options.placeholder_color or "#888888",
        border = options.border_color or "#a0a0a0",
        focus_border = options.focus_border or "#194d7e",
        dropdown_bg = options.dropdown_bg or "#ffffff",
        hover = options.hover_color or "#e0e0e0",
        arrow = options.arrow_color or "#666666",
    }

    -- 可编辑
    self.editable = options.editable or false
    self.filter_text = ""

    -- 事件
    self.on_select_callback = options.on_select or nil
    self.on_change_callback = options.on_change or nil

    -- 可聚焦
    self.focusable = true

    -- 注册事件
    if self.on_select_callback then
        self:on("select", self.on_select_callback)
    end

    if self.on_change_callback then
        self:on("change", self.on_change_callback)
    end

    return self
end

-- 添加选项
function ComboBox:add_item(item)
    table.insert(self.items, item)

    -- 如果是第一个选项，自动选中
    if not self.selected_index then
        self.selected_index = 1
    end

    self:invalidate()
end

-- 清空选项
function ComboBox:clear()
    self.items = {}
    self.selected_index = nil
    self:invalidate()
end

-- 设置选项
function ComboBox:set_items(items)
    self.items = items
    self.selected_index = #items > 0 and 1 or nil
    self:invalidate()
end

-- 获取选中项
function ComboBox:get_selected_item()
    if self.selected_index then
        return self.items[self.selected_index]
    end
    return nil
end

-- 获取选中值
function ComboBox:get_value()
    local item = self:get_selected_item()
    if type(item) == "table" then
        return item.value or item.text or item[1]
    end
    return item
end

-- 设置选中值
function ComboBox:set_value(value)
    for i, item in ipairs(self.items) do
        local item_value = type(item) == "table" and (item.value or item.text or item[1]) or item
        if item_value == value then
            self.selected_index = i
            self:invalidate()
            return true
        end
    end
    return false
end

-- 设置选中索引
function ComboBox:set_selected_index(index)
    if index and index >= 1 and index <= #self.items then
        self.selected_index = index
        self.is_dropdown_open = false
        self:invalidate()

        self:emit("select", self.items[index], index)
        self:emit("change", self:get_value())

        if self.on_select_callback then
            self.on_select_callback(self, self.items[index], index)
        end
        if self.on_change_callback then
            self.on_change_callback(self, self:get_value())
        end

        return true
    end
    return false
end

-- 显示下拉列表
function ComboBox:show_dropdown()
    if self.is_dropdown_open or #self.items == 0 then
        return
    end

    self.is_dropdown_open = true
    self:invalidate()

    -- 创建下拉列表
    self.dropdown_widget = List.new({
        y = self.height,
        width = self.width,
        height = self.dropdown_height,
        items = self.items,
        selection_mode = List.SELECTION.SINGLE,
    })

    self.dropdown_widget:on("select", function(item, index)
        self:set_selected_index(index)
        self:hide_dropdown()
    end)

    self.dropdown_widget:on("activate", function(item, index)
        self:set_selected_index(index)
        self:hide_dropdown()
    end)

    self:emit("dropdown_open")
end

-- 隐藏下拉列表
function ComboBox:hide_dropdown()
    if not self.is_dropdown_open then
        return
    end

    self.is_dropdown_open = false
    self.dropdown_widget = nil
    self:invalidate()

    self:emit("dropdown_close")
end

-- 切换下拉列表
function ComboBox:toggle_dropdown()
    if self.is_dropdown_open then
        self:hide_dropdown()
    else
        self:show_dropdown()
    end
end

-- 点击
function ComboBox:on_single_click(x, y, button)
    if button == 1 then
        if self.is_dropdown_open then
            -- 检查是否点击在下拉列表外
            if self.dropdown_widget and not self.dropdown_widget:contains_point(x, y) then
                self:hide_dropdown()
            end
        else
            self:toggle_dropdown()
        end
        return true
    end
    return false
end

-- 键盘
function ComboBox:on_key_down(key, modifiers)
    if key == "down" then
        if self.is_dropdown_open then
            -- 在下拉列表中选择
            local current = self.dropdown_widget and self.dropdown_widget:get_selected_indices()[1] or 0
            if current < #self.items then
                self.dropdown_widget:set_selected_index(current + 1)
            end
        else
            self:show_dropdown()
        end
        return true
    elseif key == "up" then
        if self.is_dropdown_open and self.dropdown_widget then
            local current = self.dropdown_widget:get_selected_indices()[1] or #self.items + 1
            if current > 1 then
                self.dropdown_widget:set_selected_index(current - 1)
            end
        end
        return true
    elseif key == "enter" or key == "space" then
        self:toggle_dropdown()
        return true
    elseif key == "escape" then
        if self.is_dropdown_open then
            self:hide_dropdown()
            return true
        end
    elseif key == "home" then
        if self.is_dropdown_open and self.dropdown_widget then
            self.dropdown_widget:set_selected_index(1)
        end
        return true
    elseif key == "end" then
        if self.is_dropdown_open and self.dropdown_widget then
            self.dropdown_widget:set_selected_index(#self.items)
        end
        return true
    end

    return Widget.on_key_down(self, key, modifiers)
end

-- 获取首选尺寸
function ComboBox:get_preferred_size()
    local max_item_width = 0

    for _, item in ipairs(self.items) do
        local text = type(item) == "string" and item or (item.text or tostring(item))
        max_item_width = math.max(max_item_width, #text * 10)
    end

    local width = math.max(max_item_width + 40, 100)
    local height = 30

    return {
        width = width,
        height = height,
    }
end

-- 渲染自身
function ComboBox:_render_self(context)
    -- 绘制背景
    local bg_color = self:is_enabled() and self.colors.background or "#f0f0f0"
    context:fill_rect(0, 0, self.width, self.height, bg_color)

    -- 绘制边框
    local border_color = self:is_focused() and self.colors.focus_border or self.colors.border
    context:draw_rect(0, 0, self.width, self.height, border_color)

    -- 绘制文本
    local text_x = 8
    local text_y = math.floor((self.height - 16) / 2)
    local text_color = self:is_enabled() and self.colors.foreground or self.colors.placeholder

    if self.selected_index then
        local item = self.items[self.selected_index]
        local text = type(item) == "string" and item or (item.text or tostring(item))
        context:draw_text(text_x, text_y, text, text_color)
    else
        context:draw_text(text_x, text_y, self.placeholder, self.colors.placeholder)
    end

    -- 绘制下拉箭头
    local arrow_x = self.width - 20
    local arrow_y = math.floor((self.height - 8) / 2)

    context:draw_triangle(
        arrow_x, arrow_y,
        arrow_x + 8, arrow_y,
        arrow_x + 4, arrow_y + 8,
        self.colors.arrow,
        "down"
    )

    -- 聚焦指示
    if self:is_focused() then
        context:draw_focus_rect(1, 1, self.width - 2, self.height - 2)
    end
end

-- 渲染下拉列表
function ComboBox:render(context)
    -- 先渲染自身
    Widget.render(self, context)

    -- 再渲染下拉列表
    if self.is_dropdown_open and self.dropdown_widget then
        context:save()
        context:translate(self.x, self.y)
        self.dropdown_widget:render(context)
        context:restore()
    end
end

-- 获取组件类型
function ComboBox:get_type()
    return "combobox"
end

return ComboBox
