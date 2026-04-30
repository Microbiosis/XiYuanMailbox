--[[
  xiyuan_tui/layout.lua - TUI 布局管理器

  提供盒式布局、垂直布局、水平布局等
]]

local Layout = {}
Layout.__index = Layout

-- 布局类型
local LAYOUT_TYPE = {
    BOX = "box",
    VBOX = "vbox",
    HBOX = "hbox",
    GRID = "grid",
    STACK = "stack",
    BORDER = "border",
}

-- 对齐方式
local ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    STRETCH = "stretch",
    FILL = "fill",
}

-- 创建布局
function Layout.new(layout_type)
    local self = setmetatable({}, Layout)
    self.type = layout_type or LAYOUT_TYPE.BOX
    self.children = {}
    self.spacing = 0
    self.padding = 0
    self.halign = ALIGN.START
    self.valign = ALIGN.START
    return self
end

-- 添加子元素
function Layout:add(child, options)
    options = options or {}
    table.insert(self.children, {
        widget = child,
        options = options,
        min_width = options.min_width or 0,
        min_height = options.min_height or 0,
        max_width = options.max_width or math.huge,
        max_height = options.max_height or math.huge,
        expand = options.expand or false,
        fill = options.fill or false,
        align = options.align or ALIGN.START,
    })
    return self
end

-- 设置间距
function Layout:set_spacing(spacing)
    self.spacing = spacing
    return self
end

-- 设置内边距
function Layout:set_padding(padding)
    self.padding = padding
    return self
end

-- 设置对齐
function Layout:set_align(halign, valign)
    self.halign = halign or self.halign
    self.valign = valign or self.valign
    return self
end

-- 布局计算
function Layout:layout(container_width, container_height)
    local result = {}

    if self.type == LAYOUT_TYPE.VBOX then
        result = self:_layout_vbox(container_width, container_height)
    elseif self.type == LAYOUT_TYPE.HBOX then
        result = self:_layout_hbox(container_width, container_height)
    elseif self.type == LAYOUT_TYPE.GRID then
        result = self:_layout_grid(container_width, container_height)
    elseif self.type == LAYOUT_TYPE.BORDER then
        result = self:_layout_border(container_width, container_height)
    elseif self.type == LAYOUT_TYPE.STACK then
        result = self:_layout_stack(container_width, container_height)
    else
        result = self:_layout_box(container_width, container_height)
    end

    return result
end

