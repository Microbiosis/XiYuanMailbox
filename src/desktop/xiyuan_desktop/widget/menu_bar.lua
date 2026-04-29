---
--- 汐源邮箱桌面组件 - 菜单栏
---

local xiyuan_desktop_menu_bar = {}
local _M = xiyuan_desktop_menu_bar

_M._VERSION = "2.0.0"

-- ============================================
-- 菜单栏
-- ============================================

local MenuBar = {}
MenuBar.__index = MenuBar

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, List)

    -- 菜单
    self.menus = options.menus or {}
    self.active_menu = nil
    self.active_item = nil

    -- 尺寸
    self.height = options.height or 28
    self.item_width = 100

    -- 样式
    self.colors = options.colors or {
        bg = 0x2E,
        fg = 0xFF,
        hover_bg = 0x3E,
        active_bg = 0x27,
        separator = 0x3E,
    }

    -- 弹出菜单
    self.popup = nil

    -- 回调
    self.on_menu_select = options.on_menu_select

    return self
end

function MenuBar:add_menu(menu)
    -- menu: {title, items: {text, shortcut?, checked?, enabled?, action?}}
    table.insert(self.menus, menu)
end

function MenuBar:get_menus()
    return self.menus
end

function MenuBar:measure()
    return 0, self.height
end

function MenuBar:_render_content()
    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self.height, self.colors.bg)

    -- 菜单项
    local x = self._x

    for i, menu in ipairs(self.menus) do
        local is_active = self.active_menu == i
        local text = menu.title

        if is_active then
            self:_draw_rect(x, self._y, self.item_width, self.height, self.colors.active_bg)
        elseif self:_is_hover(x, self._y, self.item_width, self.height) then
            self:_draw_rect(x, self._y, self.item_width, self.height, self.colors.hover_bg)
        end

        self:_draw_text(text, x + 8, self._y + 6, self.colors.fg)
        x = x + self.item_width
    end
end

function MenuBar:_is_hover(x, y, w, h)
    return false  -- 需要鼠标位置追踪
end

-- ============================================
-- 输入处理
-- ============================================

function MenuBar:_on_mouse_press(event)
    local x = self._x
    local clicked_menu = nil

    for i, menu in ipairs(self.menus) do
        if event.x >= x and event.x < x + self.item_width then
            clicked_menu = i
            break
        end
        x = x + self.item_width
    end

    if clicked_menu then
        if self.active_menu == clicked_menu then
            self.active_menu = nil
            self.popup = nil
        else
            self.active_menu = clicked_menu
            self.popup = self:_create_popup(clicked_menu)
        end
    else
        self.active_menu = nil
        self.popup = nil
    end

    return true
end

function MenuBar:_create_popup(menu_index)
    local menu = self.menus[menu_index]
    if not menu then return nil end

    return {
        x = self._x + (menu_index - 1) * self.item_width,
        y = self._y + self.height,
        items = menu.items,
    }
end

-- ============================================
-- 绘制工具
-- ============================================

function MenuBar:_draw_rect(x, y, w, h, color)
end

function MenuBar:_draw_text(text, x, y, color)
end

return _M
