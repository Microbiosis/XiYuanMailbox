--[[
    GUI Panel Widget
    GUI 面板控件

    Container panel with layout management support
    容器面板，支持布局管理
]]
local _M = {}
-- 引入基础模块
local Base = require("xiyuan.ui.core.base")
local Layout = require("xiyuan.ui.core.layout")
local Style = require("xiyuan.ui.core.style")
--[[
    创建面板
    @param options table 配置选项
    @return Panel
]]
function _M.new(options)
    options = options or {}

    local panel = Base.new()
    setmetatable(panel, { __index = _M.Panel })

    -- 面板属性
    panel.type = "Panel"
    panel.title = options.title
    panel.width = options.width or 50
    panel.height = options.height or 20

    -- 布局配置
    panel.style.layout_type = options.layout_type or Layout.LayoutType.FLEX
    panel.style.flex_direction = options.flex_direction or Style.FlexDirection.ROW
    panel.style.gap = options.gap or 1
    panel.style.padding = options.padding or 1

    -- 颜色
    panel.colors = {
        bg = options.bg_color or Style.color(35, 35, 35),
        fg = options.fg_color or Style.color(255, 255, 255),
        border = Style.color(60, 60, 60),
        title_bg = Style.color(45, 45, 45),
        title_fg = Style.color(200, 200, 200),
    }

    -- 显示配置
    panel.show_title = options.show_title and panel.title
    panel.show_border = options.show_border ~= false

    -- 状态
    panel.flags = {
        visible = true,
        enabled = true,
    }

    -- 滚动配置
    panel.scroll_x = 0
    panel.scroll_y = 0
    panel.scrollable = options.scrollable or false

    return panel
end
--[[
    设置标题
    @param title string 标题
]]
function _M.Panel:set_title(title)
    self.title = title
    self.show_title = title and true or false
    self:mark_dirty()
end
--[[
    获取标题
    @return string 标题
]]
function _M.Panel:get_title()
    return self.title
end
--[[
    设置布局方向
    @param direction string 布局方向
]]
function _M.Panel:set_flex_direction(direction)
    self.style.flex_direction = direction
    self:mark_layout_dirty()
end
--[[
    设置间隙
    @param gap number 间隙大小
]]
function _M.Panel:set_gap(gap)
    self.style.gap = gap
    self:mark_layout_dirty()
end
--[[
    执行布局
]]
function _M.Panel:layout()
    Layout.layout(self)
end
--[[
    滚动到位置
    @param x number X偏移
    @param y number Y偏移
]]
function _M.Panel:scroll_to(x, y)
    self.scroll_x = x or self.scroll_x
    self.scroll_y = y or self.scroll_y
    self:mark_dirty()
end
--[[
    滚动到子组件
    @param child Widget 子组件
]]
function _M.Panel:scroll_to_child(child)
    if not child then return end

    local abs_x, abs_y = child:get_absolute_pos()
    local panel_abs_x, panel_abs_y = self:get_absolute_pos()

    self:scroll_to(abs_x - panel_abs_x, abs_y - panel_abs_y)
end
--[[
    渲染面板
    @param renderer Renderer 渲染器
]]
function _M.Panel:render(renderer)
    if not self.flags.visible then return end

    local colors = self.colors

    -- 绘制边框
    if self.show_border then
        renderer:draw_border(self, { border_color = colors.border, border_width = 1 })
    end

    -- 绘制标题栏
    if self.show_title then
        local title_height = 1
        renderer:fill_rect(self.x, self.y, self.width, title_height, colors.title_bg)

        local title_x = self.x + 1
        if self.show_border then
            title_x = self.x + 2
        end

        renderer:draw_text(self.title, title_x, self.y, {
            max_width = self.width - 2,
            align = "left",
            color = colors.title_fg,
        })
    end

    -- 绘制背景
    local content_y = self.y
    local content_height = self.height
    if self.show_title then
        content_y = content_y + 1
        content_height = content_height - 1
    end
    if self.show_border then
        content_height = content_height - 2
    end

    if content_height > 0 then
        renderer:fill_rect(self.x, content_y, self.width, content_height, colors.bg)
    end

    -- 执行布局
    if self.needs_layout then
        self:layout()
    end
end
--[[
    命中测试
    @param x number X坐标
    @param y number Y坐标
    @return Widget|nil 命中的组件
]]
function _M.Panel:hit_test(x, y)
    if not self.flags.visible then return nil end
    if not Base.Widget.hit_test(self, x, y) then return nil end

    -- 从后向前检查子组件
    for i = #self.children, 1, -1 do
        local child = self.children[i]
        local local_x = x - child.x
        local local_y = y - child.y

        if child:hit_test(local_x, local_y) then
            return child
        end
    end

    return self
end
return _M
