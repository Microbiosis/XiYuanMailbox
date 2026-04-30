--[[
  xiyuan_widget/widget.lua - UI 组件基类

  提供所有桌面 UI 组件的公共基类
]]

local Widget = {}
Widget.__index = Widget

-- Widget 状态
Widget.STATE = {
    NORMAL = "normal",
    HOVERED = "hovered",
    FOCUSED = "focused",
    PRESSED = "pressed",
    DISABLED = "disabled",
}

-- Widget 边框样式
Widget.BORDER = {
    NONE = "none",
    SOLID = "solid",
    DOUBLE = "double",
    ROUND = "round",
}

-- Widget 对齐方式
Widget.ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    STRETCH = "stretch",
}

-- 创建 Widget 实例
function Widget.new(options)
    local self = setmetatable({}, Widget)

    options = options or {}

    -- 标识符
    self.id = options.id or Widget._generate_id()

    -- 位置和尺寸
    self.x = options.x or 0
    self.y = options.y or 0
    self.width = options.width or 100
    self.height = options.height or 30

    -- 最小/最大尺寸
    self.min_width = options.min_width or 0
    self.min_height = options.min_height or 0
    self.max_width = options.max_width or math.huge
    self.max_height = options.max_height or math.huge

    -- 样式
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false
    self.focusable = options.focusable or false
    self.tooltip = options.tooltip or nil

    -- 状态
    self.state = Widget.STATE.NORMAL
    self.border = options.border or Widget.BORDER.SOLID
    self.padding = options.padding or 0

    -- 颜色
    self.colors = {
        background = options.background or "default",
        foreground = options.foreground or "default",
        border = options.border_color or "default",
        text = options.text_color or "default",
        hover = options.hover_color or "default",
        focus = options.focus_color or "default",
        disabled = options.disabled_color or "default",
    }

    -- 布局约束
    self.margin = options.margin or { top = 0, right = 0, bottom = 0, left = 0 }
    self.flex_grow = options.flex_grow or 0
    self.flex_shrink = options.flex_shrink or 1
    self.align_self = options.align_self or Widget.ALIGN.STRETCH

    -- 变换
    self.rotation = options.rotation or 0
    self.scale_x = options.scale_x or 1
    self.scale_y = options.scale_y or 1
    self.opacity = options.opacity or 1

    -- 变换矩阵
    self.transform = nil

    -- 父组件
    self.parent = nil

    -- 子组件
    self.children = {}

    -- 事件回调
    self.callbacks = {}

    -- 样式规则
    self.style_rules = {}

    return self
end

-- 生成唯一 ID
function Widget._generate_id()
    Widget._id_counter = (Widget._id_counter or 0) + 1
    return "widget_" .. Widget._id_counter
end

-- 获取边界
function Widget:get_bounds()
    return {
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
    }
end

-- 设置边界
function Widget:set_bounds(bounds)
    if bounds.x then self.x = bounds.x end
    if bounds.y then self.y = bounds.y end
    if bounds.width then self.width = bounds.width end
    if bounds.height then self.height = bounds.height end
    self:on_resize()
end

-- 设置位置
function Widget:set_position(x, y)
    self.x = x
    self.y = y
    self:on_move()
end

-- 设置尺寸
function Widget:set_size(width, height)
    self.width = width
    self.height = height
    self:on_resize()
end

-- 获取首选尺寸
function Widget:get_preferred_size()
    return {
        width = self.min_width,
        height = self.min_height,
    }
end

-- 添加子组件
function Widget:add_child(child)
    if child.parent then
        child.parent:remove_child(child)
    end

    table.insert(self.children, child)
    child.parent = self
    child:on_attached()
end

-- 移除子组件
function Widget:remove_child(child)
    for i, c in ipairs(self.children) do
        if c == child then
            table.remove(self.children, i)
            child.parent = nil
            child:on_detached()
            return true
        end
    end
    return false
end

-- 获取子组件
function Widget:get_child(index)
    return self.children[index]
end

-- 获取子组件数量
function Widget:get_child_count()
    return #self.children
end

-- 清空子组件
function Widget:clear_children()
    for _, child in ipairs(self.children) do
        child.parent = nil
        child:on_detached()
    end
    self.children = {}
end

-- 查找子组件
function Widget:find_child(predicate)
    for _, child in ipairs(self.children) do
        if predicate(child) then
            return child
        end
    end
    return nil
end

-- 查找所有子组件
function Widget:find_children(predicate)
    local results = {}
    for _, child in ipairs(self.children) do
        if predicate(child) then
            table.insert(results, child)
        end
    end
    return results
