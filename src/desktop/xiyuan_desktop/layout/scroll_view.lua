---
--- 汐源邮箱桌面布局 - 滚动视图
---

local xiyuan_desktop_scroll_view = {}
local _M = xiyuan_desktop_scroll_view

_M._VERSION = "2.0.0"

-- ============================================
-- 滚动策略
-- ============================================

_M.SCROLL_POLICY = {
    AUTO = "auto",     -- 自动显示滚动条
    ALWAYS = "always", -- 总是显示滚动条
    NEVER = "never",    -- 从不显示滚动条
}

-- ============================================
-- 滚动视图
-- ============================================

local ScrollView = {}
ScrollView.__index = ScrollView

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, ScrollView)

    -- 内容
    self.content = options.content or nil

    -- 滚动策略
    self.hscroll_policy = options.hscroll_policy or _M.SCROLL_POLICY.AUTO
    self.vscroll_policy = options.vscroll_policy or _M.SCROLL_POLICY.AUTO

    -- 滚动位置
    self.scroll_x = 0
    self.scroll_y = 0

    -- 内容尺寸
    self.content_width = 0
    self.content_height = 0

    -- 滚动条尺寸
    self.scrollbar_width = 12
    self.scrollbar_height = 12

    -- 边框
    self.border = options.border ~= false
    self.border_color = options.border_color or 0x59

    -- 尺寸
    self.width = options.width or "fill"
    self.height = options.height or "fill"

    -- 实际尺寸
    self._width = 0
    self._height = 0
    self._x = 0
    self._y = 0

    -- 内容区域
    self._content_x = 0
    self._content_y = 0
    self._content_width = 0
    self._content_height = 0

    -- 父元素
    self.parent = nil

    -- 主题
    self.theme = nil

    -- 可见性
    self.visible = true

    return self
end

-- ============================================
-- 内容管理
-- ============================================

function ScrollView:set_content(widget)
    if self.content then
        self.content.parent = nil
    end

    self.content = widget

    if widget then
        widget.parent = self
        self:invalidate()
    end

    return self
end

function ScrollView:get_content()
    return self.content
end

-- ============================================
-- 滚动
-- ============================================

function ScrollView:scroll_to(x, y)
    self.scroll_x = math.max(0, math.min(x, self.content_width - self._content_width))
    self.scroll_y = math.max(0, math.min(y, self.content_height - self._content_height))
end

function ScrollView:scroll_to_widget(widget)
    if not widget then return end

    local wx = widget._x or 0
    local wy = widget._y or 0

    self:scroll_to(wx - self.scroll_x, wy - self.scroll_y)
end

function ScrollView:scroll_by(delta_x, delta_y)
    self:scroll_to(self.scroll_x + delta_x, self.scroll_y + delta_y)
end

function ScrollView:scroll_to_top()
    self.scroll_y = 0
end

function ScrollView:scroll_to_bottom()
    self.scroll_y = self.content_height - self._content_height
end

function ScrollView:scroll_to_home()
    self.scroll_x = 0
end

function ScrollView:scroll_to_end()
    self.scroll_x = self.content_width - self._content_width
end

-- ============================================
-- 滚动条状态
-- ============================================

function ScrollView:has_hscrollbar()
    if self.hscroll_policy == _M.SCROLL_POLICY.NEVER then
        return false
    elseif self.hscroll_policy == _M.SCROLL_POLICY.ALWAYS then
        return true
    else  -- AUTO
        return self.content_width > self._content_width
    end
end

function ScrollView:has_vscrollbar()
    if self.vscroll_policy == _M.SCROLL_POLICY.NEVER then
        return false
    elseif self.vscroll_policy == _M.SCROLL_POLICY.ALWAYS then
        return true
    else  -- AUTO
        return self.content_height > self._content_height
    end
end

-- ============================================
-- 布局
-- ============================================

function ScrollView:invalidate()
    if self.parent then
        self.parent:invalidate()
    end
end

function ScrollView:measure()
    local cw, ch = 0, 0

    if self.content then
        cw, ch = self.content:measure()
    end

    self.content_width = cw
    self.content_height = ch

    -- 加上滚动条空间
    if self:has_hscrollbar() then
        ch = ch + self.scrollbar_height
    end
    if self:has_vscrollbar() then
        cw = cw + self.scrollbar_width
    end

    return cw, ch
end

