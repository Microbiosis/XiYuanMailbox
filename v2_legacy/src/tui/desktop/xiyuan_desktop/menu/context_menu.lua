--[[
  xiyuan_desktop/menu/context_menu.lua - 上下文菜单组件

  提供右键上下文菜单、弹出菜单等功能
]]

local ContextMenu = {}
ContextMenu.__index = ContextMenu

-- 创建上下文菜单
function ContextMenu.new(config)
    local self = setmetatable({}, ContextMenu)

    self.items = config.items or {}
    self.x = config.x or 0
    self.y = config.y or 0
    self.width = 0
    self.height = 0
    self.visible = false
    self.active_item = 1
    self.parent = config.parent       -- 父菜单（用于子菜单）
    self.on_select = config.on_select
    self.on_close = config.on_close

    -- 计算尺寸
    self:_calculate_size()

    return self
end

-- 添加菜单项
function ContextMenu:add_item(item)
    table.insert(self.items, item)
    self:_calculate_size()
    return self
end

-- 添加分隔线
function ContextMenu:add_separator()
    table.insert(self.items, { type = "separator" })
    self:_calculate_size()
    return self
end

-- 计算尺寸
function ContextMenu:_calculate_size()
    self.width = 2  -- 边框
    self.height = 2  -- 上下边框

    for _, item in ipairs(self.items) do
        self.height = self.height + 1
        local text = self:_get_item_text(item)
        self.width = math.max(self.width, #text + 4)
    end
end

-- 获取项文本
function ContextMenu:_get_item_text(item)
    if item.type == "separator" then
        return ""
    end
    local text = item.label or ""
    if item.shortcut then
        text = text .. "  " .. item.shortcut
    end
    return text
end

-- 显示菜单
function ContextMenu:show(x, y, screen_width, screen_height)
    self.x = x or 0
    self.y = y or 0
    self.active_item = 1

    -- 边界调整
    if self.x + self.width > screen_width then
        self.x = screen_width - self.width
    end
    if self.y + self.height > screen_height then
        self.y = screen_height - self.height
    end

    self.visible = true
end

-- 隐藏菜单
function ContextMenu:hide()
    self.visible = false
    self.active_item = 1
end

-- 渲染菜单
function ContextMenu:render(screen, offset_x, offset_y)
    if not self.visible then
        return
    end

    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    -- 上边框
    screen:set(x, y, "┌" .. string.rep("─", self.width - 2) .. "┐")

    -- 菜单项
    for i, item in ipairs(self.items) do
        local item_y = y + i
        local is_selected = (i == self.active_item)
        local is_separator = (item.type == "separator")

        if is_separator then
            screen:set(x, item_y, "├" .. string.rep("─", self.width - 2) .. "┤")
        else
            local text = self:_get_item_text(item)
            local prefix = is_selected and "▶" or " "
            local suffix = item.type == "submenu" and "▶" or " "

            -- 背景
            if is_selected then
                screen:fill(x + 1, item_y, self.width - 2, 1, "▓")
            end

            -- 内容
            screen:set(x, item_y, "│")
            screen:set(x + 1, item_y, prefix)
            screen:set(x + 2, item_y, text)

            -- 右对齐快捷键
            if item.shortcut then
                local text_end = x + 2 + #text
                screen:set(text_end, item_y, string.rep(" ", self.width - #text - 4))
                screen:set(x + self.width - #item.shortcut - 2, item_y, item.shortcut)
            end

            screen:set(x + self.width - 2, item_y, suffix)
            screen:set(x + self.width - 1, item_y, "│")

            -- 禁用项
            if item.enabled == false then
                screen:set(x + 1, item_y, "○")
            end
        end
    end

    -- 下边框
    screen:set(x, y + #self.items + 1, "└" .. string.rep("─", self.width - 2) .. "┘")

    -- 阴影效果（简化）
    screen:set(x + self.width, y + 1, "▒")
end

-- 处理按键
function ContextMenu:handle_keypress(key)
    if not self.visible then
        return false
    end

    if key == "Escape" then
        self:hide()
        if self.on_close then
            self.on_close()
        end
        return true
    elseif key == "Up" or key == "k" then
        self:_select_prev()
        return true
    elseif key == "Down" or key == "j" then
        self:_select_next()
        return true
    elseif key == "Enter" or key == " " then
        return self:_activate_item()
    elseif key == "Left" then
        if self.parent then
            self:hide()
        end
        return true
    elseif key == "Right" then
        return self:_open_submenu()
    elseif key == "Home" then
        self.active_item = 1
        return true
    elseif key == "End" then
        self.active_item = #self.items
        return true
    end

    -- 加速键
    for i, item in ipairs(self.items) do
        if item.accelerator and key == item.accelerator then
            return self:_activate_item_at(i)
        end
    end

    return false
end

-- 选择上一项
function ContextMenu:_select_prev()
    repeat
        self.active_item = self.active_item - 1
        if self.active_item < 1 then
            self.active_item = #self.items
        end
    until self:_is_selectable(self.active_item)
end

-- 选择下一项
function ContextMenu:_select_next()
    repeat
        self.active_item = self.active_item + 1
        if self.active_item > #self.items then
            self.active_item = 1
        end
    until self:_is_selectable(self.active_item)
end

-- 检查项是否可选
function ContextMenu:_is_selectable(index)
    local item = self.items[index]
    return item and item.type ~= "separator" and item.visible ~= false
end

-- 激活菜单项
function ContextMenu:_activate_item()
    return self:_activate_item_at(self.active_item)
end

-- 激活指定项
function ContextMenu:_activate_item_at(index)
    local item = self.items[index]
    if not item or item.type == "separator" then
        return false
    end

    if item.enabled == false then
        return false
    end

    -- 复选/单选切换
    if item.type == "check" then
        item.checked = not item.checked
    elseif item.type == "radio" then
        item.selected = true
    end

    -- 执行动作
    if item.action then
        item.action(item)
    end

    -- 回调
    if self.on_select then
        self.on_select(index, item)
    end

    -- 关闭菜单（除非是子菜单）
    if item.type ~= "submenu" then
        self:hide()
        if self.on_close then
            self.on_close()
        end
    end

    return true
end

-- 打开子菜单
function ContextMenu:_open_submenu()
    local item = self.items[self.active_item]
    if item and item.submenu then
        -- 子菜单打开逻辑（通过回调让父级处理）
        if item.on_open_submenu then
            item.on_open_submenu(item, self.x + self.width, self.y + self.active_item)
        end
        return true
    end
    return false
end

-- 鼠标交互
function ContextMenu:handle_click(x, y)
    if not self.visible then
        return false
    end

    -- 检查是否在菜单内
    if x >= self.x and x < self.x + self.width and
       y >= self.y and y < self.y + self.height then

        local item_index = y - self.y
        if item_index >= 1 and item_index <= #self.items then
            self.active_item = item_index
            return self:_activate_item()
        end
    end

    -- 点击外部关闭
    self:hide()
    if self.on_close then
        self.on_close()
    end
    return false
end

-- 工厂函数
function ContextMenu.create_email_context_menu(config)
    local items = {
        { label = "回复", shortcut = "R", action = config.on_reply },
        { label = "全部回复", shortcut = "Shift+R", action = config.on_reply_all },
        { label = "转发", shortcut = "F", action = config.on_forward },
        { type = "separator" },
        { label = "标记为已读", shortcut = "U", action = config.on_mark_read },
        { label = "标记为未读", shortcut = "Ctrl+U", action = config.on_mark_unread },
        { type = "separator" },
        { label = "移动到...", shortcut = "V", action = config.on_move },
        { label = "复制到...", action = config.on_copy },
        { type = "separator" },
        { label = "归档", shortcut = "E", action = config.on_archive },
        { label = "删除", shortcut = "Del", action = config.on_delete },
        { type = "separator" },
        { label = "查看邮件原文", action = config.on_view_source },
        { label = "在新窗口打开", action = config.on_open_new },
    }

    return ContextMenu.new({
        items = items,
        on_select = config.on_select,
        on_close = config.on_close,
    })
end

function ContextMenu.create_folder_context_menu(config)
    local items = {
        { label = "打开", shortcut = "Enter", action = config.on_open },
        { label = "在新窗口打开", action = config.on_open_new },
        { type = "separator" },
        { label = "标记全部已读", action = config.on_mark_all_read },
        { type = "separator" },
        { label = "文件夹设置", action = config.on_settings },
        { label = "删除文件夹", action = config.on_delete },
        { type = "separator" },
        { label = "创建子文件夹", action = config.on_create_subfolder },
    }

    return ContextMenu.new({
        items = items,
        on_select = config.on_select,
        on_close = config.on_close,
    })
end

function ContextMenu.create_attachment_context_menu(config)
    local items = {
        { label = "打开", action = config.on_open },
        { label = "保存为...", shortcut = "Ctrl+S", action = config.on_save },
        { type = "separator" },
        { label = "复制到剪贴板", action = config.on_copy },
        { label = "预览", shortcut = "Space", action = config.on_preview },
        { type = "separator" },
        { label = "重命名", action = config.on_rename },
        { label = "删除", action = config.on_delete },
    }

    return ContextMenu.new({
        items = items,
        on_select = config.on_select,
        on_close = config.on_close,
    })
end

return ContextMenu
