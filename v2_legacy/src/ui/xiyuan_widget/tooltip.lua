--[[
  xiyuan_widget/tooltip.lua - 工具提示组件

  提供鼠标悬停提示 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local Label = require("src.ui.xiyuan_widget.label")

local Tooltip = setmetatable({}, { __index = Widget })
Tooltip.__index = Tooltip

-- 位置
Tooltip.POSITION = {
    TOP = "top",
    BOTTOM = "bottom",
    LEFT = "left",
    RIGHT = "right",
}

-- 创建 Tooltip 实例
function Tooltip.new(options)
    local self = setmetatable(Widget.new(options), Tooltip)

    options = options or {}

    -- 内容
    self.text = options.text or ""
    self.widget = options.widget or nil

    -- 延迟
    self.show_delay = options.show_delay or 500  -- 毫秒
    self.hide_delay = options.hide_delay or 200

    -- 位置
    self.position = options.position or Tooltip.POSITION.TOP
    self.offset = options.offset or 10

    -- 样式
    self.colors = {
        background = options.background or "#ffffe0",
        border = options.border_color or "#808080",
        text = options.text_color or "#000000",
    }

    self.corner_radius = options.corner_radius or 4
    self.padding = options.padding or 6

    -- 状态
    self.is_visible = false
    self._show_timer = nil
    self._hide_timer = nil

    -- 创建标签
    self.label = Label.new({
        text = self.text,
        text_color = self.colors.text,
        word_wrap = true,
    })

    self:add_child(self.label)

    -- 调整大小
    self:_update_size()

    return self
end

-- 设置文本
function Tooltip:set_text(text)
    self.text = text
    self.label:set_text(text)
    self:_update_size()
    self:invalidate()
end

-- 获取文本
function Tooltip:get_text()
    return self.text
end

-- 更新大小
function Tooltip:_update_size()
    local size = self.label:get_preferred_size()
    self.width = size.width + 2 * self.padding
    self.height = size.height + 2 * self.padding
end

-- 显示
function Tooltip:show()
    if self._show_timer then
        -- 取消等待
        self._show_timer = nil
    end

    if not self.is_visible then
        self._show_timer = {
            start = os.clock(),
            delay = self.show_delay / 1000,
        }
    end
end

-- 隐藏
function Tooltip:hide()
    if self._show_timer then
        self._show_timer = nil
    end

    if self.is_visible then
        self.is_visible = false
        self:_on_hide()
    end
end

-- 更新位置
function Tooltip:update_position(target_x, target_y, target_width, target_height)
    if self.position == Tooltip.POSITION.TOP then
        self.x = target_x + math.floor((target_width - self.width) / 2)
        self.y = target_y - self.height - self.offset
    elseif self.position == Tooltip.POSITION.BOTTOM then
        self.x = target_x + math.floor((target_width - self.width) / 2)
        self.y = target_y + target_height + self.offset
    elseif self.position == Tooltip.POSITION.LEFT then
        self.x = target_x - self.width - self.offset
        self.y = target_y + math.floor((target_height - self.height) / 2)
    elseif self.position == Tooltip.POSITION.RIGHT then
        self.x = target_x + target_width + self.offset
        self.y = target_y + math.floor((target_height - self.height) / 2)
    end

    -- 确保在屏幕内
    self.x = math.max(0, self.x)
    self.y = math.max(0, self.y)
end

-- 更新
function Tooltip:update()
    if self._show_timer then
        local elapsed = os.clock() - self._show_timer.start
        if elapsed >= self._show_timer.delay then
            self.is_visible = true
            self._show_timer = nil
            self:_on_show()
        end
    end
end

-- 显示回调
function Tooltip:_on_show()
    self:emit("show")
end

-- 隐藏回调
function Tooltip:_on_hide()
    self:emit("hide")
end

-- 渲染自身
function Tooltip:_render_self(context)
    -- 背景
    context:fill_rounded_rect(0, 0, self.width, self.height, self.corner_radius, self.colors.background)

    -- 边框
    context:draw_rounded_rect(0, 0, self.width, self.height, self.corner_radius, self.colors.border)

    -- 调整标签位置
    self.label:set_bounds({
        x = self.padding,
        y = self.padding,
        width = self.width - 2 * self.padding,
        height = self.height - 2 * self.padding,
    })
end

-- 工厂函数
function Tooltip.tooltip(options)
    return Tooltip.new(options)
end

-- TooltipManager 类
local TooltipManager = {}
TooltipManager.__index = TooltipManager

function TooltipManager.new()
    local self = setmetatable({}, TooltipManager)
    self.tooltips = {}
    self.current_tooltip = nil
    return self
end

function TooltipManager:register(target, tooltip)
    self.tooltips[target] = tooltip
end

function TooltipManager:unregister(target)
    self.tooltips[target] = nil
end

function TooltipManager:show(target)
    local tooltip = self.tooltips[target]
    if tooltip then
        tooltip:show()
        self.current_tooltip = tooltip
    end
end

function TooltipManager:hide(target)
    local tooltip = self.tooltips[target]
    if tooltip then
        tooltip:hide()
        if self.current_tooltip == tooltip then
            self.current_tooltip = nil
        end
    end
end

function TooltipManager:update()
    for _, tooltip in pairs(self.tooltips) do
        tooltip:update()
    end
end

Tooltip.TooltipManager = TooltipManager

return Tooltip
