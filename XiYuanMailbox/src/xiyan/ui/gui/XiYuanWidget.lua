--- XiYuanWidget.lua - GUI Widget 创建
-- GUI Widget 组件创建模块
-- @module XiYuanWidget
-- @release v3.3.0

local XiYuanWidget = {}
XiYuanWidget.__index = XiYuanWidget

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- Widget 类型
XiYuanWidget.TYPE = {
    BUTTON = "button",
    INPUT = "input",
    TEXTAREA = "textarea",
    CHECKBOX = "checkbox",
    RADIO = "radio",
    SELECT = "select",
    LIST = "list",
    TREE = "tree",
    TABLE = "table",
    IMAGE = "image",
    LINK = "link",
    LABEL = "label",
    MENU = "menu",
    MENU_ITEM = "menu_item",
    TOOLBAR = "toolbar",
    TABS = "tabs",
    PANEL = "panel",
    SPLITTER = "splitter",
    PROGRESS = "progress",
    SLIDER = "slider",
    TOGGLE = "toggle",
    DATE_PICKER = "date_picker",
    TIME_PICKER = "time_picker",
    COLOR_PICKER = "color_picker",
    FILE_PICKER = "file_picker",
    AUTOCOMPLETE = "autocomplete",
}

--- Widget 状态
XiYuanWidget.STATE = {
    NORMAL = "normal",
    HOVER = "hover",
    ACTIVE = "active",
    DISABLED = "disabled",
    FOCUSED = "focused",
    SELECTED = "selected",
    CHECKED = "checked",
    EXPANDED = "expanded",
    COLLAPSED = "collapsed",
    LOADING = "loading",
    ERROR = "error",
}

--- Widget 对齐
XiYuanWidget.ALIGN = {
    START = "start",
    CENTER = "center",
    END = "end",
    STRETCH = "stretch",
}

--- Widget 方向
XiYuanWidget.DIRECTION = {
    HORIZONTAL = "horizontal",
    VERTICAL = "vertical",
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建 Widget 模块
---@param gui table GUI 实例
---@return table
function XiYuanWidget.new(gui)
    local self = setmetatable({}, XiYuanWidget)

    self._gui = gui
    self._widgets = {}
    self._next_id = 1

    return self
end

------------------------------------------------------------------------------
-- 创建方法
------------------------------------------------------------------------------

--- 创建组件
---@param component_type string 组件类型
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create(component_type, options)
    options = options or {}

    local method_name = "create_" .. component_type
    if self[method_name] then
        return self[method_name](self, options)
    else
        -- 通用创建
        return self:_create_generic(component_type, options)
    end
end

--- 通用创建
---@private
function XiYuanWidget:_create_generic(component_type, options)
    local id = self._gui._next_id or 1
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = component_type,
        options = options,
        state = XiYuanWidget.STATE.NORMAL,
    }

    return true, tostring(id)
end

--- 创建按钮
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_button(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.BUTTON,
        text = options.text or "Button",
        icon = options.icon,
        disabled = options.disabled or false,
        tooltip = options.tooltip,
        options = options,
    }

    return true, tostring(id)
end

