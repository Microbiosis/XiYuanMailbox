--[[
  xiyuan_widget/dialog.lua - 对话框组件

  提供模态对话框 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")
local Button = require("src.ui.xiyuan_widget.button")
local Label = require("src.ui.xiyuan_widget.label")

local Dialog = setmetatable({}, { __index = Widget })
Dialog.__index = Dialog

-- Dialog 类型
Dialog.TYPE = {
    MESSAGE = "message",
    CONFIRM = "confirm",
    PROMPT = "prompt",
    CUSTOM = "custom",
}

-- Dialog 结果
Dialog.RESULT = {
    OK = "ok",
    CANCEL = "cancel",
    YES = "yes",
    NO = "no",
    CLOSE = "close",
}

-- 创建 Dialog 实例
function Dialog.new(options)
    local self = setmetatable(Widget.new(options), Dialog)

    options = options or {}

    -- 类型
    self.dialog_type = options.type or Dialog.TYPE.MESSAGE

    -- 标题
    self.title = options.title or "Dialog"

    -- 内容
    self.message = options.message or ""
    self.content_widget = options.content or nil

    -- 按钮
    self.buttons = options.buttons or { { text = "OK", result = Dialog.RESULT.OK } }

    -- 大小
    self.width = options.width or 400
    self.height = options.height or 200
    self.min_width = 300
    self.min_height = 150

    -- 位置
    self.x = 0
    self.y = 0
    self.centered = options.centered ~= false

    -- 遮罩
    self.modal = options.modal ~= false
    self.overlay_color = options.overlay_color or "rgba(0, 0, 0, 0.5)"
    self.show_close_button = options.show_close_button ~= false

    -- 结果
    self.result = nil

    -- 子组件
    self.title_bar = nil
    self.content_label = nil
    self.button_container = nil
    self.buttons_widget = {}

    -- 样式
    self.colors = {
        background = options.background or "#ffffff",
        title_bar = options.title_bar_color or "#e0e0e0",
        title_text = options.title_text_color or "#000000",
        button_bg = options.button_bg or "#e0e0e0",
        button_hover = options.button_hover or "#d0d0d0",
        button_pressed = options.button_pressed or "#b0b0b0",
    }

    self.corner_radius = options.corner_radius or 8

    -- 初始化
    self:_init()

    return self
end

-- 初始化组件
function Dialog:_init()
    -- 标题栏
    self.title_bar = Widget.new({
        x = 0,
        y = 0,
        width = self.width,
        height = 36,
        background = self.colors.title_bar,
    })
    self:add_child(self.title_bar)

    -- 标题文本
    local title_label = Label.new({
        text = self.title,
        x = 12,
        y = 8,
        width = self.width - 40,
        height = 20,
        text_color = self.colors.title_text,
    })
    self.title_bar:add_child(title_label)

    -- 关闭按钮
    if self.show_close_button then
        local close_button = Button.new({
            x = self.width - 36,
            y = 4,
            width = 28,
            height = 28,
            text = "×",
            font_size = 18,
            background = "transparent",
        })
        close_button:on("click", function()
            self:close(Dialog.RESULT.CLOSE)
        end)
        self.title_bar:add_child(close_button)
    end

    -- 内容区域
    self.content_area = Widget.new({
        x = 16,
        y = 48,
        width = self.width - 32,
        height = self.height - 48 - 50,
        background = "transparent",
    })
    self:add_child(self.content_area)

    if self.dialog_type == Dialog.TYPE.MESSAGE or self.dialog_type == Dialog.TYPE.CONFIRM then
        local message_label = Label.new({
            text = self.message,
            width = self.width - 32,
            word_wrap = true,
        })
        self.content_area:add_child(message_label)
    end

    -- 按钮区域
    self.button_area = Widget.new({
        x = 0,
        y = self.height - 50,
        width = self.width,
        height = 50,
        background = "transparent",
    })
    self:add_child(self.button_area)
end

-- 显示对话框
function Dialog:show()
    if self.centered then
        -- 计算居中位置 (需要父容器尺寸)
        self.x = 0  -- 由父容器设置
        self.y = 0
    end

    self.visible = true
    self:emit("show")
    self:invalidate()

    return self
end

-- 关闭对话框
function Dialog:close(result)
    self.result = result
    self.visible = false
    self:emit("close", result)
    self:invalidate()

    return self
end

-- 添加按钮
function Dialog:add_button(text, result)
    local button = Button.new({
        text = text,
        width = 80,
        height = 32,
    })

    button:on("click", function()
        self:close(result or Dialog.RESULT.OK)
    end)

    table.insert(self.buttons_widget, button)
    self:_layout_buttons()

    return button
end

-- 布局按钮
function Dialog:_layout_buttons()
    local button_width = 80
    local button_spacing = 8
    local total_width = #self.buttons_widget * button_width + (#self.buttons_widget - 1) * button_spacing
    local start_x = math.floor((self.width - total_width) / 2)

    for i, button in ipairs(self.buttons_widget) do
        button:set_position(start_x + (i - 1) * (button_width + button_spacing), 9)
    end
end

-- 获取首选尺寸
function Dialog:get_preferred_size()
    return {
        width = self.width,
        height = self.height,
    }
end

-- 渲染自身
function Dialog:_render_self(context)
    -- 绘制遮罩
    if self.modal and self.overlay_color then
        context:fill_rect(-1000, -1000, 3000, 3000, self.overlay_color)
    end

    -- 绘制圆角矩形背景
    context:fill_rounded_rect(0, 0, self.width, self.height, self.corner_radius, self.colors.background)

    -- 绘制边框
    context:draw_rounded_rect(0, 0, self.width, self.height, self.corner_radius, "#a0a0a0")

    -- 绘制阴影 (模拟)
    context:fill_rounded_rect(2, 4, self.width, self.height, self.corner_radius, "rgba(0, 0, 0, 0.1)")
end

-- 预设对话框

-- 消息框
function Dialog.message(options)
    options.type = Dialog.TYPE.MESSAGE
    options.buttons = options.buttons or {
        { text = "确定", result = Dialog.RESULT.OK }
    }
    return Dialog.new(options)
end

-- 确认框
function Dialog.confirm(options)
    options.type = Dialog.TYPE.CONFIRM
    options.buttons = options.buttons or {
        { text = "确定", result = Dialog.RESULT.OK },
        { text = "取消", result = Dialog.RESULT.CANCEL },
    }
    return Dialog.new(options)
end

-- 提示框
function Dialog.prompt(options)
    options.type = Dialog.TYPE.PROMPT
    options.buttons = options.buttons or {
        { text = "确定", result = Dialog.RESULT.OK },
        { text = "取消", result = Dialog.RESULT.CANCEL },
    }
    return Dialog.new(options)
end

-- 警告框
function Dialog.alert(options)
    options.title = options.title or "警告"
    return Dialog.message(options)
end

-- 错误框
function Dialog.error(options)
    options.title = options.title or "错误"
    options.buttons = options.buttons or {
        { text = "确定", result = Dialog.RESULT.OK }
    }
    return Dialog.message(options)
end

-- 获取组件类型
function Dialog:get_type()
    return "dialog"
end

return Dialog
