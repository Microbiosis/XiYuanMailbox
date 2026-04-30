--[[
  xiyuan_widget/tree.lua - 树形组件

  提供树形结构展示和选择 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Tree = setmetatable({}, { __index = Widget })
Tree.__index = Tree

-- 创建 Tree 实例
function Tree.new(options)
    local self = setmetatable(Widget.new(options), Tree)

    options = options or {}

    -- 根节点
    self.root = {
        text = "Root",
        children = {},
        expanded = true,
        icon = nil,
        data = nil,
    }

    -- 节点
    self.node_height = options.node_height or 24
    self.indent = options.indent or 20
    self.show_root = options.show_root ~= false

    -- 选择
    self.selection_mode = options.selection_mode or "single"  -- single, multiple
    self.selected_node = nil
    self.selected_nodes = {}

    -- 图标
    self.node_icon = options.node_icon or nil  -- function(node) -> icon

    -- 展开/折叠图标
    self.expander_color = options.expander_color or "#666666"
    self.expanded_icon = options.expanded_icon or "▶"
    self.collapsed_icon = options.collapsed_icon or "▶"

    -- 颜色
    self.colors = {
        background = options.background or "#ffffff",
        foreground = options.foreground or "#000000",
        hover = options.hover_color or "#e0e0e0",
        selection = options.selection_color or "#194d7e",
        selection_text = options.selection_text_color or "#ffffff",
        grid_line = options.grid_line_color or "#e0e0e0",
    }

    -- 滚动
    self.scroll_offset = 0

    -- 事件
    self.on_select_callback = options.on_select or nil
    self.on_expand_callback = options.on_expand or nil
    self.on_collapse_callback = options.on_collapse or nil

    -- 可聚焦
    self.focusable = true

    -- 注册事件
    if self.on_select_callback then
        self:on("select", self.on_select_callback)
    end

    return self
end

-- 添加根节点
function Tree:add_node(text, options)
    options = options or {}
    options.text = text

    local node = self:_create_node(options)
    table.insert(self.root.children, node)

    self:invalidate()
    return node
end

-- 创建节点
function Tree:_create_node(options)
    return {
        text = options.text or "",
        children = options.children or {},
        expanded = options.expanded or false,
        icon = options.icon or nil,
        data = options.data or nil,
        parent = nil,
    }
end

-- 添加子节点
function Tree:add_child_node(parent_node, text, options)
    options = options or {}
    options.text = text

    local node = self:_create_node(options)
    node.parent = parent_node
    table.insert(parent_node.children, node)

    self:invalidate()
    return node
end

-- 移除节点
function Tree:remove_node(node)
    local parent = node.parent or self.root

    for i, child in ipairs(parent.children) do
        if child == node then
            table.remove(parent.children, i)

            -- 清除选中状态
            if self.selected_node == node then
                self.selected_node = nil
            end

            self:invalidate()
            return true
        end
    end

    return false
end

-- 展开节点
function Tree:expand(node)
    if node.expanded then
        return
    end

    node.expanded = true
    self:invalidate()
    self:emit("expand", node)

    if self.on_expand_callback then
        self.on_expand_callback(node)
    end
end

-- 折叠节点
function Tree:collapse(node)
    if not node.expanded then
        return
    end

    node.expanded = false
    self:invalidate()
    self:emit("collapse", node)

    if self.on_collapse_callback then
        self.on_collapse_callback(node)
    end
end

-- 切换展开状态
function Tree:toggle(node)
    if node.expanded then
        self:collapse(node)
    else
        self:expand(node)
    end
end

-- 展开所有
function Tree:expand_all(node)
    node = node or self.root
    node.expanded = true

    for _, child in ipairs(node.children) do
        self:expand_all(child)
    end

    self:invalidate()
end

-- 折叠所有
function Tree:collapse_all(node)
    node = node or self.root
    node.expanded = false

    for _, child in ipairs(node.children) do
        self:collapse_all(child)
    end

    self:invalidate()
end

-- 获取可见节点列表
function Tree:get_visible_nodes()
    local nodes = {}

    local function traverse(node, level)
        -- 跳过根节点（如果配置不显示）
        if node == self.root and not self.show_root then
            -- 不添加
        else
            table.insert(nodes, { node = node, level = level })
        end

        if node.expanded then
            for _, child in ipairs(node.children) do
                traverse(child, level + 1)
            end
        end
    end

    traverse(self.root, 0)
    return nodes
end

-- 获取节点路径
function Tree:get_node_path(node)
    local path = { node }

    while node.parent do
        table.insert(path, 1, node.parent)
        node = node.parent
    end

    return path
end

-- 选择节点
function Tree:select_node(node)
    if self.selection_mode == "single" then
        self.selected_node = node
        self.selected_nodes = { [node] = true }
    else
        self.selected_node = node
        self.selected_nodes[node] = true
    end

    self:ensure_visible(node)
    self:invalidate()

    self:emit("select", node)
    if self.on_select_callback then
        self.on_select_callback(node)
    end
end

-- 清除选择
function Tree:clear_selection()
    self.selected_node = nil
    self.selected_nodes = {}
    self:invalidate()
end

-- 确保节点可见
function Tree:ensure_visible(node)
    local visible = self:get_visible_nodes()

    for i, item in ipairs(visible) do
        if item.node == node then
            local visible_height = self.height
            local item_top = (i - 1) * self.node_height

            if item_top < self.scroll_offset then
                self.scroll_offset = item_top
            elseif item_top + self.node_height > self.scroll_offset + visible_height then
                self.scroll_offset = item_top + self.node_height - visible_height
            end

            self.scroll_offset = math.max(0, self.scroll_offset)
            break
        end
    end
end

-- 获取节点在指定位置
function Tree:_get_node_at(y)
    local visible = self:get_visible_nodes()
    local index = math.floor((y - self.y + self.scroll_offset) / self.node_height) + 1

    if index >= 1 and index <= #visible then
        return visible[index].node, visible[index].level
    end

    return nil, 0
end

-- 点击
function Tree:on_single_click(x, y, button)
    if button == 1 then
        local node, level = self:_get_node_at(y)

        if node then
            -- 检查是否点击在展开/折叠图标区域
            local icon_x = level * self.indent + 4

            if #node.children > 0 and x < icon_x + 16 then
                -- 点击展开/折叠图标
                self:toggle(node)
            else
                -- 选择节点
                self:select_node(node)
            end

            return true
        end
    end

    return false
end

-- 双击
function Tree:on_double_click(x, y, button)
    if button == 1 then
        local node = self:_get_node_at(y)

        if node then
            self:emit("activate", node)

            -- 如果有子节点，切换展开状态
            if #node.children > 0 then
                self:toggle(node)
            end

            return true
        end
    end

    return false
end

-- 键盘
function Tree:on_key_down(key, modifiers)
    local visible = self:get_visible_nodes()
    local current_index = 0

    -- 找到当前选中节点的位置
    for i, item in ipairs(visible) do
        if item.node == self.selected_node then
            current_index = i
            break
        end
    end

    if key == "up" then
        if current_index > 1 then
            self:select_node(visible[current_index - 1].node)
        end
        return true
    elseif key == "down" then
        if current_index < #visible then
            self:select_node(visible[current_index + 1].node)
        end
        return true
    elseif key == "left" then
        if self.selected_node and not self.selected_node.expanded and #self.selected_node.children > 0 then
            self:expand(self.selected_node)
        elseif self.selected_node and self.selected_node.parent then
            self:select_node(self.selected_node.parent)
        end
        return true
    elseif key == "right" then
        if self.selected_node and self.selected_node.expanded and #self.selected_node.children > 0 then
            self:select_node(self.selected_node.children[1])
        elseif self.selected_node and #self.selected_node.children > 0 then
            self:expand(self.selected_node)
        end
        return true
    elseif key == "home" then
        if #visible > 0 then
            self:select_node(visible[1].node)
        end
        return true
    elseif key == "end" then
        if #visible > 0 then
            self:select_node(visible[#visible].node)
        end
        return true
    elseif key == "enter" or key == "space" then
        if self.selected_node then
            self:toggle(self.selected_node)
        end
        return true
    end

    return Widget.on_key_down(self, key, modifiers)
end

-- 滚轮
function Tree:on_wheel(x, y, delta)
    local scroll_step = self.node_height
    self.scroll_offset = self.scroll_offset + delta * scroll_step

    local visible = self:get_visible_nodes()
    local max_scroll = math.max(0, #visible * self.node_height - self.height)

    self.scroll_offset = math.max(0, math.min(self.scroll_offset, max_scroll))
    self:invalidate()

    return true
end

-- 获取首选尺寸
function Tree:get_preferred_size()
    local visible = self:get_visible_nodes()
    local max_depth = 0
    local max_width = 0

    for _, item in ipairs(visible) do
        max_depth = math.max(max_depth, item.level)
        max_width = math.max(max_width, #item.node.text * 8 + item.level * self.indent + 30)
    end

    local height = math.min(#visible, 10) * self.node_height

    return {
        width = math.max(max_width, 150),
        height = height,
    }
end

-- 渲染自身
function Tree:_render_self(context)
    -- 背景
    context:fill_rect(0, 0, self.width, self.height, self.colors.background)

    -- 边框
    context:draw_rect(0, 0, self.width, self.height, self.colors.grid_line)

    -- 可见节点
    local visible = self:get_visible_nodes()
    local start_index = math.floor(self.scroll_offset / self.node_height)
    local offset_y = -(self.scroll_offset % self.node_height)

    for i = start_index + 1, #visible do
        local item = visible[i]
        local y = offset_y + (i - start_index - 1) * self.node_height

        if y > self.height then
            break
        end

        local node = item.node
        local level = item.level

        -- 背景
        local bg_color = self.colors.background
        if self.selected_node == node then
            bg_color = self.colors.selection
        elseif self.hovered_node == node then
            bg_color = self.colors.hover
        end

        context:fill_rect(0, y, self.width, self.node_height, bg_color)

        -- 绘制网格线
        context:draw_line(0, y + self.node_height, self.width, y + self.node_height, self.colors.grid_line)

        -- 绘制展开/折叠图标
        local icon_x = level * self.indent + 4
        local icon_y = y + math.floor((self.node_height - 12) / 2)

        if #node.children > 0 then
            local icon = node.expanded and self.expanded_icon or self.collapsed_icon
            context:draw_text(icon_x, icon_y, icon, self.expander_color)
        end

        -- 绘制图标
        if self.node_icon then
            local icon = self.node_icon(node)
            if icon then
                local icon_size = 16
                context:draw_icon(icon, icon_x + 16, y + math.floor((self.node_height - icon_size) / 2), icon_size, icon_size, self.colors.foreground)
            end
        end

        -- 绘制文本
        local text_x = icon_x + (#node.children > 0 and 20 or 4)
        local text_y = y + math.floor((self.node_height - 16) / 2)
        local text_color = self.selected_node == node and self.colors.selection_text or self.colors.foreground

        context:draw_text(text_x, text_y, node.text, text_color)
    end
end

-- 鼠标移动
function Tree:on_mouse_move(x, y, button)
    local old_hover = self.hovered_node
    self.hovered_node = self:_get_node_at(y)

    if old_hover ~= self.hovered_node then
        self:invalidate()
    end

    return false
end

-- 获取组件类型
function Tree:get_type()
    return "tree"
end

return Tree
