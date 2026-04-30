--[[
  xiyuan_widget/label.lua - 标签组件

  提供文本显示标签 UI 组件
]]

local Widget = require("src.ui.xiyuan_widget.widget")

local Label = setmetatable({}, { __index = Widget })
Label.__index = Label

-- 文本对齐
Label.TEXT_ALIGN = {
    LEFT = "left",
    CENTER = "center",
    RIGHT = "right",
}

-- 垂直对齐
Label.VALIGN = {
    TOP = "top",
    MIDDLE = "middle",
    BOTTOM = "bottom",
}

-- 省略模式
Label.ELLIPSIS = {
    NONE = "none",
    START = "start",
    MIDDLE = "middle",
    END = "end",
}

-- 创建 Label 实例
function Label.new(options)
    local self = setmetatable(Widget.new(options), Label)

    options = options or {}

    -- 文本
    self.text = options.text or ""
    self.html = options.html or false  -- 支持 HTML 格式

    -- 对齐
    self.text_align = options.text_align or Label.TEXT_ALIGN.LEFT
    self.valign = options.valign or Label.VALIGN.MIDDLE

    -- 颜色
    self.colors = {
        background = options.background or "transparent",
        text = options.text_color or "#000000",
        link = options.link_color or "#194d7e",
        link_hover = options.link_hover_color or "#2e8b8b",
    }

    -- 字体
    self.font = options.font or "default"
    self.font_size = options.font_size or 14
    self.bold = options.bold or false
    self.italic = options.italic or false
    self.underline = options.underline or false

    -- 文本处理
    self.word_wrap = options.word_wrap or false
    self.ellipsis = options.ellipsis or Label.ELLIPSIS.NONE
    self.line_spacing = options.line_spacing or 1.2
    self.max_lines = options.max_lines or nil

    -- 链接
    self.links = {}  -- { start = n, end = n, url = "..." }

    -- 可选中
    self.selectable = options.selectable or false
    self.selected_text = nil

    -- 不可交互
    self.focusable = false

    return self
end

-- 设置文本
function Label:set_text(text)
    self.text = text or ""
    self:_parse_links()
    self:invalidate()
end

-- 获取文本
function Label:get_text()
    return self.text
end

-- 设置 HTML 模式
function Label:set_html(enabled)
    self.html = enabled
    self:_parse_links()
    self:invalidate()
end

-- 追加文本
function Label:append_text(text)
    self.text = self.text .. text
    self:_parse_links()
    self:invalidate()
end