end

-- 包含点
function Widget:contains_point(x, y)
    return x >= self.x and x < self.x + self.width and
           y >= self.y and y < self.y + self.height
end

-- 设置可见性
function Widget:set_visible(visible)
    self.visible = visible
    self:invalidate()
end

-- 获取可见性
function Widget:is_visible()
    if not self.visible then
        return false
    end
    if self.parent then
        return self.parent:is_visible()
    end
    return true
end

-- 设置启用状态
function Widget:set_enabled(enabled)
    self.enabled = enabled
    if not enabled then
        self.state = Widget.STATE.DISABLED
    else
        self.state = Widget.STATE.NORMAL
    end
    self:invalidate()
end

-- 获取启用状态
function Widget:is_enabled()
    if not self.enabled then
        return false
    end
    if self.parent then
        return self.parent:is_enabled()
    end
    return true
end

-- 设置焦点
function Widget:set_focused(focused)
    if focused then
        self.state = Widget.STATE.FOCUSED
    else
        self.state = Widget.STATE.NORMAL
    end
    self:invalidate()
    self:on_focus_changed(focused)
end

-- 是否可获得焦点
function Widget:can_focus()
    return self.focusable and self:is_visible() and self:is_enabled()
end

-- 获取焦点状态
function Widget:is_focused()
    return self.state == Widget.STATE.FOCUSED
end

-- 获取鼠标悬停状态
function Widget:is_hovered()
    return self.state == Widget.STATE.HOVERED
end

-- 设置鼠标悬停
function Widget:set_hovered(hovered)
    if self.state == Widget.STATE.DISABLED then
        return
    end
    if hovered then
        self.state = Widget.STATE.HOVERED
    else
        self.state = Widget.STATE.NORMAL
    end
    self:invalidate()
end

-- 事件处理

-- 鼠标进入
function Widget:on_mouse_enter()
    if self.state ~= Widget.STATE.DISABLED then
        self:set_hovered(true)
    end
    return true
end

-- 鼠标离开
function Widget:on_mouse_leave()
    self:set_hovered(false)
    return true
end

-- 鼠标移动
function Widget:on_mouse_move(x, y, button)
    -- 传递给子组件
    for _, child in ipairs(self.children) do
        if child:contains_point(x, y) then
            if not child:is_hovered() then
                child:on_mouse_enter()
            end
            return child:on_mouse_move(x, y, button)
        end
    end
    return false
end

-- 鼠标按下
function Widget:on_mouse_down(x, y, button)
    for _, child in ipairs(self.children) do
        if child:contains_point(x, y) and child:is_visible() then
            return child:on_mouse_down(x, y, button)
        end
    end
    return false
end

-- 鼠标释放
function Widget:on_mouse_up(x, y, button)
    for _, child in ipairs(self.children) do
        if child:contains_point(x, y) and child:is_visible() then
            return child:on_mouse_up(x, y, button)
        end
    end
    return false
end

-- 鼠标点击
function Widget:on_click(x, y, button)
    -- 检查双击
    if self:_is_double_click(x, y, button) then
        return self:on_double_click(x, y, button)
    end
    return self:on_single_click(x, y, button)
end

function Widget:on_single_click(x, y, button)
    self:emit("click", x, y, button)
    return true
end

function Widget:on_double_click(x, y, button)
    self:emit("double_click", x, y, button)
    return true
end

function Widget:_is_double_click(x, y, button)
    local now = os.clock()
    local last = self._last_click or {}

    if last.time and (now - last.time) < 0.3 and
       last.x == x and last.y == y and last.button == button then
        return true
    end

    self._last_click = { time = now, x = x, y = y, button = button }
    return false
end

-- 键盘按下
function Widget:on_key_down(key, modifiers)
    -- 传递给子组件
    for _, child in ipairs(self.children) do
        if child:is_visible() and child:is_enabled() then
            if child:on_key_down(key, modifiers) then
                return true
            end
        end
    end
    return false
end

-- 键盘释放
function Widget:on_key_up(key, modifiers)
    for _, child in ipairs(self.children) do
        if child:is_visible() and child:is_enabled() then
            if child:on_key_up(key, modifiers) then
                return true
            end
        end
    end
    return false
end

-- 文本输入
function Widget:on_text_input(text)
    for _, child in ipairs(self.children) do
        if child:is_visible() and child:is_enabled() then
            if child:on_text_input(text) then
                return true
            end
        end
    end
    return false
end

