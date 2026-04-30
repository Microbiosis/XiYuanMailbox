--[[
  xiyuan_tui/widget.lua - TUI 组件基类

  所有 TUI 组件的基类，提供通用属性和方法
]]

local Widget = {}
Widget.__index = Widget

-- 组件状态
local STATE = {
    NORMAL = "normal",
    FOCUSED = "focused",
    DISABLED = "disabled",
    HIDDEN = "hidden",
}

-- 边框样式
local BORDER = {
    NONE = 0,
    SINGLE = 1,
    DOUBLE = 2,
    ROUNDED = 3,
    ASCII = 4,
}

-- 创建组件
function Widget.new(config)
    local self = setmetatable({}, Widget)

    -- 基本属性
    self.id = config.id or "widget_" .. os.time()
    self.type = config.type or "widget"
    self.x = config.x or 0
    self.y = config.y or 0
    self.width = config.width or 10
    self.height = config.height or 1

    -- 状态
    self.state = config.state or STATE.NORMAL
    self.visible = config.visible ~= false
    self.enabled = config.enabled ~= false
    self.focusable = config.focusable ~= false
    self.focused = false

    -- 样式
    self.style = config.style or {}
    self.border = config.border or BORDER.NONE
    self.padding = config.padding or 0

    -- 背景和前景
    self.bg = config.bg or " "
    self.fg = config.fg or "│"
    self.border_bg = config.border_bg or "░"
    self.border_fg = config.border_fg or "│"

    -- 内容
    self.content = config.content or ""
    self.align = config.align or "left"  -- left, center, right
    self.valign = config.valign or "top"  -- top, middle, bottom

    -- 回调
    self.on_click = config.on_click
    self.on_keypress = config.on_keypress
    self.on_focus = config.on_focus
    self.on_blur = config.on_blur
    self.on_change = config.on_change
    self.on_render = config.on_render

    -- 子组件
    self.children = {}
    self.parent = nil

    -- 数据
    self.data = config.data or {}

    return self
end

-- 获取绝对位置
function Widget:get_absolute_position()
    if self.parent then
        local parent_pos = self.parent:get_absolute_position()
        return {
            x = parent_pos.x + self.x,
            y = parent_pos.y + self.y,
        }
    end
    return { x = self.x, y = self.y }
end

-- 设置位置
function Widget:set_position(x, y)
    self.x = x
    self.y = y
end

-- 设置大小
function Widget:set_size(width, height)
    self.width = width
    self.height = height
end

-- 设置焦点
function Widget:set_focus(focused)
    local old_focused = self.focused
    self.focused = focused

    if focused then
        self.state = STATE.FOCUSED
        if self.on_focus and old_focused ~= focused then
            self.on_focus(self)
        end
    else
        self.state = STATE.NORMAL
        if self.on_blur and old_focused ~= focused then
            self.on_blur(self)
        end
    end
end

-- 显示/隐藏
function Widget:show()
    self.visible = true
end

function Widget:hide()
    self.visible = false
end

function Widget:toggle_visible()
    self.visible = not self.visible
end

-- 启用/禁用
function Widget:enable()
    self.enabled = true
    self.state = STATE.NORMAL
end

function Widget:disable()
    self.enabled = false
    self.state = STATE.DISABLED
end

-- 设置内容
function Widget:set_content(content)
    local old_content = self.content
    self.content = content

    if self.on_change and old_content ~= content then
        self.on_change(self, content, old_content)
    end
end

-- 获取内容
function Widget:get_content()
    return self.content
end

-- 渲染边框
function Widget:render_border(screen, x, y, width, height)
    if self.border == BORDER.NONE then
        return
    end

    local chars = {
        [BORDER.SINGLE] = { tl = "┌", tr = "┐", bl = "└", br = "┘", h = "─", v = "│" },
        [BORDER.DOUBLE] = { tl = "╔", tr = "╗", bl = "╚", br = "╝", h = "═", v = "║" },
        [BORDER.ROUNDED] = { tl = "╭", tr = "╮", bl = "╰", br = "╯", h = "─", v = "│" },
        [BORDER.ASCII] = { tl = "+", tr = "+", bl = "+", br = "+", h = "-", v = "|" },
    }

    local c = chars[self.border] or chars[BORDER.SINGLE]

    -- 四角
    screen:set(x, y, c.tl)
    screen:set(x + width - 1, y, c.tr)
    screen:set(x, y + height - 1, c.bl)
    screen:set(x + width - 1, y + height - 1, c.br)

    -- 水平线
    for i = 1, width - 2 do
        screen:set(x + i, y, c.h)
        screen:set(x + i, y + height - 1, c.h)
    end

    -- 垂直线
    for i = 1, height - 2 do
        screen:set(x, y + i, c.v)
        screen:set(x + width - 1, y + i, c.v)
    end
