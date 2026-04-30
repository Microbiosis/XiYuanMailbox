--[[
  xiyuan_tui/window/dialog.lua - TUI 对话框窗口

  提供确认对话框、输入对话框、选择对话框等功能
]]

local xiyuan_tui_dialog = {
    version = "2.0.0",
}

-- 对话框类型
local DIALOG_TYPES = {
    OK = "ok",
    OK_CANCEL = "ok_cancel",
    YES_NO = "yes_no",
    YES_NO_CANCEL = "yes_no_cancel",
    INPUT = "input",
    PASSWORD = "password",
    SELECT = "select",
    LIST = "list",
}

-- 对话框样式
local DialogStyle = {
    default = {
        border = "single",
        title_color = "cyan",
        body_color = "white",
        button_color = "green",
        focus_color = "yellow",
    },
    error = {
        border = "double",
        title_color = "red",
        body_color = "white",
        button_color = "red",
        focus_color = "yellow",
    },
    warning = {
        border = "single",
        title_color = "yellow",
        body_color = "white",
        button_color = "yellow",
        focus_color = "yellow",
    },
}

local Dialog = {}
Dialog.__index = Dialog

-- 创建对话框
function xiyuan_tui_dialog.new(config)
    local self = setmetatable({}, Dialog)

    self.type = config.type or DIALOG_TYPES.OK
    self.title = config.title or "对话框"
    self.message = config.message or ""
    self.buttons = config.buttons or {}
    self.default_button = config.default_button or 1
    self.focused_button = self.default_button
    self.input_value = ""
    self.input_max_length = config.max_length or 255
    self.on_submit = config.on_submit
    self.style = DialogStyle[config.style] or DialogStyle.default
    self.items = config.items or {}
    self.selected_item = 1
    self.parent_manager = config.manager

    -- 布局计算
    self:_calculate_layout()

    return self
end

