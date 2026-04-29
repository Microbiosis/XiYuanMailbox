---
--- 汐源邮箱桌面组件 - 工具栏
---

local xiyuan_desktop_tool_bar = {}
local _M = xiyuan_desktop_tool_bar

_M._VERSION = "2.0.0"

-- ============================================
-- 工具栏
-- ============================================

local ToolBar = {}
ToolBar.__index = ToolBar

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, List)

    -- 工具项
    self.items = options.items or {}

    -- 布局
    self.icon_size = options.icon_size or 20
    self.spacing = options.spacing or 4
    self.padding = options.padding or 4

    -- 尺寸
    self.height = self.icon_size + self.padding * 2

    -- 样式
    self.colors = options.colors or {
        bg = 0x2E,
        separator = 0x3E,
        hover_bg = 0x3A,
    }

    -- 回调
    self.on_item_click = options.on_item_click

    return self
end

function ToolBar:add_item(item)
    -- item: {id, icon, text?, tooltip?, action?, separator?}
    table.insert(self.items, item)
end

function ToolBar:add_separator()
    table.insert(self.items, {separator = true})
end

function ToolBar:get_items()
    return self.items
end

function ToolBar:measure()
    return 0, self.height
end

function ToolBar:_render_content()
    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self.height, self.colors.bg)

    -- 工具项
    local x = self._x + self.padding

    for _, item in ipairs(self.items) do
        if item.separator then
            -- 分隔线
            self:_draw_rect(x, self._y + 4, 1, self.height - 8, self.colors.separator)
            x = x + self.spacing + 1
        else
            -- 工具按钮
            local width = self.icon_size
            if item.text then
                width = width + self:_measure_text(item.text) + 8
            end

            if self:_is_item_hover(item) then
                self:_draw_rect(x - 2, self._y + 2, width + 4, self.height - 4, self.colors.hover_bg)
            end

            -- 图标
            if item.icon then
                self:_draw_text(item.icon, x + 2, self._y + self.padding + 2, 0xFF)
            end

            -- 文字
            if item.text then
                self:_draw_text(item.text, x + self.icon_size, self._y + self.padding + 4, 0xFF)
            end

            x = x + width + self.spacing
        end
    end
end

function ToolBar:_is_item_hover(item)
    return false  -- 需要鼠标追踪
end

function ToolBar:_measure_text(text)
    return #text * 8
end

-- ============================================
-- 绘制工具
-- ============================================

function ToolBar:_draw_rect(x, y, w, h, color)
end

function ToolBar:_draw_text(text, x, y, color)
end

return _M
