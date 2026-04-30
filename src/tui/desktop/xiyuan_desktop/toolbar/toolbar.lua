--[[
  xiyuan_desktop/toolbar/toolbar.lua - 工具栏组件

  提供完整的工具栏界面，支持多种样式和布局
]]

local Toolbar = {}
Toolbar.__index = Toolbar

-- 工具栏样式
local TOOLBAR_STYLE = {
    ICON_ONLY = "icon_only",
    TEXT_ONLY = "text_only",
    ICON_TEXT = "icon_text",
    TEXT_BOTTOM = "text_bottom",  -- 图标在上，文字在下
}

-- 对齐方式
local ALIGN = {
    LEFT = "left",
    CENTER = "center",
    RIGHT = "right",
}

-- 创建工具栏
function Toolbar.new(config)
    local self = setmetatable({}, Toolbar)

    self.items = {}              -- 工具项列表
    self.x = config.x or 0
    self.y = config.y or 0
    self.width = config.width or 0  -- 0 = 自动
    self.height = config.height or 3
    self.style = config.style or TOOLBAR_STYLE.ICON_TEXT
    self.align = config.align or ALIGN.LEFT
    self.visible = true
    self.enabled = true
    self.focused = false
    self.active_index = 1
    self.show_border = config.show_border ~= false
    self.icons = config.icons or {}  -- 图标映射

    -- 回调
    self.on_click = config.on_click
    self.on_tool_select = config.on_tool_select

    -- 计算布局
    self.item_positions = {}  -- 每个项的位置 { x, width }

    return self
end

-- 添加工具按钮
function Toolbar:add_button(button)
    table.insert(self.items, button)
    return self
end

-- 添加分隔符
function Toolbar:add_separator(config)
    table.insert(self.items, {
        type = "separator",
        width = config and config.width or 2,
    })
    return self
end

-- 添加弹簧（推动后续项到右边）
function Toolbar:add_spacer()
    table.insert(self.items, {
        type = "spacer",
    })
    return self
end

-- 渲染工具栏
function Toolbar:render(screen, offset_x, offset_y)
    if not self.visible then
        return
    end

    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    -- 背景
    screen:fill(x, y, self.width, self.height, "░")

    -- 边框
    if self.show_border then
        screen:set(x, y, "┌")
        screen:set(x + self.width - 1, y, "┐")
        screen:set(x, y + self.height - 1, "└")
        screen:set(x + self.width - 1, y + self.height - 1, "┘")

        if self.height > 2 then
            screen:set(x, y + 1, "│")
            screen:set(x + self.width - 1, y + 1, "│")
            screen:set(x, y + self.height - 2, "│")
            screen:set(x + self.width - 1, y + self.height - 2, "│")
        end
    end

    -- 渲染工具项
    local content_x = x + 1
    self.item_positions = {}

    for i, item in ipairs(self.items) do
        if item.type == "spacer" then
            content_x = content_x + 20  -- 弹簧占位
            table.insert(self.item_positions, { x = content_x, width = 0 })
        elseif item.type == "separator" then
            local sep_x = content_x + math.floor(item.width / 2) - 1
            for row = 1, self.height - 2 do
                screen:set(sep_x, y + 1 + row, "│")
            end
            content_x = content_x + item.width
            table.insert(self.item_positions, { x = sep_x, width = 1 })
        else
            local item_width = self:_get_item_width(item)
            local item_x = content_x

            self:_render_item(screen, item, item_x, y)

            self.item_positions[i] = { x = item_x, width = item_width }
            content_x = content_x + item_width
        end
    end
end

-- 获取项宽度
function Toolbar:_get_item_width(item)
    if item.width then
        return item.width
    end

    local icon_width = 3
    local text_width = #item.label + 2

    if self.style == TOOLBAR_STYLE.ICON_ONLY then
        return icon_width
    elseif self.style == TOOLBAR_STYLE.TEXT_ONLY then
        return text_width
    elseif self.style == TOOLBAR_STYLE.TEXT_BOTTOM then
        return math.max(icon_width, text_width)
    else
        return icon_width + text_width
    end
end

