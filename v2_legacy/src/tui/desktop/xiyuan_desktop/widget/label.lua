---
--- 汐源邮箱桌面组件 - 标签
---

local xiyuan_desktop_label = {}
local _M = xiyuan_desktop_label

_M._VERSION = "2.0.0"

-- ============================================
-- 标签
-- ============================================

local Label = {}
Label.__index = Label

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, Button)

    -- 内容
    self.text = options.text or ""
    self.lines = options.lines or nil  -- 多行文本
    self.allow_html = options.allow_html or false

    -- 对齐
    self.align = options.align or "left"  -- left, center, right
    self.valign = options.valign or "top"  -- top, middle, bottom

    -- 省略
    self.ellipsis = options.ellipsis or false
    self.word_wrap = options.word_wrap or false
    self.max_lines = options.max_lines or 0  -- 0 = 不限制

    -- 颜色
    self.fg_color = options.fg_color or 0xFF
    self.link_color = options.link_color or 0x39

    -- 链接
    self.links = options.links or nil
    self.on_link_click = options.on_link_click

    -- 可选中
    self.selectable = options.selectable or false
    self.selected_text = ""
    self.selection_start = 0
    self.selection_end = 0

    -- 回调
    self.on_link_activate = options.on_link_activate

    -- 尺寸
    self.min_width = options.min_width or 0
    self.min_height = options.min_height or 20

    return self
end

function Label:measure()
    local text = self.lines and table.concat(self.lines, "\n") or self.text

    if self.word_wrap and self._width > 0 then
        -- 计算换行后的行数和高度
        local lines = self:_wrap_text(text, self._width)
        if self.max_lines > 0 and #lines > self.max_lines then
            lines = {unpack(lines, 1, self.max_lines)}
        end
        local height = #lines * (self.font_size or 14)
        return math.max(self:_measure_text(text:sub(1, 50)), self.min_width),
               math.max(height, self.min_height)
    else
        return math.max(self:_measure_text(text), self.min_width),
               math.max(self.font_size or 14, self.min_height)
    end
end

function Label:_render_content()
    local text = self.lines and table.concat(self.lines, "\n") or self.text

    if text == "" then
        return
    end

    local x = self._x
    local y = self._y
    local width = self._width
    local height = self._height

    -- 计算垂直起始位置
    if self.valign == "middle" then
        local text_height = self.font_size or 14
        y = y + (height - text_height) / 2
    elseif self.valign == "bottom" then
        local text_height = self.font_size or 14
        y = y + height - text_height
    end

    -- 渲染文本
    if self.word_wrap and width > 0 then
        local lines = self:_wrap_text(text, width)
        if self.max_lines > 0 and #lines > self.max_lines then
            -- 截断
            lines = {unpack(lines, 1, self.max_lines)}
            if #lines > 0 then
                local last = lines[#lines]
                lines[#lines] = last:sub(1, width - 3) .. "..."
            end
        end

        local line_height = self.font_size or 14
        for i, line in ipairs(lines) do
            self:_draw_line(line, x, y + (i - 1) * line_height, width)
        end
    else
        -- 单行
        if self.ellipsis and self:_measure_text(text) > width then
            text = self:_ellipsize(text, width)
        end
        self:_draw_line(text, x, y, width)
    end
end

function Label:_draw_line(text, x, y, max_width)
    -- 计算水平位置
    local text_width = self:_measure_text(text)
    local draw_x = x

    if self.align == "center" then
        draw_x = x + (max_width - text_width) / 2
    elseif self.align == "right" then
        draw_x = x + max_width - text_width
    end

    -- 绘制文本
    self:_draw_text(text, draw_x, y, self.fg_color)

    -- 绘制链接下划线（如果有）
    if self.links then
        for _, link in ipairs(self.links) do
            if link.start <= #text and link["end"] >= 1 then
                local link_text = text:sub(link.start, link["end"])
                local link_x = draw_x + self:_measure_text(text:sub(1, link.start - 1))
                local link_width = self:_measure_text(link_text)
                self:_draw_underline(link_x, y + (self.font_size or 14) - 2, link_width, self.link_color)
            end
        end
    end
end

function Label:_wrap_text(text, max_width)
    local lines = {}
    local current_line = ""

    for word in text:gmatch("[^\n]+") do
        for line in word:gmatch("[^\n]+") do
            if #current_line + #line <= max_width then
                current_line = current_line .. line
            else
                if current_line ~= "" then
                    table.insert(lines, current_line)
                end
                current_line = line
            end
        end

        if current_line ~= "" then
            table.insert(lines, current_line)
            current_line = ""
        end
    end

    if current_line ~= "" then
        table.insert(lines, current_line)
    end

    return lines
end

function Label:_ellipsize(text, max_width)
    while #text > 0 and self:_measure_text(text .. "...") > max_width do
        text = text:sub(1, -2)
    end
    return text .. "..."
end

function Label:_measure_text(text)
    return #text * 8  -- 估算
end

function Label:_draw_text(text, x, y, color)
    -- 原生绑定
end

function Label:_draw_underline(x, y, width, color)
    -- 原生绑定
end

-- ============================================
-- 方法
-- ============================================

function Label:set_text(text)
    self.text = text
    self.lines = nil
    self:invalidate()
end

function Label:get_text()
    return self.text
end

function Label:set_html(html)
    -- 简单的 HTML 解析
    self.text = html:gsub("<[^>]+>", "")
    self.allow_html = true
    self:invalidate()
end

function Label:set_lines(lines)
    self.lines = lines
    self.text = ""
    self:invalidate()
end

function Label:set_link(url, start_pos, end_pos)
    self.links = self.links or {}
    table.insert(self.links, {start = start_pos, ["end"] = end_pos, url = url})
end

function Label:clear_links()
    self.links = nil
end

return _M
