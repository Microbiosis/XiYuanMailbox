--[[
  xiyuan_widget/list.lua - 列表组件

  提供列表/选择 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local List = setmetatable({}, { __index = Widget })
List.__index = List

-- Selection 模式
List.SELECTION = {
    NONE = "none",
    SINGLE = "single",
    MULTIPLE = "multiple",
}

-- 创建 List 实例
function List.new(options)
    local self = setmetatable(Widget.new(options), List)

    options = options or {}

    -- 列表项
    self.items = options.items or {}
    self.item_height = options.item_height or 30

    -- 选择
    self.selection_mode = options.selection_mode or List.SELECTION.SINGLE
    self.selected_indices = {}  -- { index = true }
    self.allow_deselect = options.allow_deselect or false

    -- 图标
    self.item_icon = options.item_icon or nil  -- function(item, index) -> icon

    -- 多列
    self.columns = options.columns or {
        { title = "", width = nil, flex = 1 }
    }
    self.show_header = options.show_header ~= false

    -- 排序
    self.sort_column = nil
    self.sort_ascending = true

    -- 滚动
    self.scroll_offset = 0
    self.scrollbar_width = options.scrollbar_width or 12

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        alternate = options.alternate_row_color or "#f5f5f5",
        hover = options.hover_color or "#e0e0e0",
        selection = options.selection_color or "#194d7e",
        selection_text = options.selection_text_color or "#ffffff",
        header_bg = options.header_bg or "#e0e0e0",
        header_text = options.header_text or "#000000",
        border = options.border_color or "#a0a0a0",
        scrollbar = options.scrollbar_color or "#c0c0c0",
        scrollbar_hover = options.scrollbar_hover_color or "#a0a0a0",
    }

    -- 事件
    self.on_select_callback = options.on_select or nil
    self.on_activate_callback = options.on_activate or nil  -- 双击/回车

    -- 可聚焦
    self.focusable = true

    -- 注册事件
    if self.on_select_callback then
        self:on("select", self.on_select_callback)
    end

    if self.on_activate_callback then
        self:on("activate", self.on_activate_callback)
    end

    return self
end

-- 添加项
function List:add_item(item)
    table.insert(self.items, item)
    self:invalidate()
end

-- 批量添加项
function List:add_items(items)
    for _, item in ipairs(items) do
        table.insert(self.items, item)
    end
    self:invalidate()
end

-- 插入项
function List:insert_item(index, item)
    table.insert(self.items, index, item)
    self:invalidate()
end

-- 移除项
function List:remove_item(index)
    if index >= 1 and index <= #self.items then
        table.remove(self.items, index)

        -- 调整选中状态
        self.selected_indices[index] = nil
        for i = index + 1, #self.items + 1 do
            if self.selected_indices[i] then
                self.selected_indices[i] = nil
                self.selected_indices[i - 1] = true
            end
        end

        self:invalidate()
    end
end

-- 清空
function List:clear()
    self.items = {}
    self.selected_indices = {}
    self.scroll_offset = 0
    self:invalidate()
end

-- 获取/设置项
function List:get_item(index)
    return self.items[index]
end

function List:set_item(index, item)
    if index >= 1 and index <= #self.items then
        self.items[index] = item
        self:invalidate()
    end
end

-- 获取选中项
function List:get_selected_items()
    local result = {}
    for index, _ in pairs(self.selected_indices) do
        table.insert(result, self.items[index])
    end
    return result
end

-- 获取选中索引
function List:get_selected_indices()
    local result = {}
    for index, _ in pairs(self.selected_indices) do
        table.insert(result, index)
    end
    table.sort(result)
    return result
end

-- 设置选中索引
function List:set_selected_index(index)
    self.selected_indices = {}

    if index and index >= 1 and index <= #self.items then
        self.selected_indices[index] = true
        self:ensure_visible(index)
        self:emit("select", self.items[index], index)
    end

    self:invalidate()
end

-- 切换选中
function List:toggle_selection(index)
    if not self.selected_indices[index] then
        if self.selection_mode == List.SELECTION.SINGLE then
            self.selected_indices = {}
        end
        self.selected_indices[index] = true
    elseif self.allow_deselect then
        self.selected_indices[index] = nil
    end

    self:invalidate()
end

-- 范围选中 (Shift+Click)
function List:select_range(end_index)
    if self.selection_mode ~= List.SELECTION.MULTIPLE then
        return
    end

    -- 找到最后一个已选中的索引
    local start_index = 0
    for index, _ in pairs(self.selected_indices) do
        if index > start_index then
            start_index = index
        end
    end

    -- 选中范围内的所有项
    local min_index = math.min(start_index, end_index)
    local max_index = math.max(start_index, end_index)

    for i = min_index, max_index do
        self.selected_indices[i] = true
    end

    self:invalidate()
end

-- 确保项可见
function List:ensure_visible(index)
    local content_height = #self.items * self.item_height
    local visible_height = self.height

    if self.show_header then
        visible_height = visible_height - self.item_height
    end

    local item_top = (index - 1) * self.item_height
    local item_bottom = item_top + self.item_height

    if self.show_header then
        item_top = item_top + self.item_height
        item_bottom = item_bottom + self.item_height
    end

    if item_top < self.scroll_offset then
        self.scroll_offset = item_top
    elseif item_bottom > self.scroll_offset + visible_height then
        self.scroll_offset = item_bottom - visible_height
    end

    self.scroll_offset = math.max(0, self.scroll_offset)
    self.scroll_offset = math.min(self.scroll_offset, math.max(0, content_height - visible_height))

    self:invalidate()
end

-- 滚动处理
function List:on_wheel(x, y, delta)
    local scroll_step = self.item_height
    self.scroll_offset = self.scroll_offset + delta * scroll_step
    self.scroll_offset = math.max(0, self.scroll_offset)

    local max_scroll = #self.items * self.item_height - self.height
    if self.show_header then
        max_scroll = max_scroll - self.item_height
    end
    self.scroll_offset = math.min(self.scroll_offset, math.max(0, max_scroll))

    self:invalidate()
    return true
end

-- 点击
function List:on_single_click(x, y, button)
    if button == 1 then
        local index = self:_get_item_index_at(y)

        if index then
            if index >= 1 and index <= #self.items then
                if self:is_selected(index) then
                    -- 选中状态保持
                else
                    self:set_selected_index(index)
                end
            end
        end

        return true
    end

    return false
end

-- 双击激活
function List:on_double_click(x, y, button)
    if button == 1 then
        local index = self:_get_item_index_at(y)

        if index and index >= 1 and index <= #self.items then
            self:emit("activate", self.items[index], index)
            if self.on_activate_callback then
                self.on_activate_callback(self.items[index], index)
            end
        end

        return true
    end

    return false
end

-- 键盘
function List:on_key_down(key, modifiers)
    if not self:is_enabled() or #self.items == 0 then
        return false
    end

    local current = 0
    for index, _ in pairs(self.selected_indices) do
        if index > current then
            current = index
        end
    end

    if key == "up" then
        if current > 1 then
            self:set_selected_index(current - 1)
        end
        return true
    elseif key == "down" then
        if current < #self.items then
            self:set_selected_index(current + 1)
        end
        return true
    elseif key == "home" then
        self:set_selected_index(1)
        return true
    elseif key == "end" then
        self:set_selected_index(#self.items)
        return true
    elseif key == "page_up" then
        local page_size = math.floor(self.height / self.item_height)
        self:set_selected_index(math.max(1, current - page_size))
        return true
    elseif key == "page_down" then
        local page_size = math.floor(self.height / self.item_height)
        self:set_selected_index(math.min(#self.items, current + page_size))
        return true
    elseif key == "space" or key == "enter" then
        if current > 0 then
            self:emit("activate", self.items[current], current)
        end
        return true
    end

    return false
end

-- 获取项索引
function List:_get_item_index_at(y)
    local content_y = y - self.y

    if self.show_header and content_y < self.item_height then
        return nil
    end

    local index = math.floor((content_y - self.scroll_offset) / self.item_height) + 1

    if self.show_header then
        index = index + 1
    end

    return index
end

-- 是否选中
function List:is_selected(index)
    return self.selected_indices[index] == true
end

-- 获取首选尺寸
function List:get_preferred_size()
    local width = 200
    for _, col in ipairs(self.columns) do
        if col.width then
            width = width + col.width
        else
            width = width + 100
        end
    end

    local height = math.min(#self.items, 10) * self.item_height
    if self.show_header then
        height = height + self.item_height
    end

    return {
        width = width,
        height = height,
    }
end

-- 渲染自身
function List:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 边框
    context:draw_rect(0, 0, self.width, self.height, self.colors.border)

    -- 渲染头部
    if self.show_header then
        self:_render_header(context)
    end

    -- 渲染列表项
    self:_render_items(context)

    -- 渲染滚动条
    self:_render_scrollbar(context)
end

-- 渲染头部
function List:_render_header(context)
    local y = 0
    local x = 0

    -- 头部背景
    context:fill_rect(0, y, self.width, self.item_height, self.colors.header_bg)

    -- 列标题
    for i, col in ipairs(self.columns) do
        local col_width = col.width or 100

        if x + col_width <= self.width - (self.scrollbar_width or 0) then
            context:draw_text(x + 4, y + 4, col.title, self.colors.header_text)
        end

        x = x + col_width
    end

    -- 头部下边框
    context:draw_line(0, self.item_height, self.width, self.item_height, self.colors.border)
end

-- 渲染列表项
function List:_render_items(context)
    local start_y = 0
    if self.show_header then
        start_y = start_y + self.item_height
    end

    local visible_count = math.ceil((self.height - start_y) / self.item_height)
    local start_index = math.floor(self.scroll_offset / self.item_height) + 1
    local offset_y = -(self.scroll_offset % self.item_height)

    local x = 0

    for i = 1, visible_count do
        local index = start_index + i - 1

        if index > #self.items then
            break
        end

        local item = self.items[index]
        local y = start_y + offset_y + (i - 1) * self.item_height

        -- 交替行颜色
        local bg_color = (index % 2 == 0) and self.colors.alternate or self.colors.background

        -- 选中或悬停
        if self.selected_indices[index] then
            bg_color = self.colors.selection
        elseif self.hovered_index == index then
            bg_color = self.colors.hover
        end

        -- 绘制背景
        context:fill_rect(0, y, self.width - (self.scrollbar_width or 0), self.item_height, bg_color)

        -- 绘制文本
        local text_color = self.selected_indices[index] and self.colors.selection_text or self.colors.foreground
        local text_x = 4
        local text_y = y + math.floor((self.item_height - 16) / 2)

        -- 绘制图标
        if self.item_icon then
            local icon = self.item_icon(item, index)
            if icon then
                context:draw_icon(icon, text_x, text_y, 16, 16, text_color)
                text_x = text_x + 24
            end
        end

        -- 绘制文本
        local text = type(item) == "string" and item or tostring(item)
        context:draw_text(text_x, text_y, text, text_color)

        -- 绘制分隔线
        if index < #self.items then
            context:draw_line(0, y + self.item_height, self.width, y + self.item_height, self.colors.border)
        end
    end
end

-- 渲染滚动条
function List:_render_scrollbar(context)
    local content_height = #self.items * self.item_height
    local visible_height = self.height - (self.show_header and self.item_height or 0)

    if content_height <= visible_height then
        return
    end

    local scrollbar_x = self.width - self.scrollbar_width
    local scrollbar_height = visible_height * visible_height / content_height
    local scrollbar_y = start_y + self.scroll_offset * visible_height / content_height

    -- 滚动条背景
    context:fill_rect(scrollbar_x, start_y, self.scrollbar_width, visible_height, self.colors.scrollbar)

    -- 滚动条滑块
    context:fill_rect(scrollbar_x, scrollbar_y, self.scrollbar_width, scrollbar_height, self.colors.scrollbar_hover)
end

-- 鼠标移动
function List:on_mouse_move(x, y, button)
    local old_hover = self.hovered_index
    self.hovered_index = self:_get_item_index_at(y)

    if old_hover ~= self.hovered_index then
        self:invalidate()
    end

    return false
end

-- 获取组件类型
function List:get_type()
    return "list"
end

return List