-- 解析链接 (检测 http:// 等)
function Label:_parse_links()
    self.links = {}

    if not self.text then
        return
    end

    local pattern = "https?://[%w%-._~:/?#%[%]@!$&'()*+,;=%w]+"
    local start_pos = 1

    while start_pos <= #self.text do
        local link_start, link_end = self.text:find(pattern, start_pos, true)
        if link_start then
            local url = self.text:sub(link_start, link_end)
            table.insert(self.links, {
                start = link_start,
                finish = link_end,
                url = url,
            })
            start_pos = link_end + 1
        else
            break
        end
    end
end

-- 点击链接
function Label:_get_link_at(x, y)
    if #self.links == 0 then
        return nil
    end

    -- 简单实现：假设每行高度为 font_size * line_spacing
    local line_height = math.floor(self.font_size * self.line_spacing)
    local char_width = math.floor(self.font_size * 0.6)

    local rel_x = x - self.x - self.padding
    local rel_y = y - self.y - self.padding

    local char_pos = math.floor(rel_x / char_width) + 1
    local line_num = math.floor(rel_y / line_height) + 1

    -- 计算当前字符位置
    local lines = self:_get_lines()
    local pos = 0

    for i = 1, line_num - 1 do
        pos = pos + #lines[i] + 1  -- +1 for newline
    end
    pos = pos + char_pos

    -- 检查是否在链接范围内
    for _, link in ipairs(self.links) do
        if pos >= link.start and pos <= link.end_pos then
            return link
        end
    end

    return nil
end

-- 点击
function Label:on_single_click(x, y, button)
    if button == 1 then
        local link = self:_get_link_at(x, y)
        if link then
            self:emit("link_click", link.url)
            return true
        end

        if self.selectable then
            -- 选中文本逻辑
            return true
        end
    end

    return false
end

-- 鼠标移动
function Label:on_mouse_move(x, y, button)
    -- 悬停在链接上时显示手型
    local link = self:_get_link_at(x, y)
    if link then
        self.cursor = "hand"
    else
        self.cursor = nil
    end

    return false
end

-- 获取分行文本
function Label:_get_lines()
    if not self.word_wrap then
        return { self.text }
    end

    local lines = {}
    local words = {}

    -- 按空格分割
    for word in self.text:gmatch("%S+") do
        table.insert(words, word)
    end

    local max_chars = math.floor((self.width - 2 * self.padding) / (self.font_size * 0.6))
    local current_line = ""

    for _, word in ipairs(words) do
        if #current_line + #word + 1 <= max_chars then
            if current_line ~= "" then
                current_line = current_line .. " "
            end
            current_line = current_line .. word
        else
            if current_line ~= "" then
                table.insert(lines, current_line)
            end
            current_line = word
        end
    end

    if current_line ~= "" then
        table.insert(lines, current_line)
    end

    return lines
end

-- 获取首选尺寸
function Label:get_preferred_size()
    local font_height = self.font_size
    local lines = self:_get_lines()
    local max_line_width = 0

    for _, line in ipairs(lines) do
        local line_width = #line * math.floor(self.font_size * 0.6)
        if line_width > max_line_width then
            max_line_width = line_width
        end
    end

    local height = #lines * math.floor(font_height * self.line_spacing)

    if self.max_lines then
        height = math.min(height, self.max_lines * math.floor(font_height * self.line_spacing))
    end

    return {
        width = max_line_width + 2 * self.padding,
        height = height + 2 * self.padding,
    }
end

-- 渲染自身
function Label:_render_self(context)
    -- 绘制背景
    if self.colors.background ~= "transparent" then
        context:fill_rect(0, 0, self.width, self.height, self.colors.background)
    end

    local lines = self:_get_lines()
    local line_height = math.floor(self.font_size * self.line_spacing)

    local start_y = self.padding
    if self.valign == Label.VALIGN.MIDDLE then
        start_y = math.floor((self.height - #lines * line_height) / 2)
    elseif self.valign == Label.VALIGN.BOTTOM then
        start_y = self.height - #lines * line_height - self.padding
    end

    local max_width = self.width - 2 * self.padding

    for i, line in ipairs(lines) do
        local y = start_y + (i - 1) * line_height

        -- 省略处理
        local display_text = line
        local char_width = math.floor(self.font_size * 0.6)

        if #line * char_width > max_width then
            if self.ellipsis == Label.ELLIPSIS.END then
                local max_chars = math.floor(max_width / char_width) - 3
                display_text = line:sub(1, max_chars) .. "..."
            elseif self.ellipsis == Label.ELLIPSIS.MIDDLE then
                local max_chars = math.floor(max_width / char_width)
                local half = math.floor(max_chars / 2) - 3
                display_text = line:sub(1, half) .. "..." .. line:sub(-half)
            end
        end

        -- 计算 x 位置
        local x = self.padding
        if self.text_align == Label.TEXT_ALIGN.CENTER then
            x = math.floor((self.width - #display_text * char_width) / 2)
        elseif self.text_align == Label.TEXT_ALIGN.RIGHT then
            x = self.width - #display_text * char_width - self.padding
        end

        -- 绘制文本
        context:draw_text(x, y, display_text, self.colors.text)
    end
end

-- 获取组件类型
function Label:get_type()
    return "label"
end

return Label
