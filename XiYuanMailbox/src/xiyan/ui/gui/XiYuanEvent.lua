--- XiYuanEvent.lua - GUI 事件系统
-- GUI 事件处理模块
-- @module XiYuanEvent
-- @release v3.3.0

local XiYuanEvent = {}
XiYuanEvent.__index = XiYuanEvent

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 事件类型
XiYuanEvent.EVENT_TYPE = {
    -- 鼠标事件
    MOUSE_CLICK = "mouse_click",
    MOUSE_DOUBLE_CLICK = "mouse_double_click",
    MOUSE_DOWN = "mouse_down",
    MOUSE_UP = "mouse_up",
    MOUSE_MOVE = "mouse_move",
    MOUSE_ENTER = "mouse_enter",
    MOUSE_LEAVE = "mouse_leave",
    MOUSE_WHEEL = "mouse_wheel",

    -- 键盘事件
    KEY_PRESS = "key_press",
    KEY_RELEASE = "key_release",
    KEY_DOWN = "key_down",
    KEY_UP = "key_up",
    TEXT_INPUT = "text_input",
    HOTKEY = "hotkey",

    -- 窗口事件
    WINDOW_RESIZE = "window_resize",
    WINDOW_MOVE = "window_move",
    WINDOW_FOCUS = "window_focus",
    WINDOW_BLUR = "window_blur",
    WINDOW_CLOSE = "window_close",
    WINDOW_MINIMIZE = "window_minimize",
    WINDOW_MAXIMIZE = "window_maximize",
    WINDOW_RESTORE = "window_restore",

    -- 视图事件
    VIEW_CHANGED = "view_changed",
    VIEW_LOADING = "view_loading",
    VIEW_LOADED = "view_loaded",

    -- 邮件事件
    MAIL_SELECTED = "mail_selected",
    MAIL_OPENED = "mail_opened",
    MAIL_DELETED = "mail_deleted",
    MAIL_MOVED = "mail_moved",
    MAIL_FLAGGED = "mail_flagged",
    MAIL_ARCHIVED = "mail_archived",

    -- 列表事件
    LIST_ITEM_CLICK = "list_item_click",
    LIST_ITEM_DOUBLE_CLICK = "list_item_double_click",
    LIST_SELECTION_CHANGED = "list_selection_changed",
    LIST_SORT_CHANGED = "list_sort_changed",
    LIST_SCROLL = "list_scroll",

    -- 表单事件
    FORM_SUBMIT = "form_submit",
    FORM_CHANGE = "form_change",
    FORM_VALIDATE = "form_validate",
    FORM_RESET = "form_reset",

    -- 对话框事件
    DIALOG_OPEN = "dialog_open",
    DIALOG_CLOSE = "dialog_close",
    DIALOG_CONFIRM = "dialog_confirm",
    DIALOG_CANCEL = "dialog_cancel",

    -- 主题事件
    THEME_CHANGED = "theme_changed",
    THEME_MODE_CHANGED = "theme_mode_changed",
    THEME_APPLIED = "theme_applied",

    -- 通知事件
    NOTIFICATION_SHOW = "notification_show",
    NOTIFICATION_CLICK = "notification_click",
    NOTIFICATION_DISMISS = "notification_dismiss",

    -- 拖拽事件
    DRAG_START = "drag_start",
    DRAG_MOVE = "drag_move",
    DRAG_END = "drag_end",
    DROP = "drop",

    -- 触摸事件
    TOUCH_START = "touch_start",
    TOUCH_MOVE = "touch_move",
    TOUCH_END = "touch_end",
    TAP = "tap",
    LONG_PRESS = "long_press",
    PINCH = "pinch",
    SWIPE = "swipe",
}

--- 修饰键
XiYuanEvent.MODIFIER = {
    NONE = 0,
    CTRL = 1,
    ALT = 2,
    SHIFT = 4,
    META = 8,
}

--- 鼠标按钮
XiYuanEvent.MOUSE_BUTTON = {
    LEFT = 1,
    MIDDLE = 2,
    RIGHT = 3,
    WHEEL_UP = 4,
    WHEEL_DOWN = 5,
}