end

-- 渲染内容区域
function Widget:render_content(screen, x, y, width, height)
    local lines = self:_wrap_text(self.content, width - 2 * self.padding)
    local offset_y = self:_get_valign_offset(#lines, height - 2 * self.padding)

    for i, line in ipairs(lines) do
        local line_y = y + self.padding + offset_y + i - 1
        if line_y < y + height - self.padding - 1 then
            local aligned = self:_align_text(line, width - 2 * self.padding)
            screen:set(x + self.padding + 1, line_y, aligned)
        end
    end
end

-- 文本换行
function Widget:_wrap_text(text, max_width)
    local lines = {}
    local current_line = ""

    for i = 1, #text do
        local char = text:sub(i, i)

        if char == "\n" then
            table.insert(lines, current_line)
            current_line = ""
        elseif #current_line >= max_width then
            table.insert(lines, current_line)
            current_line = char
        else
            current_line = current_line .. char
        end
    end

    if #current_line > 0 then
        table.insert(lines, current_line)
    end

    if #lines == 0 then
        lines = { "" }
    end

    return lines
end

-- 垂直对齐偏移
function Widget:_get_valign_offset(line_count, avail_height)
    if self.valign == "bottom" then
        return math.max(0, avail_height - line_count)
    elseif self.valign == "middle" then
        return math.max(0, math.floor((avail_height - line_count) / 2))
    end
    return 0
end

-- 水平对齐
function Widget:_align_text(text, width)
    if #text >= width then
        return text:sub(1, width - 1) .. "…"
    end

    local padding = width - #text
    if self.align == "right" then
        return string.rep(" ", padding) .. text
    elseif self.align == "center" then
        local left = math.floor(padding / 2)
        return string.rep(" ", left) .. text .. string.rep(" ", padding - left)
    end
    return text .. string.rep(" ", padding)
end

-- 处理点击
function Widget:handle_click(x, y)
    if not self.visible or not self.enabled then
        return false
    end

    local pos = self:get_absolute_position()
    if x >= pos.x and x < pos.x + self.width and
       y >= pos.y and y < pos.y + self.height then
        if self.on_click then
            self.on_click(self, x, y)
        end
        return true
    end

    return false
end

-- 处理按键
function Widget:handle_keypress(key)
    if not self.visible or not self.enabled then
        return false
    end

    if self.on_keypress then
        return self.on_keypress(self, key)
    end

    return false
end

-- 添加子组件
function Widget:add_child(child)
    child.parent = self
    table.insert(self.children, child)
end

-- 移除子组件
function Widget:remove_child(child)
    for i, c in ipairs(self.children) do
        if c == child then
            child.parent = nil
            table.remove(self.children, i)
            return true
        end
    end
    return false
end

-- 获取子组件
function Widget:get_child(id)
    for _, child in ipairs(self.children) do
        if child.id == id then
            return child
        end
    end
    return nil
end

-- 渲染（子类重写）
function Widget:render(screen)
    if not self.visible then
        return
    end

    local pos = self:get_absolute_position()

    -- 背景
    screen:fill(pos.x, pos.y, self.width, self.height, self.bg)

    -- 边框
    self:render_border(screen, pos.x, pos.y, self.width, self.height)

    -- 内容
    if self.border == BORDER.NONE then
        self:render_content(screen, pos.x, pos.y, self.width, self.height)
    else
        self:render_content(screen, pos.x, pos.y, self.width, self.height)
    end

    -- 子组件
    for _, child in ipairs(self.children) do
        child:render(screen)
    end

    -- 渲染回调
    if self.on_render then
        self.on_render(self, screen)
    end
end

-- 获取信息
function Widget:get_info()
    return {
        id = self.id,
        type = self.type,
        x = self.x,
        y = self.y,
        width = self.width,
        height = self.height,
        state = self.state,
        visible = self.visible,
        enabled = self.enabled,
        focused = self.focused,
    }
end

Widget.STATE = STATE
Widget.BORDER = BORDER

return Widget
