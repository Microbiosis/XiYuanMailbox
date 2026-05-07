--- XiYuanLayout.lua - GUI 布局管理
-- GUI 布局管理模块
-- @module XiYuanLayout
-- @release V3.3.0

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

--- 窗口级布局模式（Proton Mail 启发）
XiYuanLayout.WINDOW_MODE = {
    THREE_COLUMN = "three_column",   -- 侧边栏 + 列表 + 阅读 + 右侧面板
    TWO_COLUMN   = "two_column",     -- 侧边栏 + 列表/阅读切换
    SINGLE_COLUMN = "single_column", -- 单栏全屏
    COMPOSE      = "compose",        -- 撰写/编辑两栏
    SETTINGS     = "settings",       -- 设置两栏
}

--- 自适应断点
XiYuanLayout.BREAKPOINT = {
    DESKTOP_LARGE = 1200,   -- 完整三栏 + 右侧面板
    DESKTOP       = 960,    -- 两栏（可收起阅读面板）
    TABLET        = 720,    -- 单栏（收起侧边栏）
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
-- 窗口级布局模式（Proton Mail 启发）
------------------------------------------------------------------------------

--- 确定当前窗口宽度应使用的布局模式
---@param width number 窗口宽度
---@param current_view string 当前视图
---@return string 布局模式
function XiYuanLayout:determine_mode(width, current_view)
    if current_view == "compose" then return XiYuanLayout.WINDOW_MODE.COMPOSE end
    if current_view == "settings" then return XiYuanLayout.WINDOW_MODE.SETTINGS end
    if current_view == "search" then return XiYuanLayout.WINDOW_MODE.TWO_COLUMN end

    if width >= XiYuanLayout.BREAKPOINT.DESKTOP then
        return XiYuanLayout.WINDOW_MODE.THREE_COLUMN
    elseif width >= XiYuanLayout.BREAKPOINT.TABLET then
        return XiYuanLayout.WINDOW_MODE.TWO_COLUMN
    else
        return XiYuanLayout.WINDOW_MODE.SINGLE_COLUMN
    end
end

--- 获取当前布局模式下的面板可见性
---@param mode string 布局模式
---@return table { sidebar, list, reading, right_panel }
function XiYuanLayout:get_panel_visibility(mode)
    if mode == XiYuanLayout.WINDOW_MODE.THREE_COLUMN then
        return { sidebar = true, list = true, reading = true, right_panel = true }
    elseif mode == XiYuanLayout.WINDOW_MODE.TWO_COLUMN then
        return { sidebar = true, list = true, reading = false, right_panel = false }
    elseif mode == XiYuanLayout.WINDOW_MODE.SINGLE_COLUMN then
        return { sidebar = false, list = true, reading = false, right_panel = false }
    elseif mode == XiYuanLayout.WINDOW_MODE.COMPOSE then
        return { sidebar = false, list = false, reading = false, right_panel = false }
    elseif mode == XiYuanLayout.WINDOW_MODE.SETTINGS then
        return { sidebar = true, list = false, reading = false, right_panel = false }
    else
        return { sidebar = true, list = true, reading = true, right_panel = true }
    end
end

--- 创建收件箱三栏布局
---@param options table { sidebar_width, list_width, right_panel_width }
---@return table
function XiYuanLayout:create_inbox_layout(options)
    options = options or {}
    return {
        type = XiYuanLayout.TYPE.HORIZONTAL,
        children = {
            { widget = "sidebar",      width = options.sidebar_width or 240, resizable = true },
            { widget = "mail_list",    width = options.list_width or 360,    resizable = true },
            { widget = "reading_pane", expand = true },
            { widget = "right_panel",  width = options.right_panel_width or 48 },
        },
        adapt = {
            [XiYuanLayout.WINDOW_MODE.TWO_COLUMN] = {
                hide = { "reading_pane", "right_panel" },
                resize = { mail_list = "*" },
            },
            [XiYuanLayout.WINDOW_MODE.SINGLE_COLUMN] = {
                hide = { "sidebar", "reading_pane", "right_panel" },
                resize = { mail_list = "*" },
            },
        },
    }
end

--- 创建撰写/编辑两栏布局
---@param options table
---@return table
function XiYuanLayout:create_compose_layout(options)
    options = options or {}
    return {
        type = XiYuanLayout.TYPE.VERTICAL,
        children = {
            { widget = "compose_toolbar", height = 48 },
            {
                type = XiYuanLayout.TYPE.HORIZONTAL,
                children = {
                    { widget = "editor", expand = true },
                    { widget = "side_panel", width = options.panel_width or 280 },
                },
            },
            { widget = "compose_statusbar", height = 28 },
        },
    }
end

--- 创建搜索布局
---@return table
function XiYuanLayout:create_search_layout()
    return {
        type = XiYuanLayout.TYPE.VERTICAL,
        children = {
            { widget = "search_header", height = 64 },
            { widget = "search_results", expand = true },
        },
    }
end

--- 创建通讯录布局
---@return table
function XiYuanLayout:create_contacts_layout()
    return {
        type = XiYuanLayout.TYPE.HORIZONTAL,
        children = {
            { widget = "contact_groups", width = 200 },
            { widget = "contact_list",   width = 300 },
            { widget = "contact_detail", expand = true },
        },
    }
end

--- 创建日历面板布局
---@return table
function XiYuanLayout:create_calendar_layout()
    return {
        type = XiYuanLayout.TYPE.VERTICAL,
        children = {
            { widget = "calendar_header", height = 48 },
            { widget = "calendar_grid",   expand = true },
        },
    }
end

--- 创建规则管理布局
---@return table
function XiYuanLayout:create_rules_layout()
    return {
        type = XiYuanLayout.TYPE.HORIZONTAL,
        children = {
            { widget = "rule_list", width = 320 },
            { widget = "rule_editor", expand = true },
        },
    }
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return XiYuanLayout