-- 垂直布局
function Layout:_layout_vbox(width, height)
    local results = {}
    local total_height = 0
    local expandable_count = 0
    local fixed_height = 0

    -- 第一遍：计算固定高度
    for i, child in ipairs(self.children) do
        local min_h = child.widget.height or child.min_height
        if child.expand or child.options.expand then
            expandable_count = expandable_count + 1
        else
            fixed_height = fixed_height + min_h
        end
    end

    -- 计算可用空间
    local avail_height = height - 2 * self.padding - (self.spacing * (#self.children - 1)) - fixed_height

    local y = self.padding
    for i, child in ipairs(self.children) do
        local w = child.widget.width or child.min_width
        local h = child.widget.height or child.min_height

        -- 扩展的子元素
        if child.expand or child.options.expand then
            h = math.floor(avail_height / expandable_count)
        end

        -- 限制最大尺寸
        w = math.min(w, width - 2 * self.padding)
        h = math.min(h, height - 2 * self.padding)

        -- 水平对齐
        local x = self.padding
        if child.align == ALIGN.CENTER then
            x = self.padding + math.floor((width - 2 * self.padding - w) / 2)
        elseif child.align == ALIGN.END or child.align == ALIGN.STRETCH then
            x = width - self.padding - w
        end

        table.insert(results, {
            widget = child.widget,
            x = x,
            y = y,
            width = w,
            height = h,
        })

        y = y + h + self.spacing
    end

    return results
end

-- 水平布局
function Layout:_layout_hbox(width, height)
    local results = {}
    local expandable_count = 0
    local fixed_width = 0

    -- 第一遍：计算固定宽度
    for i, child in ipairs(self.children) do
        local min_w = child.widget.width or child.min_width
        if child.expand or child.options.expand then
            expandable_count = expandable_count + 1
        else
            fixed_width = fixed_width + min_w
        end
    end

    -- 计算可用空间
    local avail_width = width - 2 * self.padding - (self.spacing * (#self.children - 1)) - fixed_width

    local x = self.padding
    for i, child in ipairs(self.children) do
        local w = child.widget.width or child.min_width
        local h = child.widget.height or child.min_height

        -- 扩展的子元素
        if child.expand or child.options.expand then
            w = math.floor(avail_width / expandable_count)
        end

        -- 限制最大尺寸
        w = math.min(w, width - 2 * self.padding)
        h = math.min(h, height - 2 * self.padding)

        -- 垂直对齐
        local y = self.padding
        if child.align == ALIGN.CENTER then
            y = self.padding + math.floor((height - 2 * self.padding - h) / 2)
        elseif child.align == ALIGN.END then
            y = height - self.padding - h
        end

        table.insert(results, {
            widget = child.widget,
            x = x,
            y = y,
            width = w,
            height = h,
        })

        x = x + w + self.spacing
    end

    return results
end

-- 网格布局
function Layout:_layout_grid(width, height)
    local results = {}
    local cols = self.cols or 2
    local rows = math.ceil(#self.children / cols)
    local cell_width = math.floor((width - 2 * self.padding) / cols)
    local cell_height = math.floor((height - 2 * self.padding) / rows)

    for i, child in ipairs(self.children) do
        local col = (i - 1) % cols
        local row = math.floor((i - 1) / cols)

        local x = self.padding + col * cell_width
        local y = self.padding + row * cell_height

        table.insert(results, {
            widget = child.widget,
            x = x,
            y = y,
            width = cell_width - self.spacing,
            height = cell_height - self.spacing,
        })
    end

    return results
end

-- 边框布局
function Layout:_layout_border(width, height)
    local results = {}
    local default_size = 3

    local top = self:get_child_by_position("top")
    local bottom = self:get_child_by_position("bottom")
    local left = self:get_child_by_position("left")
    local right = self:get_child_by_position("right")
    local center = self:get_child_by_position("center")

    local top_h = top and (top.height or default_size) or 0
    local bottom_h = bottom and (bottom.height or default_size) or 0
    local left_w = left and (left.width or default_size) or 0
    local right_w = right and (right.width or default_size) or 0

    local center_x = self.padding + left_w + self.spacing
    local center_y = self.padding + top_h + self.spacing
    local center_w = width - 2 * self.padding - left_w - right_w - 2 * self.spacing
    local center_h = height - 2 * self.padding - top_h - bottom_h - 2 * self.spacing

    if top then
        table.insert(results, {
            widget = top,
            x = self.padding,
            y = self.padding,
            width = width - 2 * self.padding,
            height = top_h,
        })
    end

    if bottom then
        table.insert(results, {
            widget = bottom,
            x = self.padding,
            y = height - self.padding - bottom_h,
            width = width - 2 * self.padding,
            height = bottom_h,
        })
    end

    if left then
        table.insert(results, {
            widget = left,
            x = self.padding,
            y = center_y,
            width = left_w,
            height = center_h,
        })
    end

    if right then
        table.insert(results, {
            widget = right,
            x = width - self.padding - right_w,
            y = center_y,
            width = right_w,
            height = center_h,
        })
    end

    if center then
        table.insert(results, {
            widget = center,
            x = center_x,
            y = center_y,
            width = center_w,
            height = center_h,
        })
    end

    return results
end

-- 堆叠布局
function Layout:_layout_stack(width, height)
    local results = {}

    for i, child in ipairs(self.children) do
        table.insert(results, {
            widget = child.widget,
            x = self.padding,
            y = self.padding,
            width = width - 2 * self.padding,
            height = height - 2 * self.padding,
        })
    end

    return results
end

-- 盒式布局
function Layout:_layout_box(width, height)
    -- 默认使用垂直布局
    return self:_layout_vbox(width, height)
end

-- 获取指定位置的子元素
function Layout:get_child_by_position(position)
    for i, child in ipairs(self.children) do
        if child.options.position == position then
            return child.widget
        end
    end
    return nil
end

-- 清空布局
function Layout:clear()
    self.children = {}
end

-- 应用布局
function Layout:apply(container)
    local width = container.width or 80
    local height = container.height or 24

    local positions = self:layout(width, height)

    for i, pos in ipairs(positions) do
        pos.widget:set_position(pos.x, pos.y)
        pos.widget:set_size(pos.width, pos.height)
    end
end

Layout.TYPE = LAYOUT_TYPE
Layout.ALIGN = ALIGN

return Layout
