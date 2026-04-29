---
--- 汐源邮箱桌面组件 - 对话框
---

local xiyuan_desktop_dialog = {}
local _M = xiyuan_desktop_dialog

_M._VERSION = "2.0.0"

-- ============================================
-- 对话框类型
-- ============================================

_M.TYPE = {
    MESSAGE = "message",       -- 消息对话框
    CONFIRM = "confirm",     -- 确认对话框
    INPUT = "input",          -- 输入对话框
    CUSTOM = "custom",        -- 自定义对话框
    ABOUT = "about",          -- 关于对话框
    ERROR = "error",          -- 错误对话框
    WARNING = "warning",      -- 警告对话框
}

-- ============================================
-- 按钮类型
-- ============================================

_M.BUTTON = {
    OK = "ok",
    CANCEL = "cancel",
    YES = "yes",
    NO = "no",
    CLOSE = "close",
    ABORT = "abort",
    RETRY = "retry",
    IGNORE = "ignore",
}

_M.BUTTON_LABELS = {
    ok = "确定",
    cancel = "取消",
    yes = "是",
    no = "否",
    close = "关闭",
    abort = "中止",
    retry = "重试",
    ignore = "忽略",
}

-- ============================================
-- 对话框结果
-- ============================================

_M.RESULT = {
    NONE = 0,
    OK = 1,
    CANCEL = 2,
    YES = 3,
    NO = 4,
    CLOSE = 5,
    ABORT = 6,
    RETRY = 7,
    IGNORE = 8,
}

-- ============================================
-- 对话框
-- ============================================

local Dialog = {}
Dialog.__index = Dialog

function _M.create(options)
    options = options or {}
    options.type = options.type or _M.TYPE.MESSAGE

    local self = setmetatable({}, Dialog)

    -- 基本属性
    self.dialog_type = options.type
    self.title = options.title or "对话框"
    self.message = options.message or ""
    self.buttons = options.buttons or {_M.BUTTON.OK}

    -- 内容
    self.content_widget = options.content or nil
    self.icon = options.icon or self:_get_default_icon()

    -- 输入
    self.input_value = ""
    self.input_placeholder = options.input_placeholder or ""

    -- 尺寸
    self.width = options.width or 400
    self.height = options.height or 200
    self.min_width = 300
    self.min_height = 150

    -- 位置
    self.x = 0
    self.y = 0
    self.centered = options.centered ~= false

    -- 父窗口
    self.parent = options.parent or nil

    -- 模态
    self.modal = options.modal ~= false

    -- 结果
    self.result = _M.RESULT.NONE
    self.result_data = nil

    -- 按钮
    self.button_widgets = {}

    -- 样式
    self.colors = {
        bg = 0x2D2D2D,
        fg = 0xFFFFFF,
        border = 0x5C5C5C,
        title_bg = 0x3D3D3D,
        title_fg = 0xFFFFFF,
        button_bg = 0x3D3D3D,
        button_fg = 0xFFFFFF,
        button_hover_bg = 0x4D4D4D,
        button_focus_border = 0x194D7E,
        content_bg = 0x2D2D2D,
        message_fg = 0xFFFFFF,
        icon_fg = 0x194D7E,
    }

    -- 回调
    self.on_result = options.on_result
    self.on_close = options.on_close

    -- 关闭回调
    self.on_button_click = {}

    return self
end

function Dialog:_get_default_icon()
    if self.dialog_type == _M.TYPE.ERROR then
        return "❌"
    elseif self.dialog_type == _M.TYPE.WARNING then
        return "⚠️"
    elseif self.dialog_type == _M.TYPE.CONFIRM then
        return "❓"
    elseif self.dialog_type == _M.TYPE.ABOUT then
        return "ℹ️"
    else
        return "💬"
    end
end

function Dialog:measure()
    return self.width, self.height
end

function Dialog:layout(x, y, width, height)
    self.x = x
    self.y = y
    self.width = width
    self.height = height

    -- 居中
    if self.centered and self.parent then
        self.x = self.parent._width / 2 - self.width / 2
        self.y = self.parent._height / 2 - self.height / 2
    end

    self:_layout_content()
