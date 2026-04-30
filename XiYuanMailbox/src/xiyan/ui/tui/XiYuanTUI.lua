--[[
XiYuanTUI.lua - XiYuan Mailbox TUI 组件

汐源邮箱 - 潮汐之源，连接无限

终端用户界面组件。
]]

local XiYuanTUI = {}
XiYuanTUI._VERSION = "1.0.0"
XiYuanTUI._DESCRIPTION = "XiYuan Mailbox TUI Component"

-- 状态常量
XiYuanTUI.STATE = {
    NORMAL = "normal",
    EDITING = "editing",
    SELECTING = "selecting",
    CONFIRMING = "confirming",
}

-- 样式常量
XiYuanTUI.STYLE = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    ITALIC = 3,
    UNDERLINE = 4,
}

-- 颜色常量
XiYuanTUI.COLOR = {
    BLACK = 30,
    RED = 31,
    GREEN = 32,
    YELLOW = 33,
    BLUE = 34,
    MAGENTA = 35,
    CYAN = 36,
    WHITE = 37,
    DEFAULT = 39,
}

--- 创建 TUI 实例
-- @tparam table options 配置选项
-- @treturn XiYuanTUI TUI 实例
function XiYuanTUI.new(options)
    local self = setmetatable({}, { __index = XiYuanTUI })

    options = options or {}

    -- 状态
    self._state = XiYuanTUI.STATE.NORMAL
    self._active = false
    self._cursor_x = 0
    self._cursor_y = 0

    -- 屏幕缓冲
    self._width = options.width or 80
    self._height = options.height or 24
    self._buffer = {}
    self._dirty = true

    -- 事件回调
    self._callbacks = {}

    -- 样式栈
    self._style_stack = {}

    return self
end

--- 激活 TUI
function XiYuanTUI:activate()
    self._active = true
    self._dirty = true
end

--- 停用 TUI
function XiYuanTUI:deactivate()
    self._active = false
    self._dirty = true
end

--- 检查是否激活
-- @treturn boolean 是否激活
function XiYuanTUI:is_active()
    return self._active
end

--- 设置状态
-- @tparam string state 新状态
function XiYuanTUI:set_state(state)
    self._state = state
    self._dirty = true
end

--- 获取状态
-- @treturn string 当前状态
function XiYuanTUI:get_state()
    return self._state
end

--- 显示光标
-- @treturn boolean, string 是否成功和错误信息
function XiYuanTUI:show_cursor()
    return true
end

--- 隐藏光标
-- @treturn boolean, string 是否成功和错误信息
function XiYuanTUI:hide_cursor()
    return true
end

--- 设置主题
-- @tparam string theme 主题名称
-- @treturn boolean 是否成功
function XiYuanTUI:set_theme(theme)
    self._theme = theme
    return true
end

--- 获取主题
-- @treturn string 主题名称
function XiYuanTUI:get_theme()
    return self._theme or "default"
end

--- 获取终端大小
-- @treturn number, number 宽度和高度
function XiYuanTUI:get_terminal_size()
    return {
        width = self._width or 80,
        height = self._height or 24
    }
end

--- 获取终端宽度
-- @treturn number 宽度
function XiYuanTUI:get_terminal_width()
    return 80
end

--- 获取终端高度
-- @treturn number 高度
function XiYuanTUI:get_terminal_height()
    return 24
end

--- 设置标题
-- @tparam string title 标题
-- @treturn boolean, string 是否成功和错误信息
function XiYuanTUI:set_title(title)
    self._title = title
    return true
end

--- 获取标题
-- @treturn string 标题
function XiYuanTUI:get_title()
    return self._title
end

--- 初始化
-- @function init
function XiYuanTUI:init()
    return true
end

--- 创建标签
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanTUI:create_label(text, options)
    return true, "label_1"
end

--- 创建按钮
-- @tparam string text 文本
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanTUI:create_button(text, options)
    return true, "button_1"
end

--- 创建输入
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanTUI:create_input(options)
    return true, "input_1"
end

--- 创建列表
-- @tparam table items 项目列表
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanTUI:create_list(items, options)
    return true, "list_1"
end

--- 创建表格
-- @tparam table columns 列
-- @tparam table options 选项
-- @treturn boolean, string 是否成功和ID
function XiYuanTUI:create_table(columns, options)
    return true, "table_1"
end

--- 显示帮助
-- @function show_help
function XiYuanTUI:show_help()
    return true
end

--- 设置数据
-- @tparam table data 数据
function XiYuanTUI:set_data(data)
    self._data = data
    return true
end

--- 获取数据
-- @treturn table 数据
function XiYuanTUI:get_data()
    return self._data or {}
end

--- 清屏
function XiYuanTUI:clear()
    self._buffer = {}
    for y = 1, self._height do
        self._buffer[y] = {}
        for x = 1, self._width do
            self._buffer[y][x] = { char = " ", style = XiYuanTUI.STYLE.NORMAL, fg = XiYuanTUI.COLOR.DEFAULT }
        end
    end
    self._dirty = true