--- 创建输入框
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_input(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.INPUT,
        placeholder = options.placeholder or "",
        value = options.value or "",
        max_length = options.max_length,
        disabled = options.disabled or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建文本框
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_textarea(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TEXTAREA,
        placeholder = options.placeholder or "",
        value = options.value or "",
        rows = options.rows or 5,
        max_length = options.max_length,
        disabled = options.disabled or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建复选框
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_checkbox(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.CHECKBOX,
        text = options.text or "",
        checked = options.checked or false,
        disabled = options.disabled or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建单选按钮
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_radio(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.RADIO,
        text = options.text or "",
        checked = options.checked or false,
        group = options.group,
        disabled = options.disabled or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建选择框
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_select(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.SELECT,
        options = options.options or {},
        selected = options.selected,
        placeholder = options.placeholder or "Select...",
        multiple = options.multiple or false,
        disabled = options.disabled or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建列表
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_list(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.LIST,
        items = options.items or {},
        selected = options.selected,
        multi_select = options.multi_select or false,
        sortable = options.sortable or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建树
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_tree(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TREE,
        data = options.data or {},
        expanded = options.expanded or {},
        selected = options.selected,
        options = options,
    }

    return true, tostring(id)
end

--- 创建表格
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_table(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TABLE,
        columns = options.columns or {},
        rows = options.rows or {},
        selected = options.selected,
        sortable = options.sortable or true,
        resizable = options.resizable or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建图片
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_image(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.IMAGE,
        src = options.src or "",
        alt = options.alt or "",
        width = options.width,
        height = options.height,
        options = options,
    }

    return true, tostring(id)
end

--- 创建链接
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_link(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.LINK,
        text = options.text or "Link",
        href = options.href or "#",
        target = options.target or "_self",
        options = options,
    }

    return true, tostring(id)
end

--- 创建标签
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_label(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.LABEL,
        text = options.text or "",
        for_id = options.for_id,
        options = options,
    }

    return true, tostring(id)
end

--- 创建菜单
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_menu(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.MENU,
        items = options.items or {},
        options = options,
    }

    return true, tostring(id)
end

--- 创建工具栏
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_toolbar(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TOOLBAR,
        items = options.items or {},
        position = options.position or "top",
        options = options,
    }

    return true, tostring(id)
end

--- 创建标签页
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_tabs(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TABS,
        tabs = options.tabs or {},
        active = options.active or 1,
        options = options,
    }

    return true, tostring(id)
end

--- 创建面板
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_panel(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.PANEL,
        title = options.title,
        collapsible = options.collapsible or false,
        collapsed = options.collapsed or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建进度条
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_progress(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.PROGRESS,
        value = options.value or 0,
        min = options.min or 0,
        max = options.max or 100,
        show_text = options.show_text ~= false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建滑块
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_slider(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.SLIDER,
        value = options.value or 50,
        min = options.min or 0,
        max = options.max or 100,
        step = options.step or 1,
        options = options,
    }

    return true, tostring(id)
end

--- 创建开关
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_toggle(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TOGGLE,
        checked = options.checked or false,
        text = options.text,
        options = options,
    }

    return true, tostring(id)
end

--- 创建邮箱列表
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_mail_list(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = "mail_list",
        mails = options.mails or {},
        columns = options.columns or {"from", "subject", "date", "size"},
        options = options,
    }

    return true, tostring(id)
end

--- 创建邮件预览
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_mail_preview(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = "mail_preview",
        mail = options.mail,
        options = options,
    }

    return true, tostring(id)
end

--- 创建文件夹树
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_folder_tree(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = "folder_tree",
        folders = options.folders or {},
        selected = options.selected,
        options = options,
    }

    return true, tostring(id)
end

--- 创建分割器
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_splitter(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.SPLITTER,
        direction = options.direction or XiYuanWidget.DIRECTION.HORIZONTAL,
        position = options.position or 50,
        options = options,
    }

    return true, tostring(id)
end

--- 创建日期选择器
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_date_picker(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.DATE_PICKER,
        value = options.value,
        min = options.min,
        max = options.max,
        format = options.format or "%Y-%m-%d",
        options = options,
    }

    return true, tostring(id)
end

--- 创建时间选择器
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_time_picker(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.TIME_PICKER,
        value = options.value,
        format = options.format or "%H:%M",
        options = options,
    }

    return true, tostring(id)
end

--- 创建颜色选择器
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_color_picker(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.COLOR_PICKER,
        value = options.value or "#000000",
        options = options,
    }

    return true, tostring(id)
end

--- 创建文件选择器
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_file_picker(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.FILE_PICKER,
        path = options.path or "",
        filters = options.filters or {},
        multiple = options.multiple or false,
        directory = options.directory or false,
        options = options,
    }

    return true, tostring(id)
end

--- 创建自动完成
---@param options table|nil 选项
---@return boolean, string|nil
function XiYuanWidget:create_autocomplete(options)
    options = options or {}
    local id = self._gui._next_id
    self._gui._next_id = id + 1

    self._widgets[id] = {
        type = XiYuanWidget.TYPE.AUTOCOMPLETE,
        source = options.source or {},
        placeholder = options.placeholder or "",
        value = options.value or "",
        options = options,
    }

    return true, tostring(id)
end

--- 设置邮箱列表数据
---@param id string 组件ID
---@param mails table 邮件列表
function XiYuanWidget:set_mail_list(id, mails)
    local widget = self._widgets[tonumber(id)]
    if widget and widget.type == "mail_list" then
        widget.mails = mails
    end
end

--- 设置列表数据
---@param id string 组件ID
---@param items table 项目列表
function XiYuanWidget:set_list_items(id, items)
    local widget = self._widgets[tonumber(id)]
    if widget and widget.type == XiYuanWidget.TYPE.LIST then
        widget.items = items
    end
end

--- 设置表格数据
---@param id string 组件ID
---@param rows table 行数据
function XiYuanWidget:set_table_rows(id, rows)
    local widget = self._widgets[tonumber(id)]
    if widget and widget.type == XiYuanWidget.TYPE.TABLE then
        widget.rows = rows
    end
end

--- 设置树数据
---@param id string 组件ID
---@param data table 树数据
function XiYuanWidget:set_tree_data(id, data)
    local widget = self._widgets[tonumber(id)]
    if widget and widget.type == XiYuanWidget.TYPE.TREE then
        widget.data = data
    end
end

--- 设置标签页
---@param id string 组件ID
---@param tabs table 标签页
function XiYuanWidget:set_tabs(id, tabs)
    local widget = self._widgets[tonumber(id)]
    if widget and widget.type == XiYuanWidget.TYPE.TABS then
        widget.tabs = tabs or {}
    end
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanWidget.new,
    TYPE = XiYuanWidget.TYPE,
    STATE = XiYuanWidget.STATE,
    ALIGN = XiYuanWidget.ALIGN,
    DIRECTION = XiYuanWidget.DIRECTION,
}
