--[[
  xiyuan_desktop/menu/menubar.lua - 菜单栏组件

  提供经典桌面应用风格的菜单栏
]]

local MenuBar = {}
MenuBar.__index = MenuBar

-- 创建菜单栏
function MenuBar.new(config)
    local self = setmetatable({}, MenuBar)

    self.menus = {}           -- 菜单列表
    self.active_menu = nil    -- 当前打开的菜单
    self.active_item = nil    -- 当前选中的菜单项
    self.x = config.x or 0
    self.y = config.y or 0
    self.width = config.width
    self.height = 1
    self.visible = true
    self.enabled = true
    self.focused = false
    self.on_select = config.on_select     -- 菜单项选择回调
    self.on_close = config.on_close       -- 菜单关闭回调
    self.on_open = config.on_open          -- 菜单打开回调

    -- 渲染配置
    self.style = config.style or {
        bg_normal = "▓",
        bg_active = "█",
        fg_normal = "│",
        fg_active = "│",
        divider = "│",
        shortcut_color = "cyan",
    }

    return self
end

-- 添加菜单
function MenuBar:add_menu(menu)
    table.insert(self.menus, menu)
    return self
end

-- 获取菜单
function MenuBar:get_menu(index)
    return self.menus[index]
end

-- 获取菜单数量
function MenuBar:get_menu_count()
    return #self.menus
end

