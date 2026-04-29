---
--- 汐源邮箱桌面布局 - 水平布局
---

local xiyuan_desktop_hbox = {}
local _M = xiyuan_desktop_hbox

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_desktop_box = require("desktop.xiyuan_desktop.layout.box")

-- ============================================
-- 水平布局
-- ============================================

local HBox = {}
HBox.__index = HBox
setmetatable(HBox, {__index = xiyuan_desktop_box.create()})

function _M.create(options)
    options = options or {}
    options.halign = options.halign or "start"

    local self = xiyuan_desktop_box.create(options)

    return self
end

function HBox:_do_layout(x, y, width, height)
    local children = {}
    local expand_count = 0
    local total_expand = 0

    -- 计算可扩展子元素
    for _, child in ipairs(self.children) do
        if child.visible then
            table.insert(children, child)
            if child.layout_options and child.layout_options.expand then
                expand_count = expand_count + 1
            end
        end
    end

    if #children == 0 then return end

    -- 计算可用空间
    local total_spacing = self.spacing * (#children - 1)
    local total_padding = self.padding.left + self.padding.right
    local available_width = width - total_spacing - total_padding

    -- 测量固定子元素
    local fixed_width = 0
    for _, child in ipairs(children) do
        if not (child.layout_options and child.layout_options.expand) then
            local cw, ch = child:measure()
            fixed_width = fixed_width + (cw or 0)
        end
    end

    -- 可扩展子元素可用的额外空间
    local expand_width = 0
    if expand_count > 0 then
        expand_width = math.max(0, available_width - fixed_width) / expand_count
    end

    -- 布局
    local current_x = x + self.padding.left

    for _, child in ipairs(children) do
        local mw, mh = child:measure()
        mw = mw or 0
        mh = mh or 0

        local child_width = mw
        local child_height = height - self.padding.top - self.padding.bottom

        -- 扩展
        if child.layout_options and child.layout_options.expand then
            child_width = expand_width
        end

        -- 填充
        if child.layout_options and child.layout_options.fill then
            child_height = height - self.padding.top - self.padding.bottom
        else
            child_height = mh
        end

        -- 垂直对齐
        local child_y = y + self.padding.top
        if self.valign == "center" then
            child_y = y + self.padding.top + (height - self.padding.top - self.padding.bottom - child_height) / 2
        elseif self.valign == "end" then
            child_y = y + height - self.padding.bottom - child_height
        elseif self.valign == "fill" then
            child_height = height - self.padding.top - self.padding.bottom
        end

        -- 水平对齐（整体）
        if self.halign == "center" and expand_count == 0 then
            current_x = x + self.padding.left + (width - self.padding.left - self.padding.right - self:_get_total_width()) / 2
        elseif self.halign == "end" and expand_count == 0 then
            current_x = x + width - self.padding.right - self:_get_total_width()
        end

        -- 设置子元素位置
        child:layout(current_x, child_y, child_width, child_height)

        current_x = current_x + child_width + self.spacing
    end
end

function HBox:_get_total_width()
    local total = 0
    for _, child in ipairs(self.children) do
        if child.visible then
            local mw, _ = child:measure()
            total = total + (mw or 0)
        end
    end
    return total
end

function HBox:measure()
    if #self.children == 0 then
        return self.padding.left + self.padding.right,
               self.padding.top + self.padding.bottom
    end

    local total_width = 0
    local max_height = 0

    for _, child in ipairs(self.children) do
        if child.visible then
            local mw, mh = child:measure()
            mw = mw or 0
            mh = mh or 0

            total_width = total_width + mw
            max_height = math.max(max_height, mh)
        end
    end

    -- 加上间距和内边距
    total_width = total_width + self.spacing * (#self.children - 1)
    max_height = max_height + self.padding.top + self.padding.bottom

    return total_width + self.padding.left + self.padding.right,
           max_height
end

return _M