-- 渲染单个工具项
function Toolbar:_render_item(screen, item, item_x, item_y)
    local is_active = (self.focused and self.active_index == self:_get_item_index(item))
    local is_hovered = item.hovered
    local is_pressed = item.pressed
    local icon = item.icon or self.icons[item.id] or "●"
    local label = item.label or ""
    local enabled = item.enabled ~= false

    local item_width = self:_get_item_width(item)

    if is_pressed then
        -- 按下状态
        screen:fill(item_x, item_y, item_width, self.height - 1, "█")
    elseif is_active or is_hovered then
        -- 激活/悬停状态
        screen:fill(item_x, item_y, item_width, self.height - 1, "▓")
    end

    -- 内容
    if self.style == TOOLBAR_STYLE.ICON_TEXT then
        screen:set(item_x, item_y + 1, icon)
        screen:set(item_x + 4, item_y + 1, enabled and label or "○" .. label)
    elseif self.style == TOOLBAR_STYLE.ICON_ONLY then
        screen:set(item_x + 1, item_y + 1, enabled and icon or "○")
    elseif self.style == TOOLBAR_STYLE.TEXT_ONLY then
        screen:set(item_x, item_y + 1, enabled and label or "○" .. label)
    elseif self.style == TOOLBAR_STYLE.TEXT_BOTTOM then
        screen:set(item_x + math.floor(item_width / 2) - 1, item_y + 1, icon)
        screen:set(item_x, item_y + 2, label)
    end

    -- 禁用状态
    if not enabled then
        screen:set(item_x, item_y + 1, "○")
    end
end

-- 获取项索引
function Toolbar:_get_item_index(item)
    for i, it in ipairs(self.items) do
        if it == item then
            return i
        end
    end
    return 0
end

-- 处理按键
function Toolbar:handle_keypress(key)
    if not self.visible or not self.enabled then
        return false
    end

    if key == "Left" or key == "Alt-Left" then
        self:_select_prev()
        return true
    elseif key == "Right" or key == "Alt-Right" then
        self:_select_next()
        return true
    elseif key == "Enter" or key == " " then
        return self:_activate_item()
    elseif key == "Home" then
        self.active_index = 1
        return true
    elseif key == "End" then
        self.active_index = #self.items
        return true
    end

    -- 快捷键
    for i, item in ipairs(self.items) do
        if item.shortcut and key == item.shortcut then
            return self:_activate_item_at(i)
        end
    end

    return false
end

-- 选择上一项
function Toolbar:_select_prev()
    repeat
        self.active_index = self.active_index - 1
        if self.active_index < 1 then
            self.active_index = #self.items
        end
    until self:_is_selectable(self.active_index)
end

-- 选择下一项
function Toolbar:_select_next()
    repeat
        self.active_index = self.active_index + 1
        if self.active_index > #self.items then
            self.active_index = 1
        end
    until self:_is_selectable(self.active_index)
end

-- 检查项是否可选
function Toolbar:_is_selectable(index)
    local item = self.items[index]
    return item and item.type ~= "separator" and item.type ~= "spacer" and item.enabled ~= false
end

-- 激活项
function Toolbar:_activate_item()
    return self:_activate_item_at(self.active_index)
end

-- 激活指定项
function Toolbar:_activate_item_at(index)
    local item = self.items[index]
    if not item or not self:_is_selectable(index) then
        return false
    end

    -- 按下效果
    item.pressed = true
    self:render(nil, 0, 0)

    -- 延迟恢复
    os.execute("sleep 0.05")  -- 简化实现

    item.pressed = false

    -- 执行动作
    if item.action then
        item.action(item)
    end

    if self.on_click then
        self.on_click(index, item)
    end

    return true
end

-- 鼠标交互
function Toolbar:handle_click(x, y)
    if not self.visible or not self.enabled then
        return false
    end

    -- 检查点击位置
    for i, pos in ipairs(self.item_positions) do
        if x >= pos.x and x < pos.x + pos.width then
            local item = self.items[i]
            if self:_is_selectable(i) then
                self.active_index = i
                return self:_activate_item_at(i)
            end
            return false
        end
    end

    return false
end

