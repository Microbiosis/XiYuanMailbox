--[[
  xiyuan_widget/box_layout.lua - 盒子布局

  提供水平和垂直布局容器
]]

local Widget = require("src.ui.xiyuan_widget.widget")

-- Box 布局方向
local DIRECTION = {
    HORIZONTAL = "horizontal",
    VERTICAL = "vertical",
}

-- Box 对齐
local ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    STRETCH = "stretch",
}

-- 分配模式
local PACK = {
    START = "start",
    END = "end",
    FILL = "fill",
    EXPAND = "expand",
}

-- BoxLayout 类
local BoxLayout = setmetatable({}, { __index = Widget })
BoxLayout.__index = BoxLayout

function BoxLayout.new(options)
    local self = setmetatable(Widget.new(options), BoxLayout)

    options = options or {}

    self.direction = options.direction or DIRECTION.VERTICAL
    self.spacing = options.spacing or 0
    self.padding = options.padding or 0
    self.align_items = options.align_items or ALIGN.STRETCH
    self.justify_content = options.justify_content or ALIGN.STRETCH

    -- 子项配置
    self.child_options = {}

    return self
end

-- 添加子项
function BoxLayout:add(child, options)
    options = options or {}

    self.child_options[child] = {
        expand = options.expand or false,
        fill = options.fill or false,
        ratio = options.ratio or nil,
        min_size = options.min_size or 0,
        max_size = options.max_size or math.huge,
        align = options.align or ALIGN.STRETCH,
    }

    Widget.add_child(self, child)
    return self
end

-- 移除子项
function BoxLayout:remove(child)
    self.child_options[child] = nil
    Widget.remove_child(self, child)
    return self
end

-- 获取首选尺寸
function BoxLayout:get_preferred_size()
    local total_width = 0
    local total_height = 0
    local max_width = 0
    local max_height = 0

    local is_horizontal = (self.direction == DIRECTION.HORIZONTAL)

    for _, child in ipairs(self.children) do
        if child:is_visible() then
            local size = child:get_preferred_size()

            if is_horizontal then
                total_width = total_width + size.width
                max_height = math.max(max_height, size.height)
            else
                total_height = total_height + size.height
                max_width = math.max(max_width, size.width)
            end
        end
    end

    -- 添加间距和内边距
    if is_horizontal then
        total_width = total_width + (#self.children - 1) * self.spacing + 2 * self.padding
        total_height = max_height + 2 * self.padding
    else
        total_height = total_height + (#self.children - 1) * self.spacing + 2 * self.padding
        total_width = max_width + 2 * self.padding
    end

    return {
        width = math.max(total_width, self.min_width or 0),
        height = math.max(total_height, self.min_height or 0),
    }
end

-- 布局
function BoxLayout:layout()
    if #self.children == 0 then
        return
    end

    local is_horizontal = (self.direction == DIRECTION.HORIZONTAL)

    local available_size
    local total_preferred = 0
    local expanding_children = 0
    local expand_ratio_sum = 0

    -- 第一步：计算可用空间
    if is_horizontal then
        available_size = self.width - 2 * self.padding - (#self.children - 1) * self.spacing

        for _, child in ipairs(self.children) do
            if child:is_visible() then
                local size = child:get_preferred_size()
                local opts = self.child_options[child] or {}

                total_preferred = total_preferred + size.width

                if opts.expand then
                    expanding_children = expanding_children + 1
                    expand_ratio_sum = expand_ratio_sum + (opts.ratio or 1)
                end
            end
        end
    else
        available_size = self.height - 2 * self.padding - (#self.children - 1) * self.spacing

        for _, child in ipairs(self.children) do
            if child:is_visible() then
                local size = child:get_preferred_size()
                local opts = self.child_options[child] or {}

                total_preferred = total_preferred + size.height

                if opts.expand then
                    expanding_children = expanding_children + 1
                    expand_ratio_sum = expand_ratio_sum + (opts.ratio or 1)
                end
            end
        end
    end

    -- 第二步：分配空间
    local child_x = self.padding
    local child_y = self.padding

    for _, child in ipairs(self.children) do
        if child:is_visible() then
            local opts = self.child_options[child] or {}
            local size = child:get_preferred_size()

            local child_width, child_height

            if is_horizontal then
                if opts.expand then
                    local extra_space = math.max(0, available_size - total_preferred)
                    child_width = size.width + extra_space * (opts.ratio or 1) / expand_ratio_sum
                else
                    child_width = size.width
                end

                child_width = math.max(opts.min_size, math.min(opts.max_size, child_width))
                child_height = opts.fill and (self.height - 2 * self.padding) or size.height

                -- 垂直对齐
                if opts.align == ALIGN.CENTER then
                    child_y = self.padding + (self.height - 2 * self.padding - child_height) / 2
                elseif opts.align == ALIGN.END then
                    child_y = self.height - self.padding - child_height
                else
                    child_y = self.padding
                end

                child:set_bounds({
                    x = child_x,
                    y = child_y,
                    width = child_width,
                    height = child_height,
                })

                child_x = child_x + child_width + self.spacing
            else
                if opts.expand then
                    local extra_space = math.max(0, available_size - total_preferred)
                    child_height = size.height + extra_space * (opts.ratio or 1) / expand_ratio_sum
                else
                    child_height = size.height
                end

                child_height = math.max(opts.min_size, math.min(opts.max_size, child_height))
                child_width = opts.fill and (self.width - 2 * self.padding) or size.width

                -- 水平对齐
                if opts.align == ALIGN.CENTER then
                    child_x = self.padding + (self.width - 2 * self.padding - child_width) / 2
                elseif opts.align == ALIGN.END then
                    child_x = self.width - self.padding - child_width
                else
                    child_x = self.padding
                end

                child:set_bounds({
                    x = child_x,
                    y = child_y,
                    width = child_width,
                    height = child_height,
                })

                child_y = child_y + child_height + self.spacing
            end
        end
    end
end

-- VBox 类
local VBox = setmetatable({}, { __index = BoxLayout })
VBox.__index = VBox

function VBox.new(options)
    options = options or {}
    options.direction = DIRECTION.VERTICAL
    return setmetatable(BoxLayout.new(options), VBox)
end

-- HBox 类
local HBox = setmetatable({}, { __index = BoxLayout })
HBox.__index = HBox

function HBox.new(options)
    options = options or {}
    options.direction = DIRECTION.HORIZONTAL
    return setmetatable(BoxLayout.new(options), HBox)
end

-- 工厂函数
function BoxLayout.vbox(options)
    return VBox.new(options)
end

function BoxLayout.hbox(options)
    return HBox.new(options)
end

-- 导出
BoxLayout.DIRECTION = DIRECTION
BoxLayout.ALIGN = ALIGN
BoxLayout.PACK = PACK
BoxLayout.BoxLayout = BoxLayout
BoxLayout.VBox = VBox
BoxLayout.HBox = HBox

return BoxLayout