-- 计算布局
function Dialog:_calculate_layout()
    -- 消息宽度
    local msg_width = 0
    for line in self.message:gmatch("[^\n]+") do
        if #line > msg_width then
            msg_width = #line
        end
    end

    -- 按钮宽度
    local btn_width = 0
    for _, btn in ipairs(self.buttons) do
        btn_width = btn_width + #btn + 4
    end

    -- 对话框宽度
    self.width = math.max(msg_width + 4, btn_width + 6, #self.title + 4)
    self.height = 5

    -- 高度计算
    local msg_lines = 0
    for _ in self.message:gmatch("[^\n]+") do
        msg_lines = msg_lines + 1
    end

    if self.type == DIALOG_TYPES.INPUT or self.type == DIALOG_TYPES.PASSWORD then
        self.height = self.height + 1 + msg_lines + 2
    elseif self.type == DIALOG_TYPES.LIST or self.type == DIALOG_TYPES.SELECT then
        self.height = self.height + msg_lines + #self.items + 2
    else
        self.height = self.height + msg_lines + 1
    end

    -- 居中位置
    self.x = math.floor((80 - self.width) / 2)
    self.y = math.floor((24 - self.height) / 2)
end

-- 渲染对话框
function Dialog:render(screen, offset_x, offset_y)
    offset_x = offset_x or 0
    offset_y = offset_y or 0
    local x, y = self.x + offset_x, self.y + offset_y

    -- 边框
    screen:set(x, y, "┌" .. string.rep("─", self.width - 2) .. "┐")
    for i = 1, self.height - 2 do
        screen:set(x, y + i, "│" .. string.rep(" ", self.width - 2) .. "│")
    end
    screen:set(x, y + self.height - 1, "└" .. string.rep("─", self.width - 2) .. "┘")

    -- 标题
    local title = " " .. self.title .. " "
    if #title > self.width - 2 then
        title = title:sub(1, self.width - 4) .. ".. "
    end
    screen:set(x + 1, y, title)

    -- 消息
    local msg_y = y + 2
    for line in self.message:gmatch("[^\n]+") do
        screen:set(x + 2, msg_y, line:sub(1, self.width - 4))
        msg_y = msg_y + 1
    end

    -- 输入框
    local input_y = msg_y + 1
    if self.type == DIALOG_TYPES.INPUT or self.type == DIALOG_TYPES.PASSWORD then
        local display_value = self.input_value
        if self.type == DIALOG_TYPES.PASSWORD then
            display_value = string.rep("*", #self.input_value)
        end
        screen:set(x + 2, input_y, "[")
        screen:set(x + 3 + math.min(#display_value, self.width - 10), input_y, "]")
        if #display_value > 0 then
            screen:set(x + 3, input_y, display_value:sub(1, self.width - 10))
        end
    end

    -- 列表项
    if self.type == DIALOG_TYPES.LIST or self.type == DIALOG_TYPES.SELECT then
        local item_y = msg_y + 1
        for i, item in ipairs(self.items) do
            local prefix = "  "
            if i == self.selected_item then
                prefix = self.type == DIALOG_TYPES.SELECT and "> " or "◉ "
            end
            local display_item = prefix .. item
            if #display_item > self.width - 4 then
                display_item = display_item:sub(1, self.width - 7) .. "..."
            end
            screen:set(x + 2, item_y, display_item)
            item_y = item_y + 1
        end
    end

    -- 按钮
    local btn_y = self.height - 2 + y
    local btn_x = x + math.floor((self.width - #self.buttons * 8 + 4) / 2)

    for i, btn in ipairs(self.buttons) do
        local display_btn = "[" .. btn .. "]"
        local color = ""
        if i == self.focused_button then
            color = "!"
        end
        screen:set(btn_x, btn_y, color .. display_btn)
        btn_x = btn_x + #display_btn + 2
    end
end

-- 处理键盘输入
function Dialog:handle_keypress(key)
    if self.type == DIALOG_TYPES.INPUT or self.type == DIALOG_TYPES.PASSWORD then
        return self:_handle_input_key(key)
    elseif self.type == DIALOG_TYPES.LIST or self.type == DIALOG_TYPES.SELECT then
        return self:_handle_list_key(key)
    else
        return self:_handle_button_key(key)
    end
end

-- 处理输入框按键
function Dialog:_handle_input_key(key)
    if key == "Enter" then
        if self.on_submit then
            self.on_submit(self.input_value)
        end
        return true, self.input_value
    elseif key == "Backspace" then
        if #self.input_value > 0 then
            self.input_value = self.input_value:sub(1, -2)
        end
    elseif key == "Esc" then
        return true, nil
    elseif #key == 1 and #self.input_value < self.input_max_length then
        self.input_value = self.input_value .. key
    end
    return false
end

-- 处理列表按键
function Dialog:_handle_list_key(key)
    if key == "Up" or key == "k" then
        self.selected_item = math.max(1, self.selected_item - 1)
    elseif key == "Down" or key == "j" then
        self.selected_item = math.min(#self.items, self.selected_item + 1)
    elseif key == "Enter" then
        if self.on_submit then
            self.on_submit(self.items[self.selected_item], self.selected_item)
        end
        return true, self.items[self.selected_item]
    elseif key == "Esc" then
        return true, nil
    end
    return false
end

-- 处理按钮按键
function Dialog:_handle_button_key(key)
    if key == "Left" or key == "h" then
        self.focused_button = math.max(1, self.focused_button - 1)
    elseif key == "Right" or key == "l" then
        self.focused_button = math.min(#self.buttons, self.focused_button + 1)
    elseif key == "Enter" or key == " " then
        local result = self.buttons[self.focused_button]
        if self.on_submit then
            self.on_submit(result)
        end
        return true, result
    elseif key == "Esc" then
        return true, nil
    elseif key == "1" or key == "2" or key == "3" then
        local idx = tonumber(key)
        if idx <= #self.buttons then
            self.focused_button = idx
            if self.on_submit then
                self.on_submit(self.buttons[idx])
            end
            return true, self.buttons[idx]
        end
    end
    return false
end

-- 预设对话框

-- 确认对话框
function xiyuan_tui_dialog.confirm(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.OK_CANCEL,
        title = config.title or "确认",
        message = config.message or "确定继续吗？",
        buttons = {"确定", "取消"},
        style = config.style or "default",
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

-- 警告对话框
function xiyuan_tui_dialog.warning(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.OK,
        title = config.title or "警告",
        message = config.message,
        buttons = {"确定"},
        style = "warning",
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

-- 错误对话框
function xiyuan_tui_dialog.error(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.OK,
        title = config.title or "错误",
        message = config.message,
        buttons = {"确定"},
        style = "error",
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

-- 输入对话框
function xiyuan_tui_dialog.input(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.INPUT,
        title = config.title or "输入",
        message = config.message or "请输入：",
        default_value = config.default_value or "",
        max_length = config.max_length,
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

-- 密码对话框
function xiyuan_tui_dialog.password(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.PASSWORD,
        title = config.title or "密码",
        message = config.message or "请输入密码：",
        max_length = config.max_length,
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

-- 列表选择对话框
function xiyuan_tui_dialog.list(config)
    return xiyuan_tui_dialog.new({
        type = DIALOG_TYPES.LIST,
        title = config.title or "选择",
        message = config.message or "请选择：",
        items = config.items or {},
        on_submit = config.on_submit,
        manager = config.manager,
    })
end

xiyuan_tui_dialog.DIALOG_TYPES = DIALOG_TYPES

return xiyuan_tui_dialog