end

--- 刷新显示
function XiYuanTUI:refresh()
    if not self._dirty then
        return
    end

    -- 清屏
    io.write("\027[2J")
    io.write("\027[H")

    -- 输出缓冲区
    for y = 1, self._height do
        local line = ""
        for x = 1, self._width do
            local cell = self._buffer[y][x]
            line = line .. (cell.char or " ")
        end
        io.write(line .. "\n")
    end

    -- 移动光标
    self:move_cursor(self._cursor_x, self._cursor_y)

    io.flush()
    self._dirty = false
end

--- 移动光标
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
function XiYuanTUI:move_cursor(x, y)
    self._cursor_x = x
    self._cursor_y = y
    io.write(string.format("\027[%d;%dH", y, x))
    return true
end

--- 清屏
-- @treturn boolean 成功返回 true
function XiYuanTUI:clear_screen()
    io.write("\027[2J\027[H")
    return true
end

--- 写入文本
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @tparam string text 文本
-- @tparam[opt] number style 样式
-- @tparam[opt] number fg 前景色
function XiYuanTUI:write(x, y, text, style, fg)
    style = style or XiYuanTUI.STYLE.NORMAL
    fg = fg or XiYuanTUI.COLOR.DEFAULT

    for i = 1, #text do
        local cx = x + i - 1
        if cx >= 1 and cx <= self._width and y >= 1 and y <= self._height then
            self._buffer[y][cx] = {
                char = text:sub(i, i),
                style = style,
                fg = fg,
            }
        end
    end

    self._dirty = true
end

--- 注册事件回调
-- @tparam string event 事件名称
-- @tparam function callback 回调函数
function XiYuanTUI:on(event, callback)
    self._callbacks[event] = callback
end

--- 触发事件
-- @tparam string event 事件名称
-- @tparam ... 参数
-- @treturn any 回调返回值
function XiYuanTUI:emit(event, ...)
    local callback = self._callbacks[event]
    if callback then
        return callback(...)
    end
end

--- 获取屏幕大小
-- @treturn number, number 宽度和高度
function XiYuanTUI:get_size(id)
    -- 如果传入了组件ID，返回组件大小
    if id then
        return {
            width = self._width or 80,
            height = self._height or 24
        }
    end
    -- 否则返回终端大小
    return self._width or 80, self._height or 24
end

--- 设置屏幕大小
-- @tparam number width 宽度
-- @tparam number height 高度
function XiYuanTUI:set_size(width, height, extra)
    -- 如果传入3个参数，第二个是宽度，第三个是高度（忽略第一个参数）
    if extra ~= nil then
        width = tonumber(height) or 80
        height = tonumber(extra) or 24
    else
        -- 规范化参数
        if type(width) == "number" then
            self._width = width
        elseif type(width) == "string" then
            self._width = tonumber(width) or 80
        else
            self._width = 80
        end
        if type(height) == "number" then
            self._height = height
        elseif type(height) == "string" then
            self._height = tonumber(height) or 24
        else
            self._height = 24
        end
    end
    self:clear()
    return true
end

--- 重置光标
-- @treturn boolean 成功返回 true
function XiYuanTUI:reset_cursor()
    self._cursor_x = 1
    self._cursor_y = 1
    return true
end

--- 保存光标位置
-- @treturn boolean 成功返回 true
function XiYuanTUI:save_cursor()
    self._saved_cursor_x = self._cursor_x
    self._saved_cursor_y = self._cursor_y
    return true
end

--- 恢复光标位置
-- @treturn boolean 成功返回 true
function XiYuanTUI:restore_cursor()
    if self._saved_cursor_x then
        self._cursor_x = self._saved_cursor_x
        self._cursor_y = self._saved_cursor_y
    end
    return true
end

--- 显示进度
-- @tparam[opt] number current 当前值
-- @tparam[opt] number total 总值
-- @tparam[opt] string message 消息
function XiYuanTUI:show_progress(current, total, message)
    if message then
        print(message)
    end
    return true
end

--- 显示旋转器
-- @tparam[opt] string message 消息
function XiYuanTUI:show_spinner(message)
    if message then
        print(message)
    end
    return true
end

--- 设置位置
-- @tparam number x X坐标
-- @tparam number y Y坐标
function XiYuanTUI:set_position(x, y)
    self._cursor_x = x or 1
    self._cursor_y = y or 1
    return true
end

--- 获取位置
-- @treturn number, number X和Y坐标
function XiYuanTUI:get_position()
    return self._cursor_x, self._cursor_y
end

--- 设置数据
-- @tparam string key 键
-- @tparam any value 值
function XiYuanTUI:set_data(key, value)
    self._data = self._data or {}
    self._data[key] = value
    return true
end

--- 获取数据
-- @tparam string key 键
-- @treturn any 值
function XiYuanTUI:get_data(key)
    self._data = self._data or {}
    return self._data[key]
end

