--[[
    GUI Label Widget
    GUI 标签控件

    Text display label, supports multi-line, auto wrap
    文本显示标签，支持多行、自动换行
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Style = require("xiyuan.ui.core.style")
local TUI = require("xiyuan.ui.platform.tui")
--[[
    创建标签
    @param options table 配置选项
    @return Label
]]
function _M.new(options)
    options = options or {}

    local label = Base.new()
    setmetatable(label, { __index = _M.Label })

    -- 标签属性
    label.type = "Label"
    label.text = options.text or ""
    label.width = options.width or 20
    label.height = options.height or 3

    -- 显示模式
    label.align = options.align or "left"  -- left, center, right
    label.valign = options.valign or "top"  -- top, middle, bottom
    label.wrap = options.wrap ~= false  -- 是否自动换行
    label.ellipsis = options.ellipsis ~= false  -- 超出部分省略

    -- 颜色
    label.colors = {
        fg = options.fg_color or Style.color(255, 255, 255),
        bg = options.bg_color or nil,  -- 透明背景
    }

    -- 状态
    label.flags = {
        visible = true,
        enabled = true,
    }

    -- 链接点击回调
    label.link_callback = nil

    return label
end
--[[
    设置文本
    @param text string 文本
]]
function _M.Label:set_text(text)
    self.text = text or ""
    self:mark_dirty()
end
--[[
    获取文本
    @return string 文本
]]
function _M.Label:get_text()
    return self.text
end
--[[
    设置文本颜色
    @param color table 颜色
]]
function _M.Label:set_color(color)
    self.colors.fg = color
    self:mark_dirty()
end
--[[
    设置对齐方式
    @param align string 水平对齐
    @param valign string 垂直对齐
]]
function _M.Label:set_align(align, valign)
    self.align = align or self.align
    self.valign = valign or self.valign
    self:mark_dirty()
end
--[[
    启用链接点击
    @param callback function 回调函数
]]
function _M.Label:enable_link(callback)
    self.link_callback = callback
end
--[[
    将文本分割成行
    @return table 行列表
]]
function _M.Label:get_lines()
    local lines = {}
    local remaining = self.text

    while #remaining > 0 do
        local line = ""
        local line_width = 0
        local max_width = self.width - 2  -- 减去左右padding

        local i = 1
        while i <= #remaining do
            local char = remaining:sub(i, i)
            local byte = string.byte(char)
            local char_width = 1

            -- 处理UTF-8
            if byte >= 0x80 then
                if byte >= 0xE0 then
                    char = remaining:sub(i, i + 2)
                    char_width = 2
                    i = i + 2
                elseif byte >= 0xC0 then
                    char = remaining:sub(i, i + 1)
                    char_width = 2
                    i = i + 1
                end
            end

            if line_width + char_width > max_width and self.wrap then
                break
            end

            line = line .. char
            line_width = line_width + char_width
            i = i + 1
        end

        -- 如果没有字符被添加，至少添加一个
        if line == "" and #remaining > 0 then
            line = remaining:sub(1, 1)
            remaining = remaining:sub(2)
        else
            remaining = remaining:sub(#line + 1)
        end

        table.insert(lines, line)

        -- 防止无限循环
        if #lines > 100 then
            break
        end
    end

    return lines
end
--[[
    渲染标签
    @param renderer Renderer 渲染器
]]
function _M.Label:render(renderer)
    if not self.flags.visible then return end

    local colors = self.colors

    -- 绘制背景（如果有）
    if colors.bg then
        renderer:fill_rect(self.x, self.y, self.width, self.height, colors.bg)
    end

    -- 获取文本行
    local lines = self:get_lines()
    if #lines == 0 then
        lines = { "" }
    end

    -- 计算垂直起始位置
    local line_height = 1
    local total_text_height = #lines * line_height
    local start_y = self.y

    if self.valign == "middle" then
        start_y = self.y + ((self.height - total_text_height) // 2)
    elseif self.valign == "bottom" then
        start_y = self.y + self.height - total_text_height
    end

    -- 绘制每行文本
    local max_width = self.width - 2
    for i, line in ipairs(lines) do
        local y = start_y + (i - 1) * line_height

        -- 检查是否超出高度
        if y >= self.y + self.height then
            break
        end

        -- 计算水平位置
        local x = self.x + 1
        local align = self.align

        if align == "center" then
            x = self.x + ((self.width - TUI.text_width(line)) // 2)
        elseif align == "right" then
            x = self.x + self.width - TUI.text_width(line) - 1
        end

        -- 截断文本（如果需要）
        if self.ellipsis and not self.wrap then
            line = TUI.truncate_text(line, max_width, "…")
        end

        -- 绘制文本
        renderer:draw_text(line, x, y, {
            max_width = max_width,
            align = "left",
            color = colors.fg,
        })
    end
end
--[[
    命中测试
    @param x number X坐标
    @param y number Y坐标
    @return boolean 是否命中
]]
function _M.Label:hit_test(x, y)
    return x >= 0 and x < self.width and y >= 0 and y < self.height
end
return _M
