--[[
  xiyuan_tui/window/list.lua - TUI 列表窗口

  提供可选择的列表组件，支持单选/多选
]]

local xiyuan_tui_list = {
    version = "2.0.0",
}

-- 选择模式
local SELECT_MODE = {
    SINGLE = "single",     -- 单选
    MULTIPLE = "multiple",  -- 多选
    RANGE = "range",       -- 范围选择
}

local List = {}
List.__index = List

-- 创建列表
function xiyuan_tui_list.new(config)
    local self = setmetatable({}, List)

    self.items = config.items or {}
    self.selected = config.selected or {}
    self.select_mode = config.select_mode or SELECT_MODE.SINGLE
    self.width = config.width or 40
    self.height = config.height or 10
    self.x = config.x or 0
    self.y = config.y or 0
    self.focused = config.focused or false
    self.visible_start = 1
    self.current_index = 1
    self.item_height = config.item_height or 1
    self.show_numbers = config.show_numbers ~= false
    self.show_borders = config.show_borders ~= false
    self.multiselect_marker = config.multiselect_marker or "◉"
    self.on_select = config.on_select
    self.on_activate = config.on_activate
    self.item_renderer = config.item_renderer
    self.filter_text = ""

    return self
end

-- 渲染列表
function List:render(screen, offset_x, offset_y)
    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    local visible_count = self.height
    if self.show_borders then
        visible_count = self.height - 2
        -- 上边框
        screen:set(x, y, "┌" .. string.rep("─", self.width - 2) .. "┐")
        -- 下边框
        screen:set(x, y + self.height - 1, "└" .. string.rep("─", self.width - 2) .. "┘")
    end

    -- 渲染可见项
    local row = y + (self.show_borders and 1 or 0)
    for i = self.visible_start, math.min(#self.items, self.visible_start + visible_count - 1) do
        local item = self.items[i]
        local item_y = row + (i - self.visible_start) * self.item_height

        if item_y > y + self.height - 1 - (self.show_borders and 1 or 0) then
            break
        end

        -- 选择标记
        local marker = "  "
        if self.select_mode == SELECT_MODE.SINGLE then
            if self.selected[i] then
                marker = "● "
            end
        elseif self.select_mode == SELECT_MODE.MULTIPLE then
            if self.selected[i] then
                marker = self.multiselect_marker .. " "
            end
        end

        -- 当前行高亮
        local prefix = marker
        if i == self.current_index and self.focused then
            prefix = "> " .. marker:gsub(" ", "")
        end

        -- 渲染项
        local display_item
        if self.item_renderer then
            display_item = self.item_renderer(item, i, self.selected[i])
        else
            display_item = tostring(item)
        end

        -- 截断
        local max_width = self.width - #prefix - 1
        if #display_item > max_width then
            display_item = display_item:sub(1, max_width - 3) .. "..."
        end

        -- 行背景
        local bg = " "
        if i == self.current_index and self.focused then
            bg = "▓"
        elseif self.selected[i] then
            bg = "░"
        end

        screen:set(x, item_y, prefix .. display_item .. string.rep(" ", max_width - #display_item) .. bg)
    end

    -- 右侧边框
    if self.show_borders then
        for i = 0, visible_count - 1 do
            screen:set(x + self.width - 1, y + 1 + i, "│")
        end
    end

    -- 滚动条
    if #self.items > visible_count then
        local scrollbar_height = visible_count
        local scrollbar_pos = math.floor((self.visible_start - 1) / (#self.items - visible_count) * (scrollbar_height - 1)) + 1
        screen:set(x + self.width - 1, y + scrollbar_pos, "█")
    end

    -- 状态栏
    if self.show_borders then
        local status = string.format("%d/%d", self.current_index, #self.items)
        if self.select_mode == SELECT_MODE.MULTIPLE then
            local count = 0
            for _ in pairs(self.selected) do count = count + 1 end
            status = status .. string.format(" (%d selected)", count)
        end
        screen:set(x + self.width - #status - 1, y + self.height - 1, status)
    end
end

-- 处理按键
function List:handle_keypress(key)
    if key == "Up" or key == "k" then
        self:move_up()
        return true
    elseif key == "Down" or key == "j" then
        self:move_down()
        return true
    elseif key == "PageUp" or key == "Ctrl-u" then
        self:page_up()
        return true
    elseif key == "PageDown" or key == "Ctrl-d" then
        self:page_down()
        return true
    elseif key == "Home" or key == "g" then
        self:go_to_start()
        return true
    elseif key == "End" or key == "G" then
        self:go_to_end()
        return true
    elseif key == "Enter" or key == " " then
        return self:toggle_selection()
    elseif key == "Ctrl-a" then
        self:select_all()
        return true
    elseif key == "Ctrl-u" then
        self:select_range()
        return true
    elseif key == "/" then
        -- 搜索模式（简化）
        return false
    end
    return false
end

-- 向上移动
function List:move_up()
    if self.current_index > 1 then
        self.current_index = self.current_index - 1
        self:_adjust_visible()
        self:_trigger_select()
    end
end

-- 向下移动
function List:move_down()
    if self.current_index < #self.items then
        self.current_index = self.current_index + 1
        self:_adjust_visible()
        self:_trigger_select()
    end
end

-- 向上翻页
function List:page_up()
    local visible_count = self.height - 2
    self.current_index = math.max(1, self.current_index - visible_count)
    self.visible_start = math.max(1, self.visible_start - visible_count)
    self:_trigger_select()
end

-- 向下翻页
function List:page_down()
    local visible_count = self.height - 2
    self.current_index = math.min(#self.items, self.current_index + visible_count)
    self.visible_start = math.min(self.visible_start + visible_count, #self.items)
    self:_trigger_select()
end

-- 跳转到开始
function List:go_to_start()
    self.current_index = 1
    self.visible_start = 1
    self:_trigger_select()
end

-- 跳转到结束
function List:go_to_end()
    self.current_index = #self.items
    self.visible_start = math.max(1, #self.items - self.height + 3)
    self:_trigger_select()
end

-- 切换选择
function List:toggle_selection()
    if self.select_mode == SELECT_MODE.SINGLE then
        self.selected = {}
        self.selected[self.current_index] = true
    elseif self.select_mode == SELECT_MODE.MULTIPLE then
        self.selected[self.current_index] = not self.selected[self.current_index]
    end

    if self.on_select then
        self.on_select(self.current_index, self.items[self.current_index], self.selected)
    end

    if self.select_mode == SELECT_MODE.SINGLE and (key == "Enter" or true) then
        if self.on_activate then
            self.on_activate(self.current_index, self.items[self.current_index])
        end
        return true
    end

    return true
end

-- 全选
function List:select_all()
    for i = 1, #self.items do
        self.selected[i] = true
    end
end

-- 范围选择
function List:select_range()
    -- 需要记住上次选择的起始位置
    -- 简化实现
end

-- 调整可见区域
function List:_adjust_visible()
    local visible_count = self.height - 2
    if self.current_index < self.visible_start then
        self.visible_start = self.current_index
    elseif self.current_index > self.visible_start + visible_count - 1 then
        self.visible_start = self.current_index - visible_count + 1
    end
end

-- 触发选择事件
function List:_trigger_select()
    if self.on_select then
        self.on_select(self.current_index, self.items[self.current_index], self.selected)
    end
end

-- 设置项目
function List:set_items(items)
    self.items = items
    self.selected = {}
    self.current_index = 1
    self.visible_start = 1
end

-- 添加项目
function List:add_item(item)
    table.insert(self.items, item)
end

-- 移除项目
function List:remove_item(index)
    table.remove(self.items, index)
    self.selected[index] = nil
    if self.current_index > #self.items then
        self.current_index = math.max(1, #self.items)
    end
end

-- 获取选中的项目
function List:get_selected_items()
    local result = {}
    for i, selected in pairs(self.selected) do
        if selected then
            table.insert(result, self.items[i])
        end
    end
    return result
end

-- 获取当前项目
function List:get_current_item()
    return self.items[self.current_index]
end

-- 获取当前索引
function List:get_current_index()
    return self.current_index
end

-- 清空
function List:clear()
    self.items = {}
    self.selected = {}
    self.current_index = 1
    self.visible_start = 1
end

xiyuan_tui_list.SELECT_MODE = SELECT_MODE

return xiyuan_tui_list
