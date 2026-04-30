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
    local self = setmetatable({}, XiYuanTUI)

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
function XiYuanTUI:get_size()
    return self._width, self._height
end

--- 设置屏幕大小
-- @tparam number width 宽度
-- @tparam number height 高度
function XiYuanTUI:set_size(width, height)
    self._width = width
    self._height = height
    self:clear()
end

return XiYuanTUI
