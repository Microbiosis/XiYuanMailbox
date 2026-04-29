---
--- 汐源邮箱桌面组件 - 状态栏
---

local xiyuan_desktop_status_bar = {}
local _M = xiyuan_desktop_status_bar

_M._VERSION = "2.0.0"

-- ============================================
-- 状态栏
-- ============================================

local StatusBar = {}
StatusBar.__index = StatusBar

function _M.create(options)
    options = options or {}

    local self = setmetatable({}, List)

    -- 状态信息
    self.sections = options.sections or {
        {text = "", width = "fill"},  -- 主信息
        {text = "", width = 100},      -- 辅助信息
    }

    -- 尺寸
    self.height = options.height or 24

    -- 样式
    self.colors = options.colors or {
        bg = 0x1E,
        fg = 0xA0,
        border = 0x3E,
        separator = 0x3E,
    }

    return self
end

function StatusBar:set_section(index, text)
    if self.sections[index] then
        self.sections[index].text = text
    end
end

function StatusBar:get_section(index)
    if self.sections[index] then
        return self.sections[index].text
    end
    return ""
end

function StatusBar:set_text(text)
    self:set_section(1, text)
end

function StatusBar:get_text()
    return self:get_section(1)
end

function StatusBar:measure()
    return 0, self.height
end

function StatusBar:_render_content()
    -- 背景
    self:_draw_rect(self._x, self._y, self._width, self.height, self.colors.bg)

    -- 边框
    self:_draw_rect(self._x, self._y, self._width, 1, self.colors.border)

    -- 渲染各个区域
    local x = self._x
    local remaining_width = self._width

    for i, section in ipairs(self.sections) do
        local width

        if section.width == "fill" then
            width = remaining_width
        else
            width = section.width
            remaining_width = remaining_width - width
        end

        if width > 0 then
            -- 文本
            local text = section.text or ""
            if text ~= "" then
                local text_width = #text * 8
                local text_x = x + 8

                if section.align == "right" then
                    text_x = x + width - text_width - 8
                elseif section.align == "center" then
                    text_x = x + (width - text_width) / 2
                end

                self:_draw_text(text, text_x, self._y + (self.height - 14) / 2, self.colors.fg)
            end

            -- 分隔线
            if i < #self.sections then
                self:_draw_rect(x + width - 1, self._y, 1, self.height, self.colors.separator)
            end

            x = x + width
        end
    end
end

-- ============================================
-- 绘制工具
-- ============================================

function StatusBar:_draw_rect(x, y, w, h, color)
end

function StatusBar:_draw_text(text, x, y, color)
end

return _M
