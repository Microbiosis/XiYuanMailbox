--[[
  xiyuan_widget/progress_bar.lua - 进度条组件

  提供进度显示 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local ProgressBar = setmetatable({}, { __index = Widget })
ProgressBar.__index = ProgressBar

-- 创建 ProgressBar 实例
function ProgressBar.new(options)
    local self = setmetatable(Widget.new(options), ProgressBar)

    options = options or {}

    -- 值
    self.min_value = options.min_value or 0
    self.max_value = options.max_value or 100
    self.value = options.value or 0

    -- 显示模式
    self.show_text = options.show_text ~= false
    self.text_format = options.text_format or "percent"  -- percent, value, custom

    -- 样式
    self.orientation = options.orientation or "horizontal"  -- horizontal, vertical
    self.indeterminate = options.indeterminate or false
    self.animation_offset = 0

    -- 颜色
    self.colors = {
        background = options.background or "#e0e0e0",
        fill = options.fill_color or "#194d7e",
        text = options.text_color or "#ffffff",
        indeterminate = options.indeterminate_color or "#2e8b8b",
    }

    return self
end

-- 设置值
function ProgressBar:set_value(value)
    self.value = math.max(self.min_value, math.min(self.max_value, value))
    self:invalidate()
end

-- 获取值
function ProgressBar:get_value()
    return self.value
end

-- 获取百分比
function ProgressBar:get_percent()
    local range = self.max_value - self.min_value
    if range == 0 then
        return 0
    end
    return (self.value - self.min_value) / range
end

-- 设置百分比
function ProgressBar:set_percent(percent)
    percent = math.max(0, math.min(1, percent))
    self.value = self.min_value + percent * (self.max_value - self.min_value)
    self:invalidate()
end

-- 增加
function ProgressBar:increment(delta)
    self:set_value(self.value + (delta or 1))
end

-- 重置
function ProgressBar:reset()
    self.value = self.min_value
    self:invalidate()
end

-- 获取首选尺寸
function ProgressBar:get_preferred_size()
    if self.orientation == "horizontal" then
        return {
            width = 200,
            height = 20,
        }
    else
        return {
            width = 20,
            height = 200,
        }
    end
end

-- 渲染自身
function ProgressBar:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 绘制边框
    context:draw_rect(0, 0, self.width, self.height, "#a0a0a0")

    -- 绘制进度
    local percent = self:get_percent()
    local fill_color = self.indeterminate and self.colors.indeterminate or self.colors.fill

    if self.orientation == "horizontal" then
        local fill_width = math.floor(percent * (self.width - 2))

        if self.indeterminate then
            -- 不确定模式动画
            local anim_width = math.floor(self.width / 3)
            local anim_x = math.floor(self.animation_offset * (self.width + anim_width)) - anim_width

            context:fill_rect(anim_x, 1, anim_width, self.height - 2, fill_color)
        else
            context:fill_rect(1, 1, fill_width, self.height - 2, fill_color)
        end

        -- 文本
        if self.show_text then
            local text = self:_get_display_text()
            local text_x = math.floor((self.width - #text * 8) / 2)
            local text_y = math.floor((self.height - 16) / 2)
            context:draw_text(text_x, text_y, text, self.colors.text)
        end
    else
        -- 垂直
        local fill_height = math.floor(percent * (self.height - 2))

        if self.indeterminate then
            local anim_height = math.floor(self.height / 3)
            local anim_y = math.floor(self.animation_offset * (self.height + anim_height)) - anim_height
            context:fill_rect(1, anim_y, self.width - 2, anim_height, fill_color)
        else
            context:fill_rect(1, self.height - fill_height - 1, self.width - 2, fill_height, fill_color)
        end
    end
end

-- 获取显示文本
function ProgressBar:_get_display_text()
    if self.text_format == "percent" then
        return string.format("%d%%", math.floor(self:get_percent() * 100))
    elseif self.text_format == "value" then
        return string.format("%d/%d", self.value, self.max_value)
    elseif type(self.text_format) == "function" then
        return self:text_format(self.value, self.min_value, self.max_value)
    else
        return self.text_format
    end
end

-- 工厂函数
function ProgressBar.progress_bar(options)
    return ProgressBar.new(options)
end

return ProgressBar
