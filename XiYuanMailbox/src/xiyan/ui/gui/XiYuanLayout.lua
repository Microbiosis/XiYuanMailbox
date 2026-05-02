--- XiYuanLayout.lua - GUI 布局管理
-- GUI 布局管理模块
-- @module XiYuanLayout
-- @release v3.3.0

local XiYuanLayout = {}
XiYuanLayout.__index = XiYuanLayout

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 布局类型
XiYuanLayout.TYPE = {
    VERTICAL = "vertical",
    HORIZONTAL = "horizontal",
    GRID = "grid",
    BOX = "box",
    STACK = "stack",
    PANED = "paned",
    OVERLAY = "overlay",
    FIXED = "fixed",
}

--- 对齐方式
XiYuanLayout.ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    FILL = "fill",
    STRETCH = "stretch",
}

--- 填充方式
XiYuanLayout.PACK = {
    START = "start",
    END = "end",
    FILL = "fill",
    EXPAND = "expand",
}

--- 边距
XiYuanLayout.MARGIN = {
    TOP = "margin_top",
    BOTTOM = "margin_bottom",
    LEFT = "margin_left",
    RIGHT = "margin_right",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建布局模块
---@param gui table GUI 实例
---@return table
function XiYuanLayout.new(gui)
    local self = setmetatable({}, XiYuanLayout)

    self._gui = gui
    self._layouts = {}
    self._current_layout = nil

    return self
end

------------------------------------------------------------------------------
-- 布局应用
------------------------------------------------------------------------------

--- 应用布局
---@param layout_type string 布局类型
---@param options table|nil 选项
---@return boolean
function XiYuanLayout:apply(layout_type, options)
    options = options or {}

    local method_name = "apply_" .. layout_type
    if self[method_name] then
        return self[method_name](self, options)
    else
        return false, "Unknown layout type: " .. layout_type
    end
end

--- 应用垂直布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_vertical(options)
    options.type = XiYuanLayout.TYPE.VERTICAL
    options.spacing = options.spacing or 5
    options.padding = options.padding or 0
    options.align = options.align or XiYuanLayout.ALIGN.START

    self._current_layout = options
    return true
end

--- 应用水平布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_horizontal(options)
    options.type = XiYuanLayout.TYPE.HORIZONTAL
    options.spacing = options.spacing or 5
    options.padding = options.padding or 0
    options.align = options.align or XiYuanLayout.ALIGN.START

    self._current_layout = options
    return true
end

--- 应用网格布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_grid(options)
    options.type = XiYuanLayout.TYPE.GRID
    options.columns = options.columns or 2
    options.rows = options.rows
    options.spacing = options.spacing or 5
    options.padding = options.padding or 0
    options.homogeneous = options.homogeneous or false

    self._current_layout = options
    return true
end

--- 应用盒子布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_box(options)
    options.type = XiYuanLayout.TYPE.BOX
    options.orientation = options.orientation or XiYuanLayout.TYPE.VERTICAL
    options.spacing = options.spacing or 5
    options.padding = options.padding or 0
    options.expand = options.expand or false
    options.fill = options.fill or true

    self._current_layout = options
    return true
end

--- 应用堆叠布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_stack(options)
    options.type = XiYuanLayout.TYPE.STACK
    options.visible_child = options.visible_child

    self._current_layout = options
    return true
end

--- 应用分栏布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_paned(options)
    options.type = XiYuanLayout.TYPE.PANED
    options.orientation = options.orientation or XiYuanLayout.TYPE.HORIZONTAL
    options.position = options.position or 50
    options.resizable = options.resizable ~= false

    self._current_layout = options
    return true
end

--- 应用覆盖布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_overlay(options)
    options.type = XiYuanLayout.TYPE.OVERLAY
    options.base = options.base
    options.overlays = options.overlays or {}

    self._current_layout = options
    return true
end

--- 应用固定布局
---@param options table 选项
---@return boolean
function XiYuanLayout:apply_fixed(options)
    options.type = XiYuanLayout.TYPE.FIXED
    options.children = options.children or {}

    self._current_layout = options
    return true
end

------------------------------------------------------------------------------
-- 布局操作
------------------------------------------------------------------------------

--- 添加子元素
---@param child table 子元素
---@param options table|nil 布局选项
function XiYuanLayout:add(child, options)
    if not self._current_layout then
        return false
    end

    options = options or {}
    options.expand = options.expand or false
    options.fill = options.fill or true
    options.padding = options.padding or 0

    if not self._current_layout.children then
        self._current_layout.children = {}
    end

    table.insert(self._current_layout.children, {
        child = child,
        options = options,
    })

    return true
end

--- 移除子元素
---@param child table 子元素
function XiYuanLayout:remove(child)
    if not self._current_layout or not self._current_layout.children then
        return false
    end

    for i, item in ipairs(self._current_layout.children) do
        if item.child == child then
            table.remove(self._current_layout.children, i)
            return true
        end
    end

    return false
end

--- 清除所有子元素
function XiYuanLayout:clear()
    if self._current_layout and self._current_layout.children then
        self._current_layout.children = {}
    end
end

--- 获取子元素数量
---@return number
function XiYuanLayout:get_count()
    if not self._current_layout or not self._current_layout.children then
        return 0
    end
    return #self._current_layout.children
end

--- 获取当前布局
---@return table|nil
function XiYuanLayout:get_current()
    return self._current_layout
end

--- 获取布局类型
---@return string|nil
function XiYuanLayout:get_type()
    if self._current_layout then
        return self._current_layout.type
    end
    return nil
end

------------------------------------------------------------------------------
-- 布局属性
------------------------------------------------------------------------------

--- 设置间距
---@param spacing number 间距
function XiYuanLayout:set_spacing(spacing)
    if self._current_layout then
        self._current_layout.spacing = spacing
    end
end

--- 获取间距
---@return number|nil
function XiYuanLayout:get_spacing()
    if self._current_layout then
        return self._current_layout.spacing
    end
    return nil
end

--- 设置填充
---@param fill boolean 是否填充
function XiYuanLayout:set_fill(fill)
    if self._current_layout then
        self._current_layout.fill = fill
    end
end

--- 设置扩展
---@param expand boolean 是否扩展
function XiYuanLayout:set_expand(expand)
    if self._current_layout then
        self._current_layout.expand = expand
    end
end

--- 设置边距
---@param margin table 边距 {top, bottom, left, right}
function XiYuanLayout:set_margin(margin)
    if self._current_layout then
        self._current_layout.margin = margin
    end
end

--- 获取边距
---@return table|nil
function XiYuanLayout:get_margin()
    if self._current_layout then
        return self._current_layout.margin
    end
    return nil
end

------------------------------------------------------------------------------
-- 预定义布局
------------------------------------------------------------------------------

--- 创建邮箱视图布局
---@return table
function XiYuanLayout:create_mail_view_layout()
    return {
        type = XiYuanLayout.TYPE.HORIZONTAL,
        children = {
            {
                widget = "folder_tree",
                width = 200,
                resizable = true,
            },
            {
                widget = "mail_list",
                width = 300,
                resizable = true,
            },
            {
                widget = "mail_preview",
                expand = true,
            },
        },
    }
end

--- 创建编辑器布局
---@return table
function XiYuanLayout:create_editor_layout()
    return {
        type = XiYuanLayout.TYPE.VERTICAL,
        children = {
            {
                widget = "toolbar",
                height = 40,
            },
            {
                widget = "composer",
                expand = true,
            },
            {
                widget = "statusbar",
                height = 25,
            },
        },
    }
end

--- 创建设置页面布局
---@return table
function XiYuanLayout:create_settings_layout()
    return {
        type = XiYuanLayout.TYPE.HORIZONTAL,
        children = {
            {
                widget = "settings_list",
                width = 200,
            },
            {
                widget = "settings_content",
                expand = true,
            },
        },
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanLayout.new,
    TYPE = XiYuanLayout.TYPE,
    ALIGN = XiYuanLayout.ALIGN,
    PACK = XiYuanLayout.PACK,
    MARGIN = XiYuanLayout.MARGIN,
}
