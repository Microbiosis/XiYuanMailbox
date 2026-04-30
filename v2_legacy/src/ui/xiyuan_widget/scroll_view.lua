--[[
  xiyuan_widget/scroll_view.lua - 滚动视图

  提供带滚动条的视图容器
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local ScrollView = setmetatable({}, { __index = Widget })
ScrollView.__index = ScrollView

-- 滚动条策略
ScrollView.SCROLLBAR_POLICY = {
    AUTO = "auto",       -- 需要时显示
    ALWAYS = "always",   -- 始终显示
    NEVER = "never",      -- 从不显示
}

-- 创建 ScrollView 实例
function ScrollView.new(options)
    local self = setmetatable(Widget.new(options), ScrollView)

    options = options or {}

    -- 内容
    self.content_widget = options.content or Widget.new()
    self.content_width = options.content_width or 0
    self.content_height = options.content_height or 0

    -- 滚动条
    self.horizontal_scrollbar_policy = options.horizontal_scrollbar_policy or ScrollView.SCROLLBAR_POLICY.AUTO
    self.vertical_scrollbar_policy = options.vertical_scrollbar_policy or ScrollView.SCROLLBAR_POLICY.AUTO
    self.scrollbar_width = options.scrollbar_width or 12

    -- 滚动位置
    self.scroll_x = 0
    self.scroll_y = 0

    -- 滚动条样式
    self.colors = {
        background = options.background or "#ffffff",
        scrollbar_bg = options.scrollbar_bg or "#f0f0f0",
        scrollbar = options.scrollbar_color or "#c0c0c0",
        scrollbar_hover = options.scrollbar_hover or "#a0a0a0",
        scrollbar_pressed = options.scrollbar_pressed or "#808080",
    }

    -- 滚动条状态
    self.horizontal_scrollbar_visible = false
    self.vertical_scrollbar_visible = false
    self.horizontal_scrollbar_hovered = false
    self.vertical_scrollbar_hovered = false
    self.scrollbar_dragging = false
    self.drag_start_x = 0
    self.drag_start_scroll_x = 0
    self.drag_start_y = 0
    self.drag_start_scroll_y = 0

    -- 添加内容
    self:add_child(self.content_widget)

    -- 初始化
    self:_update_scrollbar_visibility()

    return self
end

-- 设置内容部件
function ScrollView:set_content(widget)
    if self.content_widget and self.content_widget ~= widget then
        self:remove_child(self.content_widget)
    end

    self.content_widget = widget
    self:add_child(widget, 1)  -- 放在最前面
    self:_update_scrollbar_visibility()
    self:invalidate()
end

-- 获取内容部件
function ScrollView:get_content()
    return self.content_widget
end

-- 设置内容尺寸
function ScrollView:set_content_size(width, height)
    self.content_width = width
    self.content_height = height
    self:_update_scrollbar_visibility()
    self:invalidate()
end

-- 获取内容尺寸
function ScrollView:get_content_size()
    if self.content_widget then
        local size = self.content_widget:get_preferred_size()
        return size.width, size.height
    end
    return self.content_width, self.content_height
end

-- 设置滚动位置
function ScrollView:set_scroll_position(x, y)
    self.scroll_x = x
    self.scroll_y = y
    self:_clamp_scroll()
    self:invalidate()
end

-- 获取滚动位置
function ScrollView:get_scroll_position()
    return self.scroll_x, self.scroll_y
end

-- 滚动
function ScrollView:scroll(delta_x, delta_y)
    self.scroll_x = self.scroll_x + delta_x
    self.scroll_y = self.scroll_y + delta_y
    self:_clamp_scroll()
    self:invalidate()
end

-- 滚动到
function ScrollView:scroll_to(x, y)
    self.scroll_x = x
    self.scroll_y = y
    self:_clamp_scroll()
    self:invalidate()
end

-- 滚动到内容底部
function ScrollView:scroll_to_bottom()
    local _, content_h = self:get_content_size()
    self.scroll_y = math.max(0, content_h - self:_get_viewport_height())
    self:invalidate()
end

-- 滚动到内容顶部
function ScrollView:scroll_to_top()
    self.scroll_y = 0
    self:invalidate()
end

-- 获取视口尺寸
function ScrollView:_get_viewport_width()
    local w = self.width
    if self.vertical_scrollbar_visible then
        w = w - self.scrollbar_width
    end
    return w
end

function ScrollView:_get_viewport_height()
    local h = self.height
    if self.horizontal_scrollbar_visible then
        h = h - self.scrollbar_width
    end
    return h
end

-- 限制滚动范围
function ScrollView:_clamp_scroll()
    local content_w, content_h = self:get_content_size()
    local viewport_w = self:_get_viewport_width()
    local viewport_h = self:_get_viewport_height()

    self.scroll_x = math.max(0, math.min(self.scroll_x, math.max(0, content_w - viewport_w)))
    self.scroll_y = math.max(0, math.min(self.scroll_y, math.max(0, content_h - viewport_h)))
end

-- 更新滚动条可见性
function ScrollView:_update_scrollbar_visibility()
    local content_w, content_h = self:get_content_size()
    local viewport_w = self.width
    local viewport_h = self.height

    if self.horizontal_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.ALWAYS then
        self.horizontal_scrollbar_visible = true
    elseif self.horizontal_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.NEVER then
        self.horizontal_scrollbar_visible = false
    else  -- AUTO
        self.horizontal_scrollbar_visible = content_w > viewport_w
    end

    if self.vertical_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.ALWAYS then
        self.vertical_scrollbar_visible = true
    elseif self.vertical_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.NEVER then
        self.vertical_scrollbar_visible = false
    else  -- AUTO
        self.vertical_scrollbar_visible = content_h > viewport_h
    end

    -- 如果水平滚动条显示，可能需要显示垂直滚动条
    if self.horizontal_scrollbar_visible then
        viewport_h = viewport_h - self.scrollbar_width
        if self.vertical_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.AUTO then
            self.vertical_scrollbar_visible = content_h > viewport_h
        end
    end

    -- 如果垂直滚动条显示，可能需要显示水平滚动条
    if self.vertical_scrollbar_visible then
        viewport_w = viewport_w - self.scrollbar_width
        if self.horizontal_scrollbar_policy == ScrollView.SCROLLBAR_POLICY.AUTO then
            self.horizontal_scrollbar_visible = content_w > viewport_w
        end
    end
end

-- 滚轮
function ScrollView:on_wheel(x, y, delta)
    local scroll_amount = 20

    if math.abs(delta.x) > math.abs(delta.y) then
        self.scroll_x = self.scroll_x - delta.x * scroll_amount
    else
        self.scroll_y = self.scroll_y - delta.y * scroll_amount
    end

    self:_clamp_scroll()
    self:invalidate()
    return true
end

-- 获取点击位置是否在滚动条上
function ScrollView:_get_scrollbar_at(x, y)
    local rel_x = x - self.x
    local rel_y = y - self.y

    -- 垂直滚动条
    if self.vertical_scrollbar_visible then
        local sb_x = self.width - self.scrollbar_width
        if rel_x >= sb_x and rel_x < self.width then
            return "vertical", rel_y
        end
    end

    -- 水平滚动条
    if self.horizontal_scrollbar_visible then
        local sb_y = self.height - self.scrollbar_width
        if rel_y >= sb_y and rel_y < self.height then
            return "horizontal", rel_x
        end
    end

    return nil, 0
end

-- 鼠标按下
function ScrollView:on_mouse_down(x, y, button)
    if button == 1 then
        local sb_type, sb_pos = self:_get_scrollbar_at(x, y)

        if sb_type == "vertical" then
            self.scrollbar_dragging = true
            self.drag_start_y = sb_pos
            self.drag_start_scroll_y = self.scroll_y
            return true
        elseif sb_type == "horizontal" then
            self.scrollbar_dragging = true
            self.drag_start_x = sb_pos
            self.drag_start_scroll_x = self.scroll_x
            return true
        end
    end

    return false
end

-- 鼠标移动
function ScrollView:on_mouse_move(x, y, button)
    local rel_x = x - self.x
    local rel_y = y - self.y

    -- 更新悬停状态
    local old_h_hovered = self.horizontal_scrollbar_hovered
    local old_v_hovered = self.vertical_scrollbar_hovered

    self.horizontal_scrollbar_hovered = false
    self.vertical_scrollbar_hovered = false

    if self.horizontal_scrollbar_visible then
        local sb_y = self.height - self.scrollbar_width
        if rel_y >= sb_y and rel_x < self.width - (self.vertical_scrollbar_visible and self.scrollbar_width or 0) then
            self.horizontal_scrollbar_hovered = true
        end
    end

    if self.vertical_scrollbar_visible then
        local sb_x = self.width - self.scrollbar_width
        if rel_x >= sb_x and rel_y < self.height - (self.horizontal_scrollbar_visible and self.scrollbar_width or 0) then
            self.vertical_scrollbar_hovered = true
        end
    end

    if old_h_hovered ~= self.horizontal_scrollbar_hovered or old_v_hovered ~= self.vertical_scrollbar_hovered then
        self:invalidate()
    end

    -- 滚动条拖拽
    if self.scrollbar_dragging then
        if self.scrollbar_dragging == "vertical" then
            local content_w, content_h = self:get_content_size()
            local viewport_h = self:_get_viewport_height()
            local thumb_height = math.max(20, viewport_h * viewport_h / content_h)
            local max_scroll = content_h - viewport_h
            local sb_y = self.height - self.scrollbar_width
            local thumb_y = sb_y + (self.scroll_y / max_scroll) * (viewport_h - thumb_height)

            local delta = sb_pos - (rel_y - sb_y)
            if delta < thumb_y then
                self.scroll_y = self.scroll_y - viewport_h
            else
                self.scroll_y = self.scroll_y + viewport_h
            end
        elseif self.scrollbar_dragging == "horizontal" then
            local content_w, content_h = self:get_content_size()
            local viewport_w = self:_get_viewport_width()
            local thumb_width = math.max(20, viewport_w * viewport_w / content_w)
            local max_scroll = content_w - viewport_w
            local sb_x = self.width - self.scrollbar_width
            local thumb_x = sb_x + (self.scroll_x / max_scroll) * (viewport_w - thumb_width)

            local delta = sb_pos - (rel_x - sb_x)
            if delta < thumb_x then
                self.scroll_x = self.scroll_x - viewport_w
            else
                self.scroll_x = self.scroll_x + viewport_w
            end
        end

        self:_clamp_scroll()
        self:invalidate()
        return true
    end

    return false
end

-- 鼠标释放
function ScrollView:on_mouse_up(x, y, button)
    self.scrollbar_dragging = false
    return false
end

-- 渲染自身
function ScrollView:_render_self(context)
    -- 裁剪区域
    context:push_clip(0, 0, self.width, self.height)

    -- 绘制背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 绘制内容
    if self.content_widget then
        context:save()
        context:translate(-self.scroll_x, -self.scroll_y)
        self.content_widget:render(context)
        context:restore()
    end

    context:pop_clip()

    -- 绘制滚动条
    self:_render_scrollbars(context)
end

-- 渲染滚动条
function ScrollView:_render_scrollbars(context)
    local content_w, content_h = self:get_content_size()
    local viewport_w = self:_get_viewport_width()
    local viewport_h = self:_get_viewport_height()

    -- 垂直滚动条
    if self.vertical_scrollbar_visible then
        local sb_x = self.width - self.scrollbar_width
        local sb_height = self.height
        if self.horizontal_scrollbar_visible then
            sb_height = sb_height - self.scrollbar_width
        end

        -- 滚动条轨道
        context:fill_rect(sb_x, 0, self.scrollbar_width, sb_height, self.colors.scrollbar_bg)

        -- 滚动条滑块
        local thumb_height = math.max(20, sb_height * viewport_h / content_h)
        local thumb_y = (self.scroll_y / (content_h - viewport_h)) * (sb_height - thumb_height)

        local thumb_color = self.vertical_scrollbar_hovered and self.colors.scrollbar_hover or self.colors.scrollbar
        context:fill_rect(sb_x + 2, thumb_y, self.scrollbar_width - 4, thumb_height, thumb_color)
    end

    -- 水平滚动条
    if self.horizontal_scrollbar_visible then
        local sb_y = self.height - self.scrollbar_width
        local sb_width = self.width
        if self.vertical_scrollbar_visible then
            sb_width = sb_width - self.scrollbar_width
        end

        -- 滚动条轨道
        context:fill_rect(0, sb_y, sb_width, self.scrollbar_width, self.colors.scrollbar_bg)

        -- 滚动条滑块
        local thumb_width = math.max(20, sb_width * viewport_w / content_w)
        local thumb_x = (self.scroll_x / (content_w - viewport_w)) * (sb_width - thumb_width)

        local thumb_color = self.horizontal_scrollbar_hovered and self.colors.scrollbar_hover or self.colors.scrollbar
        context:fill_rect(thumb_x, sb_y + 2, thumb_width, self.scrollbar_width - 4, thumb_color)
    end
end

-- 工厂函数
function ScrollView.scroll_view(options)
    return ScrollView.new(options)
end

return ScrollView