end

function Dialog:_layout_content()
    local padding = 16
    local button_height = 32
    local button_width = 80
    local button_spacing = 8

    -- 标题栏区域
    local title_height = 36

    -- 内容区域
    local content_height = self.height - title_height - button_height - padding * 2

    -- 按钮区域
    local total_button_width = #self.buttons * button_width + (#self.buttons - 1) * button_spacing
    local button_area_x = self.x + (self.width - total_button_width) / 2
    local button_area_y = self.y + self.height - button_height - padding

    -- 按钮布局
    local btn_x = button_area_x
    for i, btn_type in ipairs(self.buttons) do
        local btn = {
            type = btn_type,
            label = _M.BUTTON_LABELS[btn_type] or btn_type,
            x = btn_x,
            y = button_area_y,
            width = button_width,
            height = button_height,
        }
        self.button_widgets[i] = btn
        btn_x = btn_x + button_width + button_spacing
    end
end

function Dialog:_render_content()
    -- 背景
    self:_draw_rect(self.x, self.y, self.width, self.height, self.colors.bg)

    -- 边框
    self:_draw_rect_border(self.x, self.y, self.width, self.height, 2, self.colors.border)

    -- 标题栏
    self:_draw_rect(self.x, self.y, self.width, 36, self.colors.title_bg)
    self:_draw_text(self.title, self.x + 12, self.y + 10, self.colors.title_fg)

    -- 关闭按钮
    local close_x = self.x + self.width - 28
    self:_draw_text("×", close_x, self.y + 8, self.colors.title_fg)

    -- 图标
    if self.icon then
        self:_draw_text(self.icon, self.x + 20, self.y + 60, self.colors.icon_fg)
    end

    -- 消息
    local msg_x = self.icon and self.x + 60 or self.x + 20
    local msg_width = self.width - 40 - (self.icon and 40 or 0)
    self:_draw_text(self.message, msg_x, self.y + 60, msg_width, self.colors.message_fg)

    -- 输入框（如果有）
    if self.dialog_type == _M.TYPE.INPUT then
        self:_draw_input_box(self.x + 20, self.y + 100, self.width - 40, 28)
    end

    -- 按钮
    self:_render_buttons()
end

