---
--- 汐源邮箱桌面组件 - 树形视图
---

local xiyuan_desktop_tree = {}
local _M = xiyuan_desktop_tree

_M._VERSION = "2.0.0"

-- ============================================
-- 树形视图
-- ============================================

local Tree = {}
Tree.__index = Tree

function _M.create(options)
    options = options or {}
    options.focusable = true

    local self = setmetatable({}, List)

    -- 根节点
    self.root = options.root or nil

    -- 展开状态
    self.expanded = {}

    -- 缩进
    self.indent = options.indent or 20

    -- 图标
    self.icons = options.icons or {
        expanded = "▼",
        collapsed = "▶",
        leaf = "○",
        folder = "📁",
        file = "📄",
    }

    -- 尺寸
    self.row_height = options.row_height or 24

    return self
end

function Tree:set_items(items)
    -- items 是树形结构: {text, children?, icon?, data?}
    self.root = {children = items or {}, expanded = true}
    self.selected_index = 0
    self.scroll_y = 0
end

function Tree:get_flat_items()
    local items = {}
    local function flatten(node, level)
        if not node then return end

        for _, child in ipairs(node.children or {}) do
            table.insert(items, {
                node = child,
                level = level,
                has_children = child.children and #child.children > 0,
            })

            if self.expanded[child] and child.children then
                flatten(child, level + 1)
            end
        end
    end

    flatten(self.root, 0)
    return items
end

function Tree:_render_content()
    local x = self._x
    local y = self._y

    local items = self:get_flat_items()

    -- 计算可见行
    local content_height = self._height
    self.visible_count = math.floor(content_height / self.row_height)

    -- 渲染可见行
    local start_index = self.scroll_y + 1
    local end_index = math.min(start_index + self.visible_count - 1, #items)

    for i = start_index, end_index do
        local item = items[i]
        local row_y = y + (i - start_index) * self.row_height
        self:_render_tree_row(item, i, x, row_y)
    end

    -- 边框
    self:_draw_rect_border(x, self._y, self._width, self._height, 1, self.colors.border)
end

function Tree:_render_tree_row(item, index, x, y)
    local is_selected = self.selected_index == index
    local is_hover = self.hover_index == index

    -- 背景
    local bg_color = self.colors.row_bg
    if is_selected then
        bg_color = self.colors.row_selected_bg
    elseif is_hover then
        bg_color = self.colors.row_hover_bg
    end

    self:_draw_rect(x + 1, y, self._width - 2, self.row_height, bg_color)

    -- 缩进
    local text_x = x + 4 + item.level * self.indent

    -- 展开/折叠图标
    local icon = self.icons.leaf
    if item.has_children then
        icon = self.expanded[item.node] and self.icons.expanded or self.icons.collapsed
    end

    self:_draw_text(icon, text_x, y + (self.row_height - 14) / 2, 0xA0)
    text_x = text_x + 16

    -- 节点图标
    local node_icon = item.node.icon or (item.has_children and self.icons.folder or self.icons.file)
    self:_draw_text(node_icon, text_x, y + (self.row_height - 14) / 2, 0xFF)
    text_x = text_x + 20

    -- 文本
    local text = item.node.text or "Untitled"
    local text_color = is_selected and self.colors.row_selected_fg or 0xFF
    self:_draw_text(text, text_x, y + (self.row_height - 14) / 2, text_color)
end

function Tree:_on_mouse_press(event)
    local items = self:get_flat_items()
    local row = self:_get_row_at(event.y)

    if row and row <= #items then
        local item = items[row]

        -- 检查是否点击了展开/折叠图标
        local click_x = event.x - self._x - 4 - item.level * self.indent
        if click_x >= 0 and click_x < 16 then
            if item.has_children then
                self.expanded[item.node] = not self.expanded[item.node]
            end
        else
            self.selected_index = row
            if self.on_select then
                self.on_select(self, item.node, row)
            end
        end
    end

    return true
end

function Tree:_on_double_click(event)
    local items = self:get_flat_items()
    local row = self:_get_row_at(event.y)

    if row and row <= #items then
        local item = items[row]

        if item.has_children then
            self.expanded[item.node] = not self.expanded[item.node]
        elseif self.on_activate then
            self.on_activate(self, item.node, row)
        end
    end

    return true
end

function Tree:expand(node)
    if node then
        self.expanded[node] = true
    end
end

function Tree:collapse(node)
    if node then
        self.expanded[node] = false
    end
end

function Tree:toggle(node)
    if node then
        self.expanded[node] = not self.expanded[node]
    end
end

function Tree:expand_all()
    local function expand_node(node)
        if node.children and #node.children > 0 then
            self.expanded[node] = true
            for _, child in ipairs(node.children) do
                expand_node(child)
            end
        end
    end

    expand_node(self.root)
end

function Tree:collapse_all()
    self.expanded = {}
end

-- ============================================
-- 绘制工具
-- ============================================

function Tree:_draw_rect(x, y, w, h, color)
end

function Tree:_draw_rect_border(x, y, w, h, bw, color)
end

function Tree:_draw_text(text, x, y, color)
end

return _M