function ScrollView:layout(x, y, width, height)
    self._x = x
    self._y = y
    self._width = width
    self._height = height

    -- 计算内容区域
    self._content_x = x
    self._content_y = y
    self._content_width = width
    self._content_height = height

    local show_hbar = self:has_hscrollbar()
    local show_vbar = self:has_vscrollbar()

    if show_vbar then
        self._content_width = width - self.scrollbar_width
    end

    if show_hbar then
        self._content_height = height - self.scrollbar_height
    end

    -- 布局内容（应用滚动偏移）
    if self.content then
        self.content:layout(
            self._content_x - self.scroll_x,
            self._content_y - self.scroll_y,
            self.content_width,
            self.content_height
        )
    end
end

-- ============================================
-- 渲染
-- ============================================

function ScrollView:render()
    if not self.visible then
        return
    end

    -- 渲染内容（带裁剪）
    self:_render_content()

    -- 渲染滚动条
    if self:has_vscrollbar() then
        self:_render_vscrollbar()
    end

    if self:has_hscrollbar() then
        self:_render_hscrollbar()
    end

    -- 渲染边框
    if self.border then
        self:_render_border()
    end
end

function ScrollView:_render_content()
    if self.content then
        -- 设置裁剪区域
        self:_set_clip(self._content_x, self._content_y, self._content_width, self._content_height)
        self.content:render()
        self:_reset_clip()
    end
end

function ScrollView:_render_vscrollbar()
    local sb_x = self._x + self._width - self.scrollbar_width
    local sb_y = self._y
    local sb_height = self._height - (self:has_hscrollbar() and self.scrollbar_height or 0)

    -- 滚动条轨道
    self:_draw_rect(sb_x, sb_y, self.scrollbar_width, sb_height, 0x23)

    -- 滚动条滑块
    local slider_size = math.max(20, math.floor(sb_height * self._content_height / self.content_height))
    local slider_pos = math.floor((self.scroll_y / math.max(1, self.content_height - self._content_height)) *
                                   (sb_height - slider_size))

    self:_draw_rect(sb_x + 2, sb_y + slider_pos, self.scrollbar_width - 4, slider_size, 0x5C)
end

function ScrollView:_render_hscrollbar()
    local sb_x = self._x
    local sb_y = self._y + self._height - self.scrollbar_height
    local sb_width = self._width - (self:has_vscrollbar() and self.scrollbar_width or 0)

    -- 滚动条轨道
    self:_draw_rect(sb_x, sb_y, sb_width, self.scrollbar_height, 0x23)

    -- 滚动条滑块
    local slider_size = math.max(20, math.floor(sb_width * self._content_width / self.content_width))
    local slider_pos = math.floor((self.scroll_x / math.max(1, self.content_width - self._content_width)) *
                                   (sb_width - slider_size))

    self:_draw_rect(sb_x + slider_pos, sb_y + 2, slider_size, self.scrollbar_height - 4, 0x5C)
end

function ScrollView:_render_border()
    self:_draw_rect_border(self._x, self._y, self._width, self._height, self.border_color)
end

-- ============================================
-- 事件处理
-- ============================================

function ScrollView:handle_event(event)
    if event.type == "mouse_wheel" then
        -- 滚轮滚动
        self:scroll_by(event.delta_x or 0, event.delta_y or 0)
        return true
    elseif event.type == "scroll" then
        self:scroll_to(event.x, event.y)
        return true
    end

    -- 分发给内容
    if self.content then
        -- 转换坐标
        local translated_event = {
            type = event.type,
            x = event.x + self.scroll_x,
            y = event.y + self.scroll_y,
            button = event.button,
            delta = event.delta,
        }

        if self:_contains(self._content_x, self._content_y, self._content_width, self._content_height,
                          event.x, event.y) then
            return self.content:handle_event(translated_event)
        end
    end

    return false
end

function ScrollView:_contains(x, y, w, h, px, py)
    return px >= x and px < x + w and py >= y and py < y + h
end

-- ============================================
-- 绘制工具（需要原生实现）
-- ============================================

function ScrollView:_set_clip(x, y, w, h)
    -- 原生绑定
end

function ScrollView:_reset_clip()
    -- 原生绑定
end

function ScrollView:_draw_rect(x, y, w, h, color)
    -- 原生绑定
end

function ScrollView:_draw_rect_border(x, y, w, h, color)
    -- 原生绑定
end

-- ============================================
-- 尺寸
-- ============================================

function ScrollView:get_size()
    return self._width, self._height
end

function ScrollView:set_theme(theme)
    self.theme = theme
    if self.content then
        self.content:set_theme(theme)
    end
end

return _M
