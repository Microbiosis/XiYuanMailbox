---
--- 汐源邮箱桌面布局 - 垂直布局
---

local xiyuan_desktop_vbox = {}
local _M = xiyuan_desktop_vbox

_M._VERSION = "2.0.0"

-- ============================================
-- 依赖
-- ============================================

local xiyuan_desktop_box = require("desktop.xiyuan_desktop.layout.box")

-- ============================================
-- 垂直布局
-- ============================================

local VBox = {}
VBox.__index = VBox
setmetatable(VBox, {__index = xiyuan_desktop_box.create()})

function _M.create(options)
    options = options or {}
    options.valign = options.valign or "start"

    local self = xiyuan_desktop_box.create(options)

    return self
end

function VBox:_do_layout(x, y, width, height)
    local children = {}
    local expand_count = 0

    -- 收集可见子元素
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
    local total_padding = self.padding.top + self.padding.bottom
    local available_height = height - total_spacing - total_padding

    -- 测量固定子元素
    local fixed_height = 0
    for _, child in ipairs(children) do
        if not (child.layout_options and child.layout_options.expand) then
            local _, ch = child:measure()
            fixed_height = fixed_height + (ch or 0)
        end
    end

    -- 可扩展子元素可用的额外空间
    local expand_height = 0
    if expand_count > 0 then
        expand_height = math.max(0, available_height - fixed_height) / expand_count
    end

    -- 布局
    local current_y = y + self.padding.top

    for _, child in ipairs(children) do
        local mw, mh = child:measure()
        mw = mw or 0
        mh = mh or 0

        local child_width = width - self.padding.left - self.padding.right
        local child_height = mh

        -- 扩展
        if child.layout_options and child.layout_options.expand then
            child_height = expand_height
        end

        -- 填充
        if child.layout_options and child.layout_options.fill then
            child_width = width - self.padding.left - self.padding.right
        else
            child_width = mw
        end

        -- 水平对齐
        local child_x = x + self.padding.left
        if self.halign == "center" then
            child_x = x + self.padding.left + (width - self.padding.left - self.padding.right - child_width) / 2
        elseif self.halign == "end" then
            child_x = x + width - self.padding.right - child_width
        end

        -- 垂直对齐（整体）
        if self.valign == "center" and expand_count == 0 then
            current_y = y + self.padding.top + (height - self.padding.top - self.padding.bottom - self:_get_total_height()) / 2
        elseif self.valign == "end" and expand_count == 0 then
            current_y = y + height - self.padding.bottom - self:_get_total_height()
        end

        -- 设置子元素位置
        child:layout(child_x, current_y, child_width, child_height)

        current_y = current_y + child_height + self.spacing
    end
end

function VBox:_get_total_height()
    local total = 0
    for _, child in ipairs(self.children) do
        if child.visible then
            local _, mh = child:measure()
            total = total + (mh or 0)
        end
    end
    return total
end

function VBox:measure()
    if #self.children == 0 then
        return self.padding.left + self.padding.right,
               self.padding.top + self.padding.bottom
    end

    local max_width = 0
    local total_height = 0

    for _, child in ipairs(self.children) do
        if child.visible then
            local mw, mh = child:measure()
            mw = mw or 0
            mh = mh or 0

            max_width = math.max(max_width, mw)
            total_height = total_height + mh
        end
    end

    -- 加上间距和内边距
    total_height = total_height + self.spacing * (#self.children - 1)
    max_width = max_width + self.padding.left + self.padding.right

    return max_width,
           total_height + self.padding.top + self.padding.bottom
end

return _M
