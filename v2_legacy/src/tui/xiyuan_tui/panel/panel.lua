---
--- 汐源邮箱 TUI - 面板基类
---

local xiyuan_tui_panel = {}
local _M = xiyuan_tui_panel

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_event = require("xiyuan.xiyuan_event")

-- ============================================
-- 面板类型
-- ============================================

_M.PANEL_TYPES = {
    FOLDER = "folder",       -- 文件夹面板
    LIST = "list",          -- 列表面板
    MESSAGE = "message",     -- 邮件内容面板
    COMPOSE = "compose",     -- 编辑面板
    STATUS = "status",       -- 状态栏
    DIALOG = "dialog",       -- 对话框
}

-- ============================================
-- 面板基类
-- ============================================

local Panel = {}
Panel.__index = Panel

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Panel)

    -- 位置和尺寸
    self.x = options.x or 0
    self.y = options.y or 0
    self.width = options.width or 80
    self.height = options.height or 20

    -- 面板属性
    self.type = options.type or _M.PANEL_TYPES.LIST
    self.title = options.title or ""
    self.visible = options.visible ~= false
    self.enabled = options.enabled ~= false
    self.border = options.border ~= false
    self.focusable = options.focusable ~= false

    -- 焦点
    self._focused = false
    self._focused_child = nil

    -- 子元素
    self._children = {}

    -- 样式
    self.style = options.style or {}

    -- 回调
    self.on_show = options.on_show
    self.on_hide = options.on_hide
    self.on_focus = options.on_focus
    self.on_blur = options.on_blur

    -- 事件
    self._event = xiyuan_event

    return self
end

-- ============================================
-- 生命周期
-- ============================================

function Panel:show()
    if not self.visible then
        self.visible = true
        self:_on_show()
        self._event.emit("panel:show", {panel = self})
    end
    return self
end

function Panel:hide()
    if self.visible then
        self.visible = false
        self:_on_hide()
        self._event.emit("panel:hide", {panel = self})
    end
    return self
end

function Panel:toggle()
    if self.visible then
        self:hide()
    else
        self:show()
    end
    return self
end

function Panel:destroy()
    self:hide()
    self._children = {}
    self._event.emit("panel:destroy", {panel = self})
end

-- ============================================
-- 焦点
-- ============================================

function Panel:focus()
    if not self.focusable or not self.visible then
        return false
    end

    if not self._focused then
        self._focused = true
        self:_on_focus()
        self._event.emit("panel:focus", {panel = self})
    end

    return true
end

function Panel:blur()
    if self._focused then
        self._focused = false

        -- 模糊子元素
        if self._focused_child then
            self._focused_child:blur()
            self._focused_child = nil
        end

        self:_on_blur()
        self._event.emit("panel:blur", {panel = self})
    end

    return self
end

function Panel:is_focused()
    return self._focused
end

-- ============================================
-- 子元素管理
-- ============================================

function Panel:add_child(child)
    if child then
        child.parent = self
        table.insert(self._children, child)
        self._event.emit("panel:add_child", {panel = self, child = child})
    end
    return self
end

function Panel:remove_child(child)
    for i, c in ipairs(self._children) do
        if c == child then
            table.remove(self._children, i)
            child.parent = nil
            self._event.emit("panel:remove_child", {panel = self, child = child})
            return true
        end
    end
    return false
end

function Panel:get_children()
    return self._children
end

function Panel:get_child_at(x, y)
    for i = #self._children, 1, -1 do
        local child = self._children[i]
        if child.visible and child:contains(x, y) then
            return child
        end
    end
    return nil
end

-- ============================================
-- 几何
-- ============================================

function Panel:contains(x, y)
    return x >= self.x and x < self.x + self.width
        and y >= self.y and y < self.y + self.height
end

function Panel:set_position(x, y)
    self.x = x
    self.y = y
    return self
end

function Panel:set_size(width, height)
    self.width = width
    self.height = height
    return self
end

-- ============================================
-- 布局
-- ============================================

function Panel:layout()
    -- 子类实现
end

-- ============================================
-- 渲染
-- ============================================

function Panel:render()
    if not self.visible then
        return
    end

    -- 绘制边框
    if self.border then
        self:_draw_border()
    end

    -- 绘制标题
    if self.title and self.title ~= "" then
        self:_draw_title()
    end

    -- 绘制内容
    self:_draw_content()

    -- 渲染子元素
    for _, child in ipairs(self._children) do
        child:render()
    end
end

function Panel:_draw_border()
    -- 使用 Unicode 框线字符
    local tl, tr, bl, br = "┌", "┐", "└", "┘"
    local h, v = "─", "│"

    -- 顶部边框
    self:_draw_text(tl .. string.rep(h, self.width - 2) .. tr, self.x, self.y, self.width)

    -- 中间行
    for y = self.y + 1, self.y + self.height - 2 do
        self:_draw_text(v, self.x, y, 1)
        self:_draw_text(v, self.x + self.width - 1, y, 1)
    end

    -- 底部边框
    self:_draw_text(bl .. string.rep(h, self.width - 2) .. br, self.x, self.y + self.height - 1, self.width)
end

function Panel:_draw_title()
    if not self.title or self.title == "" then
        return
    end

    local title_text = " " .. self.title .. " "
    if #title_text > self.width - 2 then
        title_text = title_text:sub(1, self.width - 4) .. ".. "
    end

    self:_draw_text(title_text, self.x + 1, self.y, self.width - 2)
end

function Panel:_draw_content()
    -- 子类实现
end

-- ============================================
-- 输入处理
-- ============================================

function Panel:handle_input(ch, key)
    if not self.visible or not self.enabled then
        return false
    end

    -- 分发给聚焦的子元素
    if self._focused_child then
        if self._focused_child:handle_input(ch, key) then
            return true
        end
    end

    -- 处理面板级别的按键
    return self:_on_input(ch, key)
end

function Panel:_on_input(ch, key)
    -- 子类实现
    return false
end

-- ============================================
-- 事件回调
-- ============================================

function Panel:_on_show()
    if self.on_show then
        self:on_show()
    end
end

function Panel:_on_hide()
    if self.on_hide then
        self:on_hide()
    end
end

function Panel:_on_focus()
    if self.on_focus then
        self:on_focus()
    end
end

function Panel:_on_blur()
    if self.on_blur then
        self:on_blur()
    end
end

-- ============================================
-- 绘制工具（需要子类或外部实现）
-- ============================================

function Panel:_draw_text(text, x, y, max_width, attr)
    -- 默认实现（可被 Screen 重写）
    print(string.format("Panel._draw_text: %s at (%d,%d)", text, x, y))
end

function Panel:_draw_box(x, y, width, height, attr)
    -- 默认实现（可被 Screen 重写）
end

return _M