------------------------------------------------------------------------------
-- 构造函数
------------------------------------------------------------------------------

--- 创建事件模块
---@param gui table GUI 实例
---@return table
function XiYuanEvent.new(gui)
    local self = setmetatable({}, XiYuanEvent)

    self._gui = gui
    self._handlers = {}
    self._event_queue = {}
    self._hotkeys = {}
    self._bound_events = {}

    -- 初始化事件类型
    for _, event_type in pairs(XiYuanEvent.EVENT_TYPE) do
        self._handlers[event_type] = {}
    end

    return self
end

------------------------------------------------------------------------------
-- 事件绑定
------------------------------------------------------------------------------

--- 绑定事件
---@param event_type string 事件类型
---@param callback function 回调函数
---@param options table|nil 选项
---@return function 取消绑定函数
function XiYuanEvent:bind(event_type, callback, options)
    if not self._handlers[event_type] then
        self._handlers[event_type] = {}
    end

    options = options or {}
    local handler = {
        callback = callback,
        priority = options.priority or 0,
        once = options.once or false,
        context = options.context or nil,
    }

    table.insert(self._handlers[event_type], handler)

    -- 按优先级排序
    table.sort(self._handlers[event_type], function(a, b)
        return a.priority > b.priority
    end)

    -- 返回取消绑定函数
    local bound_handler = handler
    return function()
        self:unbind(event_type, bound_handler)
    end
end

--- 解绑事件
---@param event_type string 事件类型
---@param handler table 处理程序
function XiYuanEvent:unbind(event_type, handler)
    if not self._handlers[event_type] then
        return
    end

    for i, h in ipairs(self._handlers[event_type]) do
        if h == handler then
            table.remove(self._handlers[event_type], i)
            return
        end
    end
end

--- 解绑所有事件
---@param event_type string|nil 事件类型
function XiYuanEvent:unbind_all(event_type)
    if event_type then
        self._handlers[event_type] = {}
    else
        for et, _ in pairs(self._handlers) do
            self._handlers[et] = {}
        end
    end
end

------------------------------------------------------------------------------
-- 事件触发
------------------------------------------------------------------------------

--- 触发事件
---@param event_type string 事件类型
---@param data table|nil 事件数据
---@return table 事件结果
function XiYuanEvent:emit(event_type, data)
    if not self._handlers[event_type] then
        return { stopped = false, results = {} }
    end

    local results = {}
    local event_data = data or {}

    -- 添加事件元数据
    event_data.type = event_type
    event_data.timestamp = os.time()
    event_data.target = self._gui

    -- 执行所有处理程序
    local i = 1
    while i <= #self._handlers[event_type] do
        local handler = self._handlers[event_type][i]

        local success, result = pcall(handler.callback, event_data)

        if not success then
            -- 处理错误
            table.insert(results, {
                success = false,
                error = result,
            })
        else
            table.insert(results, {
                success = true,
                result = result,
            })

            -- 检查是否停止传播
            if result == false or event_data.stopped then
                event_data.stopped = true
                break
            end
        end

        -- 如果是一次性处理器，移除它
        if handler.once then
            table.remove(self._handlers[event_type], i)
        else
            i = i + 1
        end
    end

    return {
        stopped = event_data.stopped,
        results = results,
    }
end

--- 异步触发事件
---@param event_type string 事件类型
---@param data table|nil 事件数据
function XiYuanEvent:emit_async(event_type, data)
    table.insert(self._event_queue, {
        type = event_type,
        data = data,
    })
end

--- 处理事件队列
---@return number 处理的事件数
function XiYuanEvent:process_queue()
    local count = 0
    while #self._event_queue > 0 do
        local event = table.remove(self._event_queue, 1)
        self:emit(event.type, event.data)
        count = count + 1
    end
    return count
end

------------------------------------------------------------------------------
-- 快捷键
------------------------------------------------------------------------------

