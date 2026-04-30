--[[
  xiyuan_desktop/layout/scroll_view.lua - ScrollView 滚动视图

  带滚动条的视图容器
]]

local ScrollView = {}
ScrollView.__index = ScrollView

-- 滚动条策略
local SCROLLBAR_POLICY = {
    AUTO = "auto",
    ALWAYS = "always",
    NEVER = "never",
}

-- 创建滚动视图
function ScrollView.new(config)
    local self = setmetatable({}, ScrollView)

    self.id = config.id or "scroll_view_" .. os.time()

    -- 尺寸
    self.x = config.x or 0
    self.y = config.y or 0
    self.width = config.width or 300
    self.height = config.height or 200
    self.min_width = config.min_width or 50
    self.min_height = config.min_height or 50

    -- 滚动条策略
    self.horizontal_scrollbar = config.horizontal_scrollbar or SCROLLBAR_POLICY.AUTO
    self.vertical_scrollbar = config.vertical_scrollbar or SCROLLBAR_POLICY.AUTO

    -- 滚动条宽度
    self.scrollbar_width = config.scrollbar_width or 12

    -- 内容尺寸
    self.content_width = config.content_width or 0
    self.content_height = config.content_height or 0

    -- 滚动位置
    self.scroll_x = 0
    self.scroll_y = 0

    -- 内容
    self.content = nil

    -- 回调
    self.on_scroll = config.on_scroll

    return self
end

-- 设置内容
function ScrollView:set_content(content)
    self.content = content

    if content then
        content.parent = self
        self:_update_content_size()
    end
end

-- 获取内容
function ScrollView:get_content()
    return self.content
end

-- 设置内容尺寸
function ScrollView:set_content_size(width, height)
    self.content_width = width
    self.content_height = height
end

-- 更新内容尺寸
function ScrollView:_update_content_size()
    if self.content and self.content.get_preferred_size then
        local size = self.content:get_preferred_size()
        self.content_width = size.width
        self.content_height = size.height
    end
end

-- 获取滚动位置
function ScrollView:get_scroll_position()
    return {
        x = self.scroll_x,
        y = self.scroll_y,
    }
end

-- 设置滚动位置
function ScrollView:set_scroll_position(x, y)
    local max_x = math.max(0, self.content_width - self:_get_viewport_width())
    local max_y = math.max(0, self.content_height - self:_get_viewport_height())

    self.scroll_x = math.max(0, math.min(max_x, x))
    self.scroll_y = math.max(0, math.min(max_y, y))

    if self.on_scroll then
        self.on_scroll(self, self.scroll_x, self.scroll_y)
    end
end

-- 滚动
function ScrollView:scroll(dx, dy)
    self:set_scroll_position(self.scroll_x + dx, self.scroll_y + dy)
end

-- 滚动到
function ScrollView:scroll_to(x, y, animate)
    self:set_scroll_position(x, y)
end

-- 滚动到底部
function ScrollView:scroll_to_bottom()
    self:set_scroll_position(self.scroll_x, self.content_height - self:_get_viewport_height())
end

-- 滚动到顶部
function ScrollView:scroll_to_top()
    self:set_scroll_position(self.scroll_x, 0)
end

-- 获取视口尺寸
function ScrollView:_get_viewport_width()
    local vw = self.width
    if self:_show_horizontal_scrollbar() then
        vw = vw - self.scrollbar_width
    end
    return vw
end

function ScrollView:_get_viewport_height()
    local vh = self.height
    if self:_show_vertical_scrollbar() then
        vh = vh - self.scrollbar_width
    end
    return vh
end

-- 是否显示滚动条
function ScrollView:_show_horizontal_scrollbar()
    if self.horizontal_scrollbar == SCROLLBAR_POLICY.ALWAYS then
        return true
    elseif self.horizontal_scrollbar == SCROLLBAR_POLICY.NEVER then
        return false
    end

    -- AUTO
    return self.content_width > self.width
end

function ScrollView:_show_vertical_scrollbar()
    if self.vertical_scrollbar == SCROLLBAR_POLICY.ALWAYS then
        return true
    elseif self.vertical_scrollbar == SCROLLBAR_POLICY.NEVER then
        return false
    end

    -- AUTO
    return self.content_height > self.height
end

-- 获取滚动比例
function ScrollView:get_scroll_ratio()
    local max_x = math.max(1, self.content_width - self:_get_viewport_width())
    local max_y = math.max(1, self.content_height - self:_get_viewport_height())

    return {
        x = self.scroll_x / max_x,
        y = self.scroll_y / max_y,
    }
end

-- 设置滚动比例
function ScrollView:set_scroll_ratio(ratio_x, ratio_y)
    local max_x = math.max(0, self.content_width - self:_get_viewport_width())
    local max_y = math.max(0, self.content_height - self:_get_viewport_height())

    self:set_scroll_position(max_x * ratio_x, max_y * ratio_y)
end

-- 鼠标滚轮处理
function ScrollView:handle_wheel(delta_x, delta_y)
    -- 根据 delta_y 滚动
    local scroll_amount = 50  -- 每滚动量

    if delta_y ~= 0 then
        self:set_scroll_position(
            self.scroll_x,
            self.scroll_y - delta_y * scroll_amount
        )
    end

    if delta_x ~= 0 then
        self:set_scroll_position(
            self.scroll_x - delta_x * scroll_amount,
            self.scroll_y
        )
    end
end

-- 获取首选尺寸
function ScrollView:get_preferred_size()
    if self.content and self.content.get_preferred_size then
        return self.content:get_preferred_size()
    end

    return {
        width = self.width,
        height = self.height,
    }
end

-- 布局内容
function ScrollView:layout()
    if not self.content then
        return
    end

    local layouts = {}

    if self.content.layout then
        local viewport_width = self:_get_viewport_width()
        local viewport_height = self:_get_viewport_height()

        layouts = self.content:layout(viewport_width, viewport_height)
    end

    return layouts
end

-- 获取内容布局
function ScrollView:get_content_bounds()
    local layouts = self:layout()

    if self.content and layouts[self.content] then
        local bounds = layouts[self.content]

        return {
            x = bounds.x - self.scroll_x,
            y = bounds.y - self.scroll_y,
            width = bounds.width,
            height = bounds.height,
        }
    end

    return {
        x = -self.scroll_x,
        y = -self.scroll_y,
        width = self.content_width,
        height = self.content_height,
    }
end

ScrollView.SCROLLBAR_POLICY = SCROLLBAR_POLICY

return ScrollView
