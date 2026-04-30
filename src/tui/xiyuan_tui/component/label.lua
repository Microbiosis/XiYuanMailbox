--[[
  xiyuan_tui/component/label.lua - TUI 标签组件

  提供终端界面文本标签
]]

local Label = {}
Label.__index = Label

-- 继承自 Widget
setmetatable(Label, { __index = require("src.tui.xiyuan_tui.widget") })

-- 文本对齐
local ALIGN = {
    LEFT = "left",
    CENTER = "center",
    RIGHT = "right",
}

local VALIGN = {
    TOP = "top",
    MIDDLE = "middle",
    BOTTOM = "bottom",
}

-- 创建标签
function Label.new(config)
    local Widget = require("src.tui.xiyuan_tui.widget")
    local self = Widget.new({
        id = config.id,
        x = config.x,
        y = config.y,
        width = config.width or 10,
        height = config.height or 1,
        padding = config.padding or 0,
        style = config.style,
    })

    setmetatable(self, Label)

    -- 标签属性
    self.text = config.text or ""
    self.align = config.align or ALIGN.LEFT
    self.valign = config.valign or VALIGN.MIDDLE
    self.wrap = config.wrap or false
    self.truncate = config.truncate or false
    self.truncate_ellipsis = config.truncate_ellipsis or "..."

    -- 颜色
    self.fg = config.fg or "white"
    self.bg = config.bg or "clear"
    self.selected_fg = config.selected_fg or "black"
    self.selected_bg = config.selected_bg or "cyan"

    -- 状态
    self.selected = false

    -- 链接（可点击文本）
    self.links = {}
    self.link_color = config.link_color or "cyan"
    self.link_style = config.link_style or "underline"  -- underline, bold, normal

    -- HTML 样式解析
    self.parse_html = config.parse_html or false

    return self
end

-- 设置文本
function Label:set_text(text)
    self.text = text or ""
    self:_parse_links()
end

-- 获取文本
function Label:get_text()
    return self.text
end

-- 获取显示文本（处理截断）
function Label:get_display_text()
    local text = self.text

    if self.truncate and #text > self.width then
        local ellipsis = self.truncate_ellipsis
        text = text:sub(1, self.width - #ellipsis) .. ellipsis
    end

    return text
end

-- 设置文本对齐
function Label:set_align(align)
    self.align = align
end

-- 设置垂直对齐
function Label:set_valign(valign)
    self.valign = valign
end

-- 选中/取消选中
function Label:select()
    self.selected = true
end

function Label:deselect()
    self.selected = false
end

-- 解析链接
function Label:_parse_links()
    self.links = {}

    if not self.parse_html then
        return
    end

    -- 解析 URL
    local url_pattern = "https?://[%w%-._~:/?#%[%]@!$&'()*+,;=%a]+"
    local offset = 1

    for url in self.text:gmatch(url_pattern) do
        local start_pos = self.text:find(url, offset, true)
        if start_pos then
            table.insert(self.links, {
                type = "url",
                url = url,
                start = start_pos,
                end_pos = start_pos + #url - 1,
            })
            offset = start_pos + #url
        end
    end
end

-- 获取指定位置的链接
function Label:get_link_at(pos)
    for _, link in ipairs(self.links) do
        if pos >= link.start and pos <= link.end_pos then
            return link
        end
    end
    return nil
end

-- 渲染
function Label:render(screen)
    if not self.visible then
        return
    end

    screen = screen or require("src.tui.xiyuan_tui.screen").current

    -- 获取颜色
    local fg, bg = self:_get_colors()

    -- 获取显示文本
    local display_text = self:get_display_text()

    -- 包装文本
    local lines = self:_wrap_text(display_text)

    -- 渲染每行
    local y = self.y + self:_get_valign_offset(#lines)

    for i, line in ipairs(lines) do
        if y >= self.y and y < self.y + self.height then
            local x = self.x + self:_get_align_offset(line)

            -- 渲染链接样式
            line = self:_apply_link_style(line, fg)

            screen:write(x, y, line, fg, bg)
        end
        y = y + 1
    end
end

-- 获取颜色
function Label:_get_colors()
    if self.selected then
        return self.selected_fg, self.selected_bg
    end
    return self.fg, self.bg
end

-- 包装文本
function Label:_wrap_text(text)
    if not self.wrap then
        return { text }
    end

    local lines = {}
    local remaining = text

    while #remaining > 0 do
        if #remaining <= self.width then
            table.insert(lines, remaining)
            break
        else
            -- 找最后一个空格
            local line = remaining:sub(1, self.width)
            local last_space = line:match(".*() ")

            if last_space then
                table.insert(lines, remaining:sub(1, last_space - 1))
                remaining = remaining:sub(last_space + 1)
            else
                table.insert(lines, line)
                remaining = remaining:sub(self.width + 1)
            end
        end
    end

    return lines
end

-- 应用链接样式
function Label:_apply_link_style(text, default_fg)
    if not self.parse_html or #self.links == 0 then
        return text
    end

    -- 简化实现：仅高亮整个 URL
    local result = text

    for _, link in ipairs(self.links) do
        if link.type == "url" then
            -- 在实际实现中会使用屏幕的特殊属性
            -- 这里只是返回原始文本
        end
    end

    return result
end

-- 获取对齐偏移
function Label:_get_align_offset(line)
    local text_width = #line

    if self.align == ALIGN.CENTER then
        return math.floor((self.width - text_width) / 2)
    elseif self.align == ALIGN.RIGHT then
        return self.width - text_width
    end

    return 0
end

-- 获取垂直对齐偏移
function Label:_get_valign_offset(line_count)
    local content_height = math.min(line_count, self.height)

    if self.valign == VALIGN.MIDDLE then
        return math.floor((self.height - content_height) / 2)
    elseif self.valign == VALIGN.BOTTOM then
        return self.height - content_height
    end

    return 0
end

-- 处理点击
function Label:handle_click(x, y, button)
    if not self.enabled then
        return false
    end

    -- 计算点击位置
    local rel_x = x - self.x
    local rel_y = y - self.y

    -- 查找链接
    local text_offset = rel_y * self.width + rel_x + 1
    local link = self:get_link_at(text_offset)

    if link then
        -- 触发链接回调（需要外部实现）
        if self.on_link_click then
            self.on_link_click(self, link)
            return true
        end
    end

    return false
end

Label.ALIGN = ALIGN
Label.VALIGN = VALIGN

return Label