--- 注册快捷键
---@param key string 键
---@param modifier number 修饰键
---@param callback function 回调
---@return function 取消绑定函数
function XiYuanEvent:bind_hotkey(key, modifier, callback)
    modifier = modifier or XiYuanEvent.MODIFIER.NONE
    local hotkey_id = key .. "_" .. modifier

    self._hotkeys[hotkey_id] = {
        key = key,
        modifier = modifier,
        callback = callback,
    }

    return function()
        self._hotkeys[hotkey_id] = nil
    end
end

--- 解绑快捷键
---@param key string 键
---@param modifier number|nil 修饰键
function XiYuanEvent:unbind_hotkey(key, modifier)
    modifier = modifier or XiYuanEvent.MODIFIER.NONE
    local hotkey_id = key .. "_" .. modifier
    self._hotkeys[hotkey_id] = nil
end

--- 处理快捷键
---@param key string 键
---@param modifier number 修饰键
---@return boolean 是否处理
function XiYuanEvent:handle_hotkey(key, modifier)
    local hotkey_id = key .. "_" .. modifier

    -- 尝试精确匹配
    if self._hotkeys[hotkey_id] then
        local success, result = pcall(self._hotkeys[hotkey_id].callback)
        return success and result ~= false
    end

    -- 尝试无修饰键匹配
    local no_modifier_id = key .. "_" .. XiYuanEvent.MODIFIER.NONE
    if modifier ~= XiYuanEvent.MODIFIER.NONE and self._hotkeys[no_modifier_id] then
        local success, result = pcall(self._hotkeys[no_modifier_id].callback)
        return success and result ~= false
    end

    return false
end

------------------------------------------------------------------------------
-- 事件创建
------------------------------------------------------------------------------

--- 创建鼠标事件
---@param event_type string 事件类型
---@param x number X 坐标
---@param y number Y 坐标
---@param button number 鼠标按钮
---@return table
function XiYuanEvent.create_mouse_event(event_type, x, y, button)
    return {
        type = event_type,
        x = x,
        y = y,
        button = button or XiYuanEvent.MOUSE_BUTTON.LEFT,
        timestamp = os.time(),
    }
end

--- 创建键盘事件
---@param event_type string 事件类型
---@param key string 键
---@param modifier number 修饰键
---@return table
function XiYuanEvent.create_key_event(event_type, key, modifier)
    return {
        type = event_type,
        key = key,
        modifier = modifier or XiYuanEvent.MODIFIER.NONE,
        timestamp = os.time(),
    }
end

--- 创建窗口事件
---@param event_type string 事件类型
---@param width number 宽度
---@param height number 高度
---@return table
function XiYuanEvent.create_window_event(event_type, width, height)
    return {
        type = event_type,
        width = width,
        height = height,
        timestamp = os.time(),
    }
end

------------------------------------------------------------------------------
-- 事件过滤
------------------------------------------------------------------------------

--- 添加事件过滤器
---@param event_type string 事件类型
---@param filter function 过滤器函数
function XiYuanEvent:add_filter(event_type, filter)
    if not self._filters then
        self._filters = {}
    end
    if not self._filters[event_type] then
        self._filters[event_type] = {}
    end
    table.insert(self._filters[event_type], filter)
end

--- 应用过滤器
---@param event_type string 事件类型
---@param event_data table 事件数据
---@return boolean 是否通过
function XiYuanEvent:apply_filters(event_type, event_data)
    if not self._filters or not self._filters[event_type] then
        return true
    end

    for _, filter in ipairs(self._filters[event_type]) do
        local success, result = pcall(filter, event_data)
        if success and result == false then
            return false
        end
    end

    return true
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

return {
    new = XiYuanEvent.new,
    EVENT_TYPE = XiYuanEvent.EVENT_TYPE,
    MODIFIER = XiYuanEvent.MODIFIER,
    MOUSE_BUTTON = XiYuanEvent.MOUSE_BUTTON,
    create_mouse_event = XiYuanEvent.create_mouse_event,
    create_key_event = XiYuanEvent.create_key_event,
    create_window_event = XiYuanEvent.create_window_event,
}