function Dialog:_render_buttons()
    for _, btn in ipairs(self.button_widgets) do
        local is_hover = self._hovered_button == btn

        -- 按钮背景
        local bg = is_hover and self.colors.button_hover_bg or self.colors.button_bg
        self:_draw_rect(btn.x, btn.y, btn.width, btn.height, bg)
        self:_draw_rect_border(btn.x, btn.y, btn.width, btn.height, 1, self.colors.border)

        -- 按钮文字
        self:_draw_text(btn.label, btn.x + (btn.width - #btn.label * 8) / 2, btn.y + 8, self.colors.button_fg)
    end
end

function Dialog:_draw_input_box(x, y, width, height)
    self:_draw_rect(x, y, width, height, 0x1E1E1E)
    self:_draw_rect_border(x, y, width, height, 1, self.colors.border)
    self:_draw_text(self.input_value, x + 8, y + 8, self.colors.fg)
end

function Dialog:_draw_text(text, x, y, color, max_width)
    -- 简单实现，需要原生绑定
end

function Dialog:_draw_rect(x, y, w, h, color)
    -- 原生绑定
end

function Dialog:_draw_rect_border(x, y, w, h, bw, color)
    -- 原生绑定
end

-- ============================================
-- 输入处理
-- ============================================

function Dialog:handle_event(event)
    if event.type == "mouse_press" then
        -- 检查关闭按钮
        if event.x >= self.x + self.width - 28 and event.x < self.x + self.width - 8
           and event.y >= self.y + 6 and event.y < self.y + 26 then
            self:close(_M.RESULT.CLOSE)
            return true
        end

        -- 检查按钮
        for _, btn in ipairs(self.button_widgets) do
            if event.x >= btn.x and event.x < btn.x + btn.width
               and event.y >= btn.y and event.y < btn.y + btn.height then
                self:_on_button_click(btn.type)
                return true
            end
        end

        -- 更新悬停状态
        self._hovered_button = nil
        for _, btn in ipairs(self.button_widgets) do
            if event.x >= btn.x and event.x < btn.x + btn.width
               and event.y >= btn.y and event.y < btn.y + btn.height then
                self._hovered_button = btn
                break
            end
        end
    end

    -- 模态对话框捕获所有键盘事件
    if event.type == "key_press" then
        if event.key == "escape" then
            self:close(_M.RESULT.CANCEL)
            return true
        elseif event.key == "enter" then
            -- 默认按钮
            self:_on_button_click(self.buttons[1])
            return true
        end
    end

    return true  -- 捕获所有事件
end

function Dialog:_on_button_click(button_type)
    local result = self:_type_to_result(button_type)
    self:close(result)
end

function Dialog:_type_to_result(btn_type)
    if btn_type == _M.BUTTON.OK then return _M.RESULT.OK
    elseif btn_type == _M.BUTTON.CANCEL then return _M.RESULT.CANCEL
    elseif btn_type == _M.BUTTON.YES then return _M.RESULT.YES
    elseif btn_type == _M.BUTTON.NO then return _M.RESULT.NO
    elseif btn_type == _M.BUTTON.CLOSE then return _M.RESULT.CLOSE
    elseif btn_type == _M.BUTTON.ABORT then return _M.RESULT.ABORT
    elseif btn_type == _M.BUTTON.RETRY then return _M.RESULT.RETRY
    elseif btn_type == _M.BUTTON.IGNORE then return _M.RESULT.IGNORE
    end
    return _M.RESULT.NONE
end

-- ============================================
-- 方法
-- ============================================

function Dialog:close(result)
    self.result = result or _M.RESULT.CLOSE
    self.result_data = self.input_value

    if self.on_result then
        self.on_result(self, self.result, self.result_data)
    end

    if self.on_close then
        self.on_close(self)
    end
end

function Dialog:get_result()
    return self.result, self.result_data
end

-- ============================================
-- 便捷方法
-- ============================================

--- 显示消息对话框
function _M.show_message(parent, title, message, buttons, icon)
    local dialog = _M.create({
        type = _M.TYPE.MESSAGE,
        parent = parent,
        title = title,
        message = message,
        buttons = buttons or {_M.BUTTON.OK},
        icon = icon,
    })
    return dialog
end

--- 显示确认对话框
function _M.show_confirm(parent, title, message)
    return _M.create({
        type = _M.TYPE.CONFIRM,
        parent = parent,
        title = title,
        message = message,
        buttons = {_M.BUTTON.YES, _M.BUTTON.NO},
    })
end

--- 显示输入对话框
function _M.show_input(parent, title, message, placeholder)
    return _M.create({
        type = _M.TYPE.INPUT,
        parent = parent,
        title = title,
        message = message,
        input_placeholder = placeholder,
        buttons = {_M.BUTTON.OK, _M.BUTTON.CANCEL},
    })
end

--- 显示错误对话框
function _M.show_error(parent, title, message)
    return _M.create({
        type = _M.TYPE.ERROR,
        parent = parent,
        title = title or "错误",
        message = message,
        buttons = {_M.BUTTON.OK},
    })
end

--- 显示警告对话框
function _M.show_warning(parent, title, message)
    return _M.create({
        type = _M.TYPE.WARNING,
        parent = parent,
        title = title or "警告",
        message = message,
        buttons = {_M.BUTTON.OK, _M.BUTTON.CANCEL},
    })
end

--- 显示关于对话框
function _M.show_about(parent, options)
    options = options or {}
    local message = string.format([[
%s v%s

%s

© 2024 汐源团队
]], options.title or "汐源邮箱", options.version or "2.0.0",
       options.description or "安全、高效、优雅的邮件客户端")

    return _M.create({
        type = _M.TYPE.ABOUT,
        parent = parent,
        title = options.title or "关于",
        message = message,
        buttons = {_M.BUTTON.CLOSE},
    })
end

return _M