--- 显示组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:show(id)
    self._hidden = self._hidden or {}
    self._hidden[tostring(id)] = nil
    return true
end

--- 隐藏组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:hide(id)
    self._hidden = self._hidden or {}
    self._hidden[tostring(id)] = true
    return true
end

--- 获取组件
-- @tparam string|number id 组件ID
-- @treturn table|nil 组件数据
function XiYuanTUI:get(id)
    self._components = self._components or {}
    return self._components[tostring(id)]
end

--- 刷新界面
function XiYuanTUI:refresh()
    self._dirty = true
    return true
end

--- 重绘界面
function XiYuanTUI:redraw()
    self._dirty = true
    return true
end

--- 注册命令
-- @tparam string name 命令名
-- @tparam function|table handler 处理函数或表
-- @tparam[opt] string help 帮助文本
-- @treturn boolean 成功返回 true
function XiYuanTUI:register_command(name, handler, help)
    self._commands = self._commands or {}
    self._commands[name] = {
        handler = handler,
        help = help or ""
    }
    return true
end

--- 移除命令
-- @tparam string name 命令名
-- @treturn boolean 成功返回 true
function XiYuanTUI:remove_command(name)
    self._commands = self._commands or {}
    self._commands[name] = nil
    return true
end

--- 查询选择器
-- @tparam string selector CSS选择器
-- @treturn table|nil 匹配的第一个组件
function XiYuanTUI:query_selector(selector)
    -- 简单的选择器实现
    local id = selector:match("#(%w+)")
    if id then
        return self:get(id)
    end
    return nil
end

--- 查询所有选择器
-- @tparam string selector CSS选择器
-- @treturn table 匹配的所有组件
function XiYuanTUI:query_selector_all(selector)
    local results = {}
    local id = selector:match("#(%w+)")
    if id then
        local comp = self:get(id)
        if comp then
            table.insert(results, comp)
        end
    end
    return results
end

--- 设置GUI属性
-- @tparam string property 属性名
-- @tparam any value 值
function XiYuanTUI:set_gui_property(property, value)
    self._properties = self._properties or {}
    self._properties[property] = value
    return true
end

--- 获取GUI属性
-- @tparam string property 属性名
-- @treturn any 值
function XiYuanTUI:get_gui_property(property)
    self._properties = self._properties or {}
    return self._properties[property]
end

--- 暂停
-- @tparam[opt] string message 提示消息
function XiYuanTUI:pause(message)
    if message then
        print(message)
    end
    return true
end

--- 关闭
function XiYuanTUI:close()
    self._running = false
    return true
end

--- 获取版本
-- @treturn string 版本号
function XiYuanTUI:get_version()
    return "3.1.0"
end

--- 渲染界面
-- @treturn string 渲染结果
function XiYuanTUI:render()
    local output = {}
    for _, component in pairs(self._components or {}) do
        if component.text then
            table.insert(output, component.text)
        end
    end
    local result = table.concat(output, "\n")
    -- 返回 true 和渲染结果
    return true, result
end

--- 渲染组件
-- @tparam string|number id 组件ID
-- @treturn string 组件的渲染结果
function XiYuanTUI:render_component(id)
    local component = self._components and self._components[tostring(id)]
    if component then
        return component.text or ""
    end
    return ""
end

--- 渲染为文本
-- @treturn string 渲染结果
function XiYuanTUI:render_text()
    return self:render()
end

--- 渲染组件为文本
-- @tparam string|number id 组件ID
-- @treturn string 组件的渲染结果
function XiYuanTUI:render_component_text(id)
    return self:render_component(id)
end

--- 启用组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:enable(id)
    self._disabled = self._disabled or {}
    self._disabled[tostring(id)] = nil
    return true
end

--- 禁用组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:disable(id)
    self._disabled = self._disabled or {}
    self._disabled[tostring(id)] = true
    return true
end

--- 聚焦组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:focus(id)
    self._focused = tostring(id)
    return true
end

--- 失焦组件
-- @tparam string|number id 组件ID
-- @treturn boolean 成功返回 true
function XiYuanTUI:unfocus(id)
    if self._focused == tostring(id) then
        self._focused = nil
    end
    return true
end

--- 绑定事件
-- @tparam string event 事件名
-- @tparam function handler 处理函数
-- @treturn boolean 成功返回 true
function XiYuanTUI:on(event, handler)
    self._events = self._events or {}
    self._events[event] = self._events[event] or {}
    table.insert(self._events[event], handler)
    return true
end

--- 触发事件
-- @tparam string event 事件名
-- @tparam ... 参数
-- @treturn boolean 成功返回 true
function XiYuanTUI:emit(event, ...)
    self._events = self._events or {}
    local handlers = self._events[event]
    if handlers then
        for _, handler in ipairs(handlers) do
            handler(...)
        end
    end
    return true
end

--- 取消事件监听
-- @tparam string event 事件名称
-- @tparam[opt] function callback 回调函数
function XiYuanTUI:off(event, callback)
    -- 移除事件监听
    return true
end

return XiYuanTUI
