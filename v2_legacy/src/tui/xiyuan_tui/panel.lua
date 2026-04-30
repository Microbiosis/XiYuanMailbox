--[[
  xiyuan_tui/panel.lua - TUI 面板组件

  基础面板，提供容器功能
]]

local Panel = {}
Panel.__index = Panel

-- 继承自 Widget
setmetatable(Panel, { __index = require("src.tui.xiyuan_tui.widget") })

-- 创建面板
function Panel.new(config)
    local Widget = require("src.tui.xiyuan_tui.widget")
    local self = Widget.new({
        id = config.id,
        x = config.x,
        y = config.y,
        width = config.width,
        height = config.height,
        padding = config.padding or 1,
        style = config.style,
        border = config.border or Widget.BORDER.SINGLE,
    })

    setmetatable(self, Panel)

    -- 面板特定属性
    self.title = config.title or ""
    self.title_align = config.title_align or "left"
    self.show_border = config.show_border ~= false
    self.children = {}
    self.selected_child = nil

    return self
end

-- 添加子元素
function Panel:add_child(child)
    child.parent = self
    table.insert(self.children, child)
    return self
end

-- 移除子元素
function Panel:remove_child(child)
    for i, c in ipairs(self.children) do
        if c == child then
            child.parent = nil
            table.remove(self.children, i)
            return true
        end
    end
    return false
end

-- 获取子元素
function Panel:get_child(id)
    for _, child in ipairs(self.children) do
        if child.id == id then
            return child
        end
    end
    return nil
end

-- 设置选中子元素
function Panel:set_selected_child(child)
    self.selected_child = child
end

-- 获取内容区域
function Panel:get_content_area()
    local border_width = 0
    if self.show_border then
        border_width = 1
    end

    return {
        x = self.x + border_width + self.padding,
        y = self.y + border_width + self.padding,
        width = self.width - border_width * 2 - self.padding * 2,
        height = self.height - border_width * 2 - self.padding * 2,
    }
end

-- 渲染
function Panel:render(screen)
    screen = screen or require("src.tui.xiyuan_tui.screen").current

    if not self.visible then
        return
    end

    -- 渲染边框
    if self.show_border then
        self:render_border(screen)
    end

    -- 渲染标题
    if self.title and #self.title > 0 then
        self:_render_title(screen)
    end

    -- 渲染子元素
    for _, child in ipairs(self.children) do
        if child.render then
            child:render(screen)
        end
    end
end

-- 渲染标题
function Panel:_render_title(screen)
    local border_width = 1
    local title_x = self.x + border_width + 1

    if self.title_align == "center" then
        local title_width = #self.title
        title_x = self.x + border_width + math.floor((self.width - border_width * 2 - title_width) / 2)
    elseif self.title_align == "right" then
        title_x = self.x + self.width - border_width - #self.title - 1
    end

    local title_y = self.y + border_width

    screen:write(title_x, title_y, self.title, self.fg, self.bg)
end

-- 布局子元素
function Panel:layout()
    local area = self:get_content_area()

    for _, child in ipairs(self.children) do
        if child.set_position then
            child:set_position(area.x, area.y)
        end
        if child.set_size then
            child:set_size(area.width, area.height)
        end
    end
end

-- 处理键盘输入
function Panel:handle_keypress(key)
    if self.selected_child and self.selected_child.handle_keypress then
        return self.selected_child:handle_keypress(key)
    end

    -- 默认聚焦导航
    if key == "tab" then
        self:_focus_next()
        return true
    elseif key == "shift_tab" then
        self:_focus_prev()
        return true
    end

    return false
end

-- 处理点击
function Panel:handle_click(x, y, button)
    for _, child in ipairs(self.children) do
        if child.handle_click and child.visible then
            if self:_contains(child, x, y) then
                if child.handle_click(child, x, y, button) then
                    self.selected_child = child
                    return true
                end
            end
        end
    end
    return false
end

-- 是否包含坐标
function Panel:_contains(child, x, y)
    local cx, cy = child.x, child.y
    local cw, ch = child.width or 0, child.height or 0

    return x >= cx and x < cx + cw and y >= cy and y < cy + ch
end

-- 聚焦下一个
function Panel:_focus_next()
    if #self.children == 0 then
        return
    end

    local current = self.selected_child or self.children[0]
    local idx = 1

    for i, child in ipairs(self.children) do
        if child == current then
            idx = i + 1
            if idx > #self.children then
                idx = 1
            end
            break
        end
    end

    self.selected_child = self.children[idx]
end

-- 聚焦上一个
function Panel:_focus_prev()
    if #self.children == 0 then
        return
    end

    local current = self.selected_child or self.children[#self.children]
    local idx = #self.children

    for i, child in ipairs(self.children) do
        if child == current then
            idx = i - 1
            if idx < 1 then
                idx = #self.children
            end
            break
        end
    end

    self.selected_child = self.children[idx]
end

return Panel
