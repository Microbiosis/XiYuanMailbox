--[[
  xiyuan_desktop/layout/box.lua - Box 布局

  灵活的盒子布局，支持水平和垂直方向
]]

local BoxLayout = {}
BoxLayout.__index = BoxLayout

-- 方向
local DIRECTION = {
    HORIZONTAL = "horizontal",
    VERTICAL = "vertical",
}

-- 创建盒子布局
function BoxLayout.new(config)
    local self = setmetatable({}, BoxLayout)

    self.direction = config.direction or DIRECTION.HORIZONTAL
    self.spacing = config.spacing or 4
    self.padding = config.padding or { top = 0, right = 0, bottom = 0, left = 0 }
    self.align_items = config.align_items or "start"  -- start, center, end, stretch
    self.justify_content = config.justify_content or "start"  -- start, center, end, space_between, space_around, space_evenly

    self.children = {}
    self.expand = {}  -- 记录哪些子元素应该扩展

    return self
end

-- 添加子元素
function BoxLayout:add(child, options)
    options = options or {}
    table.insert(self.children, child)

    self.expand[child] = {
        expand = options.expand or false,
        fill = options.fill or false,
        ratio = options.ratio or 1,
        min_size = options.min_size,
        max_size = options.max_size,
    }

    return self
end

-- 移除子元素
function BoxLayout:remove(child)
    for i, c in ipairs(self.children) do
        if c == child then
            table.remove(self.children, i)
            self.expand[child] = nil
            return true
        end
    end
    return false
end

-- 布局计算
function BoxLayout:layout(container_width, container_height)
    if #self.children == 0 then
        return {}
    end

    local x, y = self.padding.left, self.padding.top
    local available_width = container_width - self.padding.left - self.padding.right
    local available_height = container_height - self.padding.top - self.padding.bottom

    local layouts = {}

    if self.direction == DIRECTION.HORIZONTAL then
        layouts = self:_layout_horizontal(x, y, available_width, available_height)
    else
        layouts = self:_layout_vertical(x, y, available_width, available_height)
    end

    return layouts
end

-- 水平布局
function BoxLayout:_layout_horizontal(x, y, width, height)
    local layouts = {}

    -- 计算固定和扩展子元素的尺寸
    local fixed_total = 0
    local expand_count = 0

    for _, child in ipairs(self.children) do
        local exp = self.expand[child]
        if exp.expand then
            expand_count = expand_count + exp.ratio
        else
            local child_size = self:_get_preferred_size(child)
            fixed_total = fixed_total + child_size.width
        end
    end

    -- 间距总宽度
    local spacing_total = (#self.children - 1) * self.spacing
    fixed_total = fixed_total + spacing_total

    -- 可用扩展空间
    local expand_space = math.max(0, width - fixed_total)

    local current_x = x

    for _, child in ipairs(self.children) do
        local exp = self.expand[child]
        local child_size = self:_get_preferred_size(child)

        local child_width = child_size.width
        local child_height = child_size.height

        if exp.expand then
            child_width = math.floor(expand_space * (exp.ratio / expand_count))
        end

        -- 限制尺寸
        if exp.min_size then
            child_width = math.max(child_width, exp.min_size)
        end
        if exp.max_size then
            child_width = math.min(child_width, exp.max_size)
        end

        -- 对齐
        local child_y = y
        if self.align_items == "center" then
            child_y = y + (height - child_height) / 2
        elseif self.align_items == "end" then
            child_y = y + height - child_height
        elseif self.align_items == "stretch" and not exp.expand then
            child_height = height
        end

        layouts[child] = {
            x = current_x,
            y = child_y,
            width = child_width,
            height = child_height,
        }

        current_x = current_x + child_width + self.spacing
    end

    return layouts
end

-- 垂直布局
function BoxLayout:_layout_vertical(x, y, width, height)
    local layouts = {}

    -- 计算固定和扩展子元素的尺寸
    local fixed_total = 0
    local expand_count = 0

    for _, child in ipairs(self.children) do
        local exp = self.expand[child]
        if exp.expand then
            expand_count = expand_count + exp.ratio
        else
            local child_size = self:_get_preferred_size(child)
            fixed_total = fixed_total + child_size.height
        end
    end

    -- 间距总高度
    local spacing_total = (#self.children - 1) * self.spacing
    fixed_total = fixed_total + spacing_total

    -- 可用扩展空间
    local expand_space = math.max(0, height - fixed_total)

    local current_y = y

    for _, child in ipairs(self.children) do
        local exp = self.expand[child]
        local child_size = self:_get_preferred_size(child)

        local child_width = child_size.width
        local child_height = child_size.height

        if exp.expand then
            child_height = math.floor(expand_space * (exp.ratio / expand_count))
        end

        -- 限制尺寸
        if exp.min_size then
            child_height = math.max(child_height, exp.min_size)
        end
        if exp.max_size then
            child_height = math.min(child_height, exp.max_size)
        end

        -- 对齐
        local child_x = x
        if self.align_items == "center" then
            child_x = x + (width - child_width) / 2
        elseif self.align_items == "end" then
            child_x = x + width - child_width
        elseif self.align_items == "stretch" and not exp.expand then
            child_width = width
        end

        layouts[child] = {
            x = child_x,
            y = current_y,
            width = child_width,
            height = child_height,
        }

        current_y = current_y + child_height + self.spacing
    end

    return layouts
end

-- 获取子元素首选尺寸
function BoxLayout:_get_preferred_size(child)
    if child.get_preferred_size then
        return child:get_preferred_size()
    end

    return {
        width = child.width or 100,
        height = child.height or 30,
    }
end

-- 设置间距
function BoxLayout:set_spacing(spacing)
    self.spacing = spacing
end

-- 设置内边距
function BoxLayout:set_padding(padding)
    self.padding = padding
end

-- 设置对齐方式
function BoxLayout:set_align_items(align)
    self.align_items = align
end

-- 获取首选尺寸
function BoxLayout:get_preferred_size()
    local width = 0
    local height = 0

    for _, child in ipairs(self.children) do
        local size = self:_get_preferred_size(child)

        if self.direction == DIRECTION.HORIZONTAL then
            width = width + size.width + self.spacing
            height = math.max(height, size.height)
        else
            width = math.max(width, size.width)
            height = height + size.height + self.spacing
        end
    end

    -- 减去最后一个间距
    if #self.children > 0 then
        if self.direction == DIRECTION.HORIZONTAL then
            width = width - self.spacing
        else
            height = height - self.spacing
        end
    end

    return {
        width = width + self.padding.left + self.padding.right,
        height = height + self.padding.top + self.padding.bottom,
    }
end

BoxLayout.DIRECTION = DIRECTION

return BoxLayout
