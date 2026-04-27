--[[
    GUI Input Widget
    GUI 输入框控件

    Single-line text input, supports password mode, readonly mode
    单行文本输入框，支持密码模式、只读模式
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Event = require("xiyuan.ui.core.event")
local Style = require("xiyuan.ui.core.style")
local TUI = require("xiyuan.ui.platform.tui")
--[[
    创建输入框
    @param options table 配置选项
    @return Input
]]
function _M.new(options)
    options = options or {}

    local input = Base.new()
    setmetatable(input, { __index = _M.Input })

    -- 输入框属性
    input.type = "Input"
    input.placeholder = options.placeholder or ""
    input.value = options.value or ""
    input.max_length = options.max_length or 1000

    -- 尺寸
    input.width = options.width or 30
    input.height = options.height or 3

    -- 输入模式
    input.password_mode = options.password_mode or false
    input.readonly = options.readonly or false
    input.multiline = false  -- 单行输入框

    -- 光标
    input.cursor_pos = #input.value
    input.cursor_visible = true
    input.cursor_blink = true  -- 光标闪烁

    -- 选择
    input.selection_start = -1
    input.selection_end = -1

    -- 滚动偏移
    input.scroll_offset = 0

    -- 颜色配置
    input.colors = {
        bg = options.bg_color or Style.color(20, 20, 20),
        fg = options.fg_color or Style.color(255, 255, 255),
        placeholder = Style.color(128, 128, 128),
        cursor = Style.color(255, 255, 255),
        selection_bg = Style.color(0, 100, 200),
        selection_fg = Style.color(255, 255, 255),
        border = Style.color(80, 80, 80),
        border_focused = Style.color(0, 150, 255),
    }

    -- 状态
    input.flags = {
        visible = true,
        enabled = true,
        focused = false,
    }

    -- 验证器
    input.validator = options.validator

    -- 启用事件
    Event.enable_events(input)

    -- 绑定事件
    Event.on(input, Event.EventType.CHANGE, function(event)
        if input.on_change then
            return input:on_change(event)
        end
    end)

    Event.on(input, Event.EventType.TEXT_CHANGED, function(event)
        if input.on_text_changed then
            return input:on_text_changed(event)
        end
    end)

    return input
end
--[[
    设置文本
    @param value string 文本
]]
function _M.Input:set_value(value)
    if self.value == value then return end

    local old_value = self.value
    self.value = value

    -- 限制长度
    if #self.value > self.max_length then
        self.value = self.value:sub(1, self.max_length)
    end

    -- 调整光标位置
    self.cursor_pos = math.min(self.cursor_pos, #self.value)
    self.scroll_offset = math.max(0, self.scroll_offset)

    -- 触发文本变化事件
    local event = Event.new_event(Event.EventType.TEXT_CHANGED, self)
    event.old_value = old_value
    event.new_value = self.value
    Event.emit(self, event, true)

    self:mark_dirty()
end
--[[
    获取文本
    @return string 文本
]]
function _M.Input:get_value()
    return self.value
end
--[[
    清空文本
]]
function _M.Input:clear()
    self:set_value("")
end
--[[
    追加文本
    @param text string 要追加的文本
]]
function _M.Input:append(text)
    self:set_value(self.value .. text)
end
--[[
    在光标位置插入文本
    @param text string 要插入的文本
]]
function _M.Input:insert_at_cursor(text)
    local before = self.value:sub(1, self.cursor_pos)
    local after = self.value:sub(self.cursor_pos + 1)
    self:set_value(before .. text .. after)
    self:cursor_right(#text)
end
--[[
    删除选中文本
]]
function _M.Input:delete_selection()
    if self.selection_start < 0 then return end

    local start = math.min(self.selection_start, self.selection_end)
    local finish = math.max(self.selection_start, self.selection_end)

    local before = self.value:sub(1, start)
    local after = self.value:sub(finish + 1)
    self:set_value(before .. after)
    self.cursor_pos = start
    self:clear_selection()
end
--[[
    获取显示文本（密码模式用*替换）
    @return string 显示文本
]]
function _M.Input:get_display_text()
    if self.password_mode then
        return string.rep("*", #self.value)
    end
    return self.value
end
--[[
    光标左移
    @param n number 移动位数
]]
function _M.Input:cursor_left(n)
    n = n or 1
    self.cursor_pos = math.max(0, self.cursor_pos - n)
    self:ensure_cursor_visible()
end
--[[
    光标右移
    @param n number 移动位数
]]
function _M.Input:cursor_right(n)
    n = n or 1
    self.cursor_pos = math.min(#self.value, self.cursor_pos + n)
    self:ensure_cursor_visible()
end
--[[
    光标移到行首
]]
function _M.Input:cursor_home()
    self.cursor_pos = 0
    self.scroll_offset = 0
end
--[[
    光标移到行尾
]]
function _M.Input:cursor_end()
    self.cursor_pos = #self.value
    self:ensure_cursor_visible()
end
--[[
    确保光标可见
]]
function _M.Input:ensure_cursor_visible()
    local display_text = self:get_display_text()
    local text_before_cursor = display_text:sub(1, self.cursor_pos)
    local visible_text = text_before_cursor:sub(self.scroll_offset + 1)
    local visible_width = TUI.text_width(visible_text)

    local content_width = self.width - 4  -- 减去左右padding

    while visible_width >= content_width and self.scroll_offset < #text_before_cursor do
        self.scroll_offset = self.scroll_offset + 1
        visible_text = text_before_cursor:sub(self.scroll_offset + 1)
        visible_width = TUI.text_width(visible_text)
    end

    while visible_width < content_width - 5 and self.scroll_offset > 0 do
        self.scroll_offset = self.scroll_offset - 1
        visible_text = text_before_cursor:sub(self.scroll_offset + 1)
        visible_width = TUI.text_width(visible_text)
    end
end
--[[
    清空选择
]]
function _M.Input:clear_selection()
    self.selection_start = -1
    self.selection_end = -1
end
--[[
    选择所有文本
]]
function _M.Input:select_all()
    self.selection_start = 0
    self.selection_end = #self.value
end
--[[
    验证输入
    @return boolean, string 验证是否通过，错误消息
]]
function _M.Input:validate()
    if self.validator then
        return self.validator(self.value)
    end
    return true, nil
end
--[[
    获取焦点
]]
function _M.Input:focus()
    self.flags.focused = true
    self.cursor_visible = true
    self:mark_dirty()
end
--[[
    失去焦点
]]
function _M.Input:blur()
    self.flags.focused = false
    self:clear_selection()
    self:mark_dirty()
end
--[[
    渲染输入框
    @param renderer Renderer 渲染器
]]
function _M.Input:render(renderer)
    if not self.flags.visible then return end

    local colors = self.colors

    -- 根据状态调整颜色
    if not self.flags.enabled then
        colors = {
            bg = Style.color(40, 40, 40),
            fg = Style.color(100, 100, 100),
            placeholder = Style.color(80, 80, 80),
            border = Style.color(60, 60, 60),
            border_focused = Style.color(60, 60, 60),
        }
    elseif self.flags.focused then
        colors.border = colors.border_focused
    end

    -- 绘制背景
    renderer:fill_rect(self.x, self.y, self.width, self.height, colors.bg)

    -- 绘制边框
    renderer:draw_border(self, { border_color = colors.border, border_width = 1 })

    -- 计算内容区域
    local content_x = self.x + 1
    local content_y = self.y + ((self.height - 1) // 2)
    local content_width = self.width - 2

    -- 绘制占位符或文本
    local display_text = self:get_display_text()
    local visible_text = ""

    if self.scroll_offset < #display_text then
        visible_text = display_text:sub(self.scroll_offset + 1)
    end

    if visible_text == "" and self.placeholder ~= "" then
        -- 绘制占位符
        renderer:draw_text(self.placeholder, content_x, content_y, {
            max_width = content_width,
            align = "left",
            color = colors.placeholder,
        })
    else
        -- 绘制文本
        local text_to_draw = TUI.truncate_text(visible_text, content_width)
        renderer:draw_text(text_to_draw, content_x, content_y, {
            max_width = content_width,
            align = "left",
            color = colors.fg,
        })

        -- 绘制光标
        if self.flags.focused and self.cursor_visible then
            local cursor_offset = TUI.text_width(visible_text:sub(1, self.cursor_pos - self.scroll_offset))
            local cursor_x = content_x + cursor_offset
            renderer:draw_text("│", cursor_x, content_y, {
                color = colors.cursor,
            })
        end
    end

    -- 绘制焦点指示
    if self.flags.focused then
        renderer:draw_border(self, { border_color = colors.border_focused, border_width = 1 })
    end
end
--[[
    命中测试
    @param x number X坐标
    @param y number Y坐标
    @return boolean 是否命中
]]
function _M.Input:hit_test(x, y)
    return x >= 0 and x < self.width and y >= 0 and y < self.height
end
--[[
    处理键盘输入
    @param key string 按键
    @return boolean 是否处理了输入
]]
function _M.Input:handle_key(key)
    if not self.flags.enabled or self.readonly then
        return false
    end

    local handled = true

    if key == "backspace" and self.selection_start >= 0 then
        self:delete_selection()
    elseif self.cursor_pos > 0 then
        local before = self.value:sub(1, self.cursor_pos - 1)
        local after = self.value:sub(self.cursor_pos + 1)
        self:set_value(before .. after)
        self:cursor_left()
    elseif key == "delete" then
        if self.selection_start >= 0 then
            self:delete_selection()
        elseif self.cursor_pos < #self.value then
            local before = self.value:sub(1, self.cursor_pos)
            local after = self.value:sub(self.cursor_pos + 2)
            self:set_value(before .. after)
        end
    elseif key == "left" then
        self:cursor_left()
    elseif key == "right" then
        self:cursor_right()
    elseif key == "home" then
        self:cursor_home()
    elseif key == "end" then
        self:cursor_end()
    elseif #key == 1 then
        -- 普通字符输入
        if self.selection_start >= 0 then
            self:delete_selection()
        end
        self:insert_at_cursor(key)

        -- 触发变化事件
        local event = Event.new_event(Event.EventType.CHANGE, self)
        Event.emit(self, event, true)
    else
        handled = false
    end

    if handled then
        self:mark_dirty()
    end

    return handled
end
return _M