-- 渲染菜单栏
function MenuBar:render(screen, offset_x, offset_y)
    if not self.visible then
        return
    end

    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    -- 背景
    screen:fill(x, y, self.width, 1, "░")

    -- 菜单项
    local pos_x = x + 1
    for i, menu in ipairs(self.menus) do
        local is_active = self.active_menu == i
        local label = menu.label or "Menu"

        -- 快捷键
        local display_label = label
        if menu.shortcut then
            display_label = label .. "  " .. menu.shortcut
        end

        -- 渲染
        if is_active then
            screen:set(pos_x, y, "█")
            screen:set(pos_x + 1, y, display_label)
            screen:set(pos_x + #display_label + 1, y, "█")
        else
            screen:set(pos_x + 1, y, display_label)
        end

        pos_x = pos_x + #display_label + 3

        -- 分隔符
        if i < #self.menus then
            screen:set(pos_x - 1, y, "│")
        end
    end

    -- 渲染下拉菜单
    if self.active_menu and self.menus[self.active_menu] then
        self:_render_dropdown(screen)
    end
end

-- 渲染下拉菜单
function MenuBar:_render_dropdown(screen)
    local menu = self.menus[self.active_menu]
    if not menu.items then
        return
    end

    -- 计算菜单位置
    local menu_x, menu_y = self:_get_dropdown_position()
    local max_width = 0

    -- 计算最大宽度
    for _, item in ipairs(menu.items) do
        local item_text = self:_get_item_display_text(item)
        max_width = math.max(max_width, #item_text + 4)
    end

    local height = #menu.items + 2

    -- 上边框
    screen:set(menu_x, menu_y, "┌" .. string.rep("─", max_width - 2) .. "┐")

    -- 菜单项
    for i, item in ipairs(menu.items) do
        local item_y = menu_y + i
        local is_separator = item.type == "separator"
        local is_selected = (self.active_item == i)

        if is_separator then
            screen:set(menu_x, item_y, "├" .. string.rep("─", max_width - 2) .. "┤")
        else
            -- 背景
            if is_selected then
                screen:set(menu_x, item_y, "█")
                screen:fill(menu_x + 1, item_y, max_width - 2, 1, "▓")
                screen:set(menu_x + max_width - 1, item_y, "█")
            else
                screen:set(menu_x, item_y, "│")
                screen:set(menu_x + max_width - 1, item_y, "│")
            end

            -- 文本
            local text = self:_get_item_display_text(item)
            if is_selected then
                screen:set(menu_x + 2, item_y, " " .. text)
            else
                screen:set(menu_x + 2, item_y, " " .. text)
            end

            -- 子菜单指示器
            if item.type == "submenu" then
                screen:set(menu_x + max_width - 3, item_y, "▶")
            end

            -- 复选标记
            if item.type == "check" and item.checked then
                screen:set(menu_x + 2, item_y, "✓")
            end

            -- 单选标记
            if item.type == "radio" and item.selected then
                screen:set(menu_x + 2, item_y, "●")
            end
        end
    end

    -- 下边框
    screen:set(menu_x, menu_y + #menu.items + 1, "└" .. string.rep("─", max_width - 2) .. "┘")
end

-- 获取下拉菜单位置
function MenuBar:_get_dropdown_position()
    -- 计算当前激活菜单的起始位置
    local pos_x = self.x + 1
    for i = 1, self.active_menu - 1 do
        local menu = self.menus[i]
        local label = menu.label or "Menu"
        if menu.shortcut then
            label = label .. "  " .. menu.shortcut
        end
        pos_x = pos_x + #label + 3
    end

    return pos_x, self.y + 1
end

-- 获取菜单项显示文本
function MenuBar:_get_item_display_text(item)
    if item.type == "separator" then
        return string.rep("─", 20)
    end

    local text = item.label or ""
    if item.shortcut then
        text = text .. string.rep(" ", math.max(1, 20 - #text - #item.shortcut)) .. item.shortcut
    end
    return text
end

-- 处理按键
function MenuBar:handle_keypress(key)
    if not self.visible or not self.enabled then
        return false
    end

    -- 无菜单打开
    if not self.active_menu then
        -- Alt/F10 打开菜单
        if key == "Alt" or key == "F10" then
            self.active_menu = 1
            self.active_item = 1
            if self.on_open then
                self.on_open(1, self.menus[1])
            end
            return true
        end

        -- 菜单快捷键
        for i, menu in ipairs(self.menus) do
            if menu.shortcut and key == menu.shortcut then
                self.active_menu = i
                self.active_item = 1
                if self.on_open then
                    self.on_open(i, menu)
                end
                return true
            end
        end

        return false
    end

    -- 菜单已打开
    if key == "Escape" then
        self:close_menu()
        return true
    elseif key == "Left" then
        self:_navigate_prev_menu()
        return true
    elseif key == "Right" then
        self:_navigate_next_menu()
        return true
    elseif key == "Up" then
        self:_navigate_prev_item()
        return true
    elseif key == "Down" then
        self:_navigate_next_item()
        return true
    elseif key == "Enter" or key == " " then
        return self:_activate_item()
    elseif key == "Home" then
        self.active_item = 1
        return true
    elseif key == "End" then
        self.active_item = self:_get_visible_item_count()
        return true
    end

    return false
end

-- 导航到上一个菜单
function MenuBar:_navigate_prev_menu()
    if self.active_menu > 1 then
        self.active_menu = self.active_menu - 1
        self.active_item = 1
    else
        self.active_menu = #self.menus
        self.active_item = 1
    end
end

-- 导航到下一个菜单
function MenuBar:_navigate_next_menu()
    if self.active_menu < #self.menus then
        self.active_menu = self.active_menu + 1
        self.active_item = 1
    else
        self.active_menu = 1
        self.active_item = 1
    end
end

-- 导航到上一个可见项
function MenuBar:_navigate_prev_item()
    local menu = self.menus[self.active_menu]
    if not menu or not menu.items then
        return
    end

    local count = self:_get_visible_item_count()
    repeat
        self.active_item = self.active_item - 1
        if self.active_item < 1 then
            self.active_item = count
        end
    until self:_is_item_visible(self.active_item)
end

-- 导航到下一个可见项
function MenuBar:_navigate_next_item()
    local menu = self.menus[self.active_menu]
    if not menu or not menu.items then
        return
    end

    local count = self:_get_visible_item_count()
    repeat
        self.active_item = self.active_item + 1
        if self.active_item > count then
            self.active_item = 1
        end
    until self:_is_item_visible(self.active_item)
end

-- 获取可见项数量
function MenuBar:_get_visible_item_count()
    local menu = self.menus[self.active_menu]
    if not menu or not menu.items then
        return 0
    end
    return #menu.items
end

-- 检查项是否可见
function MenuBar:_is_item_visible(index)
    local menu = self.menus[self.active_menu]
    if not menu or not menu.items then
        return false
    end
    local item = menu.items[index]
    return item and item.visible ~= false
end

-- 激活菜单项
function MenuBar:_activate_item()
    local menu = self.menus[self.active_menu]
    if not menu or not menu.items then
        return false
    end

    local item = menu.items[self.active_item]
    if not item or item.type == "separator" then
        return false
    end

    if item.type == "check" then
        item.checked = not item.checked
    elseif item.type == "radio" then
        item.selected = true
    end

    if item.action then
        item.action(item)
        self:close_menu()

        if self.on_select then
            self.on_select(self.active_menu, self.active_item, item)
        end
    elseif item.type == "submenu" then
        -- 子菜单（简化处理）
    else
        self:close_menu()
    end

    return true
end

-- 关闭菜单
function MenuBar:close_menu()
    local old_menu = self.active_menu
    self.active_menu = nil
    self.active_item = nil

    if old_menu and self.on_close then
        self.on_close(old_menu)
    end
end

-- 鼠标交互
function MenuBar:handle_click(x, y)
    if not self.visible or not self.enabled then
        return false
    end

    -- 检查是否点击菜单栏
    if y == self.y then
        local pos_x = self.x + 1
        for i, menu in ipairs(self.menus) do
            local label = menu.label or "Menu"
            if menu.shortcut then
                label = label .. "  " .. menu.shortcut
            end

            if x >= pos_x and x < pos_x + #label + 2 then
                if self.active_menu == i then
                    self:close_menu()
                else
                    self.active_menu = i
                    self.active_item = 1
                    if self.on_open then
                        self.on_open(i, menu)
                    end
                end
                return true
            end
            pos_x = pos_x + #label + 3
        end

        -- 点击其他区域关闭菜单
        if self.active_menu then
            self:close_menu()
        end
    end

    return false
end

-- 设置可见性
function MenuBar:set_visible(visible)
    self.visible = visible
    if not visible then
        self:close_menu()
    end
end

-- 设置焦点
function MenuBar:set_focus(focused)
    self.focused = focused
    if not focused then
        self:close_menu()
    end
end

-- 获取当前状态
function MenuBar:get_state()
    return {
        active_menu = self.active_menu,
        active_item = self.active_item,
    }
end

return MenuBar