-- 滚轮
function Widget:on_wheel(x, y, delta)
    for _, child in ipairs(self.children) do
        if child:is_visible() and child:contains_point(x, y) then
            if child:on_wheel(x, y, delta) then
                return true
            end
        end
    end
    return false
end

-- 获得焦点事件
function Widget:on_focus()
    self.state = Widget.STATE.FOCUSED
    self:invalidate()
    self:emit("focus")
end

-- 失去焦点事件
function Widget:on_blur()
    self.state = Widget.STATE.NORMAL
    self:invalidate()
    self:emit("blur")
end

-- 焦点变化
function Widget:on_focus_changed(focused)
    self:emit("focus_changed", focused)
end

-- 移动事件
function Widget:on_move()
    self:emit("move", self.x, self.y)
end

-- 调整大小事件
function Widget:on_resize()
    self:emit("resize", self.width, self.height)
end

-- 附加事件
function Widget:on_attached()
    self:emit("attached")
end

-- 分离事件
function Widget:on_detached()
    self:emit("detached")
end

-- 使失效（需要重绘）
function Widget:invalidate()
    -- 标记父组件需要重绘
    if self.parent then
        self.parent:invalidate()
    end
    self._invalidated = true
end

-- 使有效（已重绘）
function Widget:validate()
    self._invalidated = false
end

-- 是否需要重绘
function Widget:is_invalidated()
    return self._invalidated or false
end

-- 渲染
function Widget:render(context)
    if not self:is_visible() then
        return
    end

    context:save()

    -- 应用变换
    if self.rotation ~= 0 or self.scale_x ~= 1 or self.scale_y ~= 1 then
        context:translate(self.x + self.width / 2, self.y + self.height / 2)
        context:rotate(self.rotation)
        context:scale(self.scale_x, self.scale_y)
        context:translate(-self.width / 2, -self.height / 2)
    else
        context:translate(self.x, self.y)
    end

    -- 应用透明度
    if self.opacity < 1 then
        context:set_opacity(self.opacity)
    end

    -- 渲染自身
    self:_render_self(context)

    -- 渲染子组件
    for _, child in ipairs(self.children) do
        child:render(context)
    end

    context:restore()
end

-- 渲染自身（子类重写）
function Widget:_render_self(context)
    -- 默认背景
    local bg_color = self:_get_state_color("background")
    context:fill_rect(0, 0, self.width, self.height, bg_color)

    -- 默认边框
    if self.border ~= Widget.BORDER.NONE then
        local border_color = self:_get_state_color("border")
        context:draw_rect(0, 0, self.width, self.height, border_color, self.border)
    end
end

-- 获取状态颜色
function Widget:_get_state_color(color_type)
    local color = self.colors[color_type] or "default"

    if color == "default" then
        if self.state == Widget.STATE.DISABLED then
            return self.colors.disabled
        elseif self.state == Widget.STATE.HOVERED then
            return self.colors.hover
        elseif self.state == Widget.STATE.FOCUSED then
            return self.colors.focus
        else
            return color_type == "background" and "#ffffff" or "#000000"
        end
    end

    return color
end

-- 事件系统

-- 注册回调
function Widget:on(event, callback)
    if not self.callbacks[event] then
        self.callbacks[event] = {}
    end
    table.insert(self.callbacks[event], callback)
    return self
end

-- 注销回调
function Widget:off(event, callback)
    if self.callbacks[event] then
        if callback then
            for i, cb in ipairs(self.callbacks[event]) do
                if cb == callback then
                    table.remove(self.callbacks[event], i)
                    break
                end
            end
        else
            self.callbacks[event] = nil
        end
    end
    return self
end

-- 触发事件
function Widget:emit(event, ...)
    if self.callbacks[event] then
        for _, callback in ipairs(self.callbacks[event]) do
            local result = callback(self, ...)
            if result then
                return result
            end
        end
    end
    return false
end

-- 获取组件类型
function Widget:get_type()
    return "widget"
end

-- 序列化
function Widget:serialize()
    return {
        id = self.id,
        type = self:get_type(),
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
        visible = self.visible,
        enabled = self.enabled,
        children = self.children,
    }
end

-- 销毁
function Widget:destroy()
    -- 移除父组件引用
    if self.parent then
        self.parent:remove_child(self)
    end

    -- 销毁子组件
    for _, child in ipairs(self.children) do
        child:destroy()
    end
    self.children = {}

    -- 清空回调
    self.callbacks = {}

    self._destroyed = true
end

-- 是否已销毁
function Widget:is_destroyed()
    return self._destroyed or false
end

return Widget
