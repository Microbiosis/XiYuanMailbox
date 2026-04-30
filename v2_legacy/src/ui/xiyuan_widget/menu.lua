--[[
  xiyuan_widget/menu.lua - 菜单组件

  提供下拉菜单和菜单栏 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local MenuItem = require("src.ui.xiyuan_widget.menu_item")

local Menu = setmetatable({}, { __index = Widget })
Menu.__index = Menu

-- 创建 Menu 实例
function Menu.new(options)
    local self = setmetatable(Widget.new(options), Menu)

    options = options or {}

    -- 菜单项
    self.items = {}

    -- 样式
    self.item_height = options.item_height or 28
    self.menu_width = options.menu_width or 200

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        hover = options.hover_color or "#e0e0e0",
        disabled = options.disabled_color or "#a0a0a0",
        separator = options.separator_color or "#d0d0d0",
        shortcut_text = options.shortcut_color or "#808080",
    }

    -- 悬停索引
    self.hovered_index = 0
    self.active_submenu = nil

    return self
end

-- 添加菜单项
function Menu:add_item(options)
    options = options or {}
    options.parent_menu = self

    local item = MenuItem.new(options)
    table.insert(self.items, item)

    self:invalidate()
    return item
end

-- 添加分隔符
function Menu:add_separator()
    table.insert(self.items, {
        type = "separator",
        parent_menu = self,
    })
    self:invalidate()
    return self
end

-- 清空菜单项
function Menu:clear()
    self.items = {}
    self:invalidate()
end

-- 获取菜单项
function Menu:get_item(index)
    return self.items[index]
end

-- 获取菜单项数量
function Menu:get_item_count()
    return #self.items
end

-- 显示子菜单
function Menu:show_submenu(item)
    if item.submenu then
        self.active_submenu = item.submenu
        self.active_submenu:show_at(item)
    end
end

-- 隐藏子菜单
function Menu:hide_submenu()
    if self.active_submenu then
        self.active_submenu:hide()
        self.active_submenu = nil
    end
end

-- 在指定位置显示
function Menu:show_at(x, y)
    self.x = x
    self.y = y
    self.width = self.menu_width
    self.height = self:_calculate_height()
    self.visible = true
    self.hovered_index = 0
    self:invalidate()
end

-- 隐藏
function Menu:hide()
    self:hide_submenu()
    self.visible = false
    self:invalidate()
end

-- 计算高度
function Menu:_calculate_height()
    local h = 0
    for _, item in ipairs(self.items) do
        if item.type == "separator" then
            h = h + 8
        else
            h = h + self.item_height
        end
    end
    return h + 4  -- 上下各 2px padding
end

-- 获取项索引
function Menu:_get_item_index_at(y)
    local item_y = 2  -- 顶部 padding

    for i, item in ipairs(self.items) do
        if item.type == "separator" then
            item_y = item_y + 8
        else
            if y >= item_y and y < item_y + self.item_height then
                return i
            end
            item_y = item_y + self.item_height
        end
    end

    return 0
end

-- 鼠标移动
function Menu:on_mouse_move(x, y, button)
    local index = self:_get_item_index_at(y)

    if index > 0 then
        local item = self.items[index]
        if item.type ~= "separator" and item:is_enabled() then
            if self.hovered_index ~= index then
                self.hovered_index = index
                self:invalidate()

                -- 显示子菜单
                if item.submenu then
                    self:show_submenu(item)
                else
                    self:hide_submenu()
                end
            end
        end
    end

    return false
end

-- 点击
function Menu:on_single_click(x, y, button)
    local index = self:_get_item_index_at(y)

    if index > 0 then
        local item = self.items[index]
        if item.type ~= "separator" and item:is_enabled() then
            if item.submenu then
                self:show_submenu(item)
            else
                self:emit("select", item)
                item:activate()
                self:hide()
            end
        end
        return true
    end

    return false
end

-- 键盘
function Menu:on_key_down(key, modifiers)
    if key == "up" then
        self.hovered_index = math.max(1, self.hovered_index - 1)
        self:invalidate()
        return true
    elseif key == "down" then
        self.hovered_index = math.min(#self.items, self.hovered_index + 1)
        self:invalidate()
        return true
    elseif key == "enter" or key == "space" then
        if self.hovered_index > 0 then
            local item = self.items[self.hovered_index]
            if item.type ~= "separator" and item:is_enabled() then
                if item.submenu then
                    self:show_submenu(item)
                else
                    self:emit("select", item)
                    item:activate()
                    self:hide()
                end
            end
        end
        return true
    elseif key == "escape" then
        self:hide()
        return true
    end

    return false
end

-- 获取首选尺寸
function Menu:get_preferred_size()
    return {
        width = self.menu_width,
        height = self:_calculate_height(),
    }
end

-- 渲染自身
function Menu:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 边框
    context:draw_rect(0, 0, self.width, self.height, "#a0a0a0")

    -- 菜单项
    local item_y = 2

    for i, item in ipairs(self.items) do
        local is_hovered = (i == self.hovered_index)

        if item.type == "separator" then
            context:draw_line(4, item_y + 4, self.width - 4, item_y + 4, self.colors.separator)
            item_y = item_y + 8
        else
            -- 悬停背景
            if is_hovered then
                context:fill_rect(1, item_y, self.width - 2, self.item_height, self.colors.hover)
            end

            -- 文本
            local text_color = item:is_enabled() and "#000000" or self.colors.disabled
            local text_y = item_y + math.floor((self.item_height - 16) / 2)

            -- 子菜单箭头
            if item.submenu then
                context:draw_text(self.width - 20, text_y, "▶", text_color)
            end

            -- 文本
            context:draw_text(8, text_y, item.text, text_color)

            -- 快捷键
            if item.shortcut then
                local shortcut_text = item.shortcut
                local shortcut_x = self.width - 8 - #shortcut_text * 7
                context:draw_text(shortcut_x, text_y, shortcut_text, self.colors.shortcut_text)
            end

            item_y = item_y + self.item_height
        end
    end
end

-- MenuItem 类
local MenuItem = {}
MenuItem.__index = MenuItem

function MenuItem.new(options)
    local self = setmetatable({}, MenuItem)

    self.text = options.text or ""
    self.shortcut = options.shortcut or nil
    self.icon = options.icon or nil
    self.enabled = options.enabled ~= false
    self.checked = options.checked or false
    self.radio = options.radio or false
    self.submenu = options.submenu or nil
    self.callback = options.callback or nil
    self.data = options.data or nil
    self.type = "normal"

    self.parent_menu = options.parent_menu

    return self
end

function MenuItem:is_enabled()
    return self.enabled
end

function MenuItem:set_enabled(enabled)
    self.enabled = enabled
end

function MenuItem:is_checked()
    return self.checked
end

function MenuItem:set_checked(checked)
    self.checked = checked
end

function MenuItem:activate()
    if self.callback then
        self.callback(self)
    end
end

-- MenuBar 类
local MenuBar = setmetatable({}, { __index = Widget })
MenuBar.__index = MenuBar

function MenuBar.new(options)
    local self = setmetatable(Widget.new(options), MenuBar)

    options = options or {}

    self.menus = {}
    self.active_menu = nil
    self.hovered_index = 0
    self.item_width = options.item_width or 100
    self.item_height = options.item_height or 28

    self.colors = {
        background = options.background or "#e0e0e0",
        hover = options.hover_color or "#d0d0d0",
        active = options.active_color or "#c0c0c0",
        text = options.text_color or "#000000",
    }

    return self
end

function MenuBar:add_menu(title)
    local menu = Menu.new()
    menu.title = title

    table.insert(self.menus, menu)
    self:add_child(menu)

    self:invalidate()
    return menu
end

function MenuBar:get_menu(index)
    return self.menus[index]
end

function MenuBar:clear()
    self.menus = {}
    self:clear_children()
    self.invalidate()
end

function MenuBar:on_mouse_move(x, y, button)
    local index = math.floor(x / self.item_width) + 1

    if index >= 1 and index <= #self.menus then
        if self.hovered_index ~= index then
            self.hovered_index = index
            self:invalidate()

            -- 显示菜单
            if self.active_menu then
                self.active_menu:hide()
            end
            self.active_menu = self.menus[index]
            self.active_menu:show_at(index - 1, self.item_width, self.item_height)
        end
    end

    return false
end

function MenuBar:on_mouse_down(x, y, button)
    if button == 1 then
        local index = math.floor(x / self.item_width) + 1

        if index >= 1 and index <= #self.menus then
            if self.active_menu == self.menus[index] then
                self.active_menu:hide()
                self.active_menu = nil
            else
                if self.active_menu then
                    self.active_menu:hide()
                end
                self.active_menu = self.menus[index]
                self.active_menu:show_at(index - 1, self.item_width, self.item_height)
            end
            self.hovered_index = index
            self:invalidate()
        end

        return true
    end

    return false
end

function MenuBar:get_preferred_size()
    return {
        width = #self.menus * self.item_width,
        height = self.item_height,
    }
end

function MenuBar:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 菜单项
    for i, menu in ipairs(self.menus) do
        local x = (i - 1) * self.item_width
        local is_hovered = (i == self.hovered_index)
        local is_active = (self.active_menu == menu)

        if is_hovered or is_active then
            context:fill_rect(x + 1, 0, self.item_width - 2, self.height, is_active and self.colors.active or self.colors.hover)
        end

        local text_x = x + math.floor((self.item_width - #menu.title * 8) / 2)
        local text_y = math.floor((self.height - 16) / 2)

        context:draw_text(text_x, text_y, menu.title, self.colors.text)
    end

    -- 下边框
    context:draw_line(0, self.height - 1, self.width, self.height - 1, "#a0a0a0")
end

-- 工厂函数
function Menu.menu(options)
    return Menu.new(options)
end

function Menu.menu_bar(options)
    return MenuBar.new(options)
end

Menu.MenuItem = MenuItem
Menu.MenuBar = MenuBar

return Menu
