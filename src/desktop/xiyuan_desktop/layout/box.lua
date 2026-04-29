---
--- 汐源邮箱桌面布局 - 基础布局
---

local xiyuan_desktop_layout = {}
local _M = xiyuan_desktop_layout

_M._VERSION = "2.0.0"

-- ============================================
-- 布局基类
-- ============================================

local BoxLayout = {}
BoxLayout.__index = BoxLayout

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, BoxLayout)

    -- 间距
    self.spacing = options.spacing or 0
    self.padding = options.padding or {left = 0, right = 0, top = 0, bottom = 0}

    -- 对齐
    self.halign = options.halign or "start"  -- start, center, end, fill
    self.valign = options.valign or "start"  -- start, center, end, fill

    -- 子元素
    self.children = {}

    -- 尺寸
    self.width = options.width or "fill"
    self.height = options.height or "fill"

    -- 最小尺寸
    self.min_width = options.min_width or 0
    self.min_height = options.min_height or 0

    -- 实际尺寸（运行时）
    self._width = 0
    self._height = 0
    self._x = 0
    self._y = 0

    -- 父元素
    self.parent = nil

    -- 主题
    self.theme = nil

    -- 可见性
    self.visible = true

    return self
end

-- ============================================
-- 子元素管理
-- ============================================

function BoxLayout:add(widget, options)
    options = options or {}

    widget.parent = self
    widget.layout_options = {
        expand = options.expand or false,
        fill = options.fill or false,
        align = options.align or "center",
        padding = options.padding or 0,
    }

    table.insert(self.children, widget)
    self:invalidate()

    return self
end

function BoxLayout:insert(widget, index, options)
    options = options or {}

    widget.parent = self
    widget.layout_options = {
        expand = options.expand or false,
        fill = options.fill or false,
        align = options.align or "center",
        padding = options.padding or 0,
    }

    table.insert(self.children, index, widget)
    self:invalidate()

    return self
end

function BoxLayout:remove(widget)
    for i, child in ipairs(self.children) do
        if child == widget then
            table.remove(self.children, i)
            widget.parent = nil
            widget.layout_options = nil
            self:invalidate()
            return true
        end
    end
    return false
end

function BoxLayout:remove_at(index)
    if index >= 1 and index <= #self.children then
        local child = self.children[index]
        table.remove(self.children, index)
        child.parent = nil
        child.layout_options = nil
        self:invalidate()
        return true
    end
    return false
end

function BoxLayout:get_children()
    return self.children
end

function BoxLayout:clear()
    for _, child in ipairs(self.children) do
        child.parent = nil
        child.layout_options = nil
    end
    self.children = {}
    self:invalidate()
end

-- ============================================
-- 布局计算
-- ============================================

function BoxLayout:invalidate()
    -- 标记需要重新布局
    if self.parent then
        self.parent:invalidate()
    end
end

function BoxLayout:update()
    -- 子类实现
end

function BoxLayout:measure()
    -- 测量所有子元素的尺寸
    local total_min_width = 0
    local total_min_height = 0
    local max_child_width = 0
    local max_child_height = 0

    for _, child in ipairs(self.children) do
        if child.visible then
            local mw, mh = child:measure()
            mw = mw or 0
            mh = mh or 0

            total_min_width = total_min_width + mw
            total_min_height = total_min_height + mh
            max_child_width = math.max(max_child_width, mw)
            max_child_height = math.max(max_child_height, mh)
        end
    end

    return total_min_width, total_min_height, max_child_width, max_child_height
end

function BoxLayout:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    -- 子类实现具体布局逻辑
    self:_do_layout(x, y, width, height)
end

function BoxLayout:_do_layout(x, y, width, height)
    -- 子类重写
end

-- ============================================
-- 渲染
-- ============================================

function BoxLayout:render()
    if not self.visible then
        return
    end

    -- 渲染背景
    self:_render_background()

    -- 渲染子元素
    for _, child in ipairs(self.children) do
        if child.visible then
            child:render()
        end
    end
end

function BoxLayout:_render_background()
    -- 可被子类重写
end

-- ============================================
-- 事件处理
-- ============================================

function BoxLayout:handle_event(event)
    for _, child in ipairs(self.children) do
        if child.visible and child.enabled then
            if self:_contains(child, event.x, event.y) then
                if child:handle_event(event) then
                    return true
                end
            end
        end
    end
    return false
end

function BoxLayout:_contains(widget, x, y)
    if not widget then return false end
    local wx = widget._x or 0
    local wy = widget._y or 0
    local ww = widget._width or 0
    local wh = widget._height or 0

    return x >= wx and x < wx + ww and y >= wy and y < wy + wh
end

-- ============================================
-- 尺寸
-- ============================================

function BoxLayout:set_size(width, height)
    self.width = width
    self.height = height
    self:invalidate()
end

function BoxLayout:get_size()
    return self._width, self._height
end

function BoxLayout:get_min_size()
    return self.min_width, self.min_height
end

function BoxLayout:set_theme(theme)
    self.theme = theme
    for _, child in ipairs(self.children) do
        child:set_theme(theme)
    end
end

return _M