-- 鼠标悬停
function Toolbar:handle_mouse_move(x, y)
    if not self.visible then
        return false
    end

    for i, pos in ipairs(self.item_positions) do
        if x >= pos.x and x < pos.x + pos.width then
            local item = self.items[i]
            if item then
                local was_hovered = item.hovered
                item.hovered = true

                if self:_is_selectable(i) then
                    self.active_index = i
                end

                return was_hovered ~= item.hovered
            end
        elseif self.items[i] then
            self.items[i].hovered = false
        end
    end

    return false
end

-- 获取项
function Toolbar:get_item(index)
    return self.items[index]
end

-- 启用/禁用项
function Toolbar:set_item_enabled(index, enabled)
    if self.items[index] then
        self.items[index].enabled = enabled
    end
end

-- 设置项可见性
function Toolbar:set_item_visible(index, visible)
    if self.items[index] then
        self.items[index].visible = visible
    end
end

-- 清空
function Toolbar:clear()
    self.items = {}
    self.active_index = 1
end

-- 工厂方法
function Toolbar.create_email_toolbar(config)
    local toolbar = Toolbar.new({
        style = TOOLBAR_STYLE.ICON_TEXT,
        on_click = config.on_click,
    })

    toolbar:add_button({
        id = "compose",
        icon = "✉",
        label = "撰写",
        tooltip = "写新邮件",
        action = config.on_compose,
    })

    toolbar:add_separator()

    toolbar:add_button({
        id = "reply",
        icon = "↶",
        label = "回复",
        tooltip = "回复发件人",
        action = config.on_reply,
    })

    toolbar:add_button({
        id = "forward",
        icon = "↷",
        label = "转发",
        tooltip = "转发邮件",
        action = config.on_forward,
    })

    toolbar:add_separator()

    toolbar:add_button({
        id = "archive",
        icon = "▣",
        label = "归档",
        tooltip = "归档邮件",
        action = config.on_archive,
    })

    toolbar:add_button({
        id = "delete",
        icon = "✕",
        label = "删除",
        tooltip = "删除邮件",
        action = config.on_delete,
    })

    toolbar:add_button({
        id = "spam",
        icon = "⚠",
        label = "垃圾",
        tooltip = "标记为垃圾邮件",
        action = config.on_spam,
    })

    toolbar:add_separator()

    toolbar:add_button({
        id = "mark_read",
        icon = "✓",
        label = "已读",
        tooltip = "标记为已读",
        action = config.on_mark_read,
    })

    toolbar:add_button({
        id = "mark_unread",
        icon = "○",
        label = "未读",
        tooltip = "标记为未读",
        action = config.on_mark_unread,
    })

    toolbar:add_spacer()

    toolbar:add_button({
        id = "search",
        icon = "🔍",
        label = "搜索",
        tooltip = "搜索邮件",
        action = config.on_search,
    })

    return toolbar
end

function Toolbar.create_format_toolbar(config)
    local toolbar = Toolbar.new({
        style = TOOLBAR_STYLE.ICON_ONLY,
        height = 2,
    })

    toolbar:add_button({
        id = "bold",
        icon = "𝐁",
        tooltip = "粗体 (Ctrl+B)",
        action = config.on_bold,
    })

    toolbar:add_button({
        id = "italic",
        icon = "𝐼",
        tooltip = "斜体 (Ctrl+I)",
        action = config.on_italic,
    })

    toolbar:add_button({
        id = "underline",
        icon = "U̲",
        tooltip = "下划线 (Ctrl+U)",
        action = config.on_underline,
    })

    toolbar:add_separator()

    toolbar:add_button({
        id = "link",
        icon = "🔗",
        tooltip = "插入链接",
        action = config.on_link,
    })

    toolbar:add_button({
        id = "image",
        icon = "🖼",
        tooltip = "插入图片",
        action = config.on_image,
    })

    toolbar:add_button({
        id = "attach",
        icon = "📎",
        tooltip = "添加附件",
        action = config.on_attach,
    })

    return toolbar
end

Toolbar.STYLE = TOOLBAR_STYLE
Toolbar.ALIGN = ALIGN

return Toolbar
