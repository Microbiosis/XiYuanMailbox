--[[
XiYuanTUI - XiYuan Mailbox 终端用户界面

汐源邮箱 - 潮汐之源，连接无限

提供基于终端的文本用户界面实现。
]]

------------------------------------------------------------------------------
-- 模块定义
------------------------------------------------------------------------------

local XiYuanTUI = {}
XiYuanTUI.__index = XiYuanTUI

------------------------------------------------------------------------------
-- 常量定义
------------------------------------------------------------------------------

--- 颜色
local COLOR = {
    BLACK = 0,
    RED = 1,
    GREEN = 2,
    YELLOW = 3,
    BLUE = 4,
    MAGENTA = 5,
    CYAN = 6,
    WHITE = 7,
    DEFAULT = 9,
}

--- 样式
local STYLE = {
    NORMAL = 0,
    BOLD = 1,
    DIM = 2,
    ITALIC = 3,
    UNDERLINE = 4,
    BLINK = 5,
    REVERSE = 7,
    HIDDEN = 8,
    STRIKETHROUGH = 9,
}

--- 对齐
local ALIGN = {
    LEFT = "left",
    CENTER = "center",
    RIGHT = "right",
}

--- 边框字符
local BOX_CHARS = {
    SINGLE = {
        TOP_LEFT = "┌",
        TOP_RIGHT = "┐",
        BOTTOM_LEFT = "└",
        BOTTOM_RIGHT = "┘",
        HORIZONTAL = "─",
        VERTICAL = "│",
        CROSS = "┼",
        T_RIGHT = "├",
        T_LEFT = "┤",
        T_DOWN = "┬",
        T_UP = "┴",
    },
    DOUBLE = {
        TOP_LEFT = "╔",
        TOP_RIGHT = "╗",
        BOTTOM_LEFT = "╚",
        BOTTOM_RIGHT = "╝",
        HORIZONTAL = "═",
        VERTICAL = "║",
        CROSS = "╬",
        T_RIGHT = "╠",
        T_LEFT = "╣",
        T_DOWN = "╦",
        T_UP = "╩",
    },
    ROUNDED = {
        TOP_LEFT = "╭",
        TOP_RIGHT = "╮",
        BOTTOM_LEFT = "╰",
        BOTTOM_RIGHT = "╯",
        HORIZONTAL = "─",
        VERTICAL = "│",
    },
}

--- 默认配置
local DEFAULTS = {
    width = 80,
    height = 24,
    theme = "moonlight",
    color_mode = "auto",  -- auto, true, 256, 16
   utf8 = true,
    mouse_enabled = false,
    title = "XiYuan Mailbox",
    prompt = ">",
    status_bar = true,
    key_bindings = {},
}

------------------------------------------------------------------------------
-- XiYuanTUI 实现
------------------------------------------------------------------------------

--- 创建 TUI 应用 @en Create new instance
-- @function new @en Create new instance
-- @tparam[opt] table options 配置选项 @en Create new instance
-- @treturn XiYuanTUI TUI 应用 @en Create new instance
--- 初始化 TUI @en Initialize TUI
function XiYuanTUI.new(options)
    local self = setmetatable({}, XiYuanTUI)

    self._options = {}
    for k, v in pairs(DEFAULTS) do
        self._options[k] = options and options[k] or v
    end

    -- 屏幕
    self._screen = {}
    self._width = self._options.width
    self._height = self._options.height

    -- 颜色模式
    self._color_mode = self:_detect_color_mode()

    -- 光标
    self._cursor_x = 1
    self._cursor_y = 1
    self._cursor_visible = true

    -- 视图
    self._current_view = "inbox"
    self._previous_view = nil

    -- 缓冲区
    self._output_buffer = {}

    -- 事件
    self._callbacks = {}

    -- 状态
    self._running = false
    self._focused = true

    -- 键盘绑定
    self._key_bindings = self:_default_key_bindings()

    return self
end

------------------------------------------------------------------------------
-- 初始化
------------------------------------------------------------------------------

--- 初始化 TUI @en Initialize
-- @function init @en Initialize
-- @tparam table app 主应用实例 @en Initialize
-- @treturn boolean 是否成功 @en Initialize
--- 初始化应用 @en Initialize application
function XiYuanTUI:init(app)
    self._app = app

    -- 获取终端大小
    self:_detect_terminal_size()

    -- 设置终端模式
    if not self:_setup_terminal() then
        return false
    end

    -- 注册退出处理
    self:_register_cleanup()

    return true
end

--- 检测颜色模式
--- 检测颜色模式 @en Detect color mode
function XiYuanTUI:_detect_color_mode()
    local mode = self._options.color_mode
    if mode ~= "auto" then
        return mode
    end

    -- 检查 TERM 环境变量
    local term = os.getenv("TERM") or ""

    if term:find("256") then
        return 256
    elseif term:find("color") then
        return 16
    end

    -- 尝试检测
    return 16
end

--- 检测终端大小
--- 检测终端大小 @en Detect terminal size
function XiYuanTUI:_detect_terminal_size()
    -- 优先从环境变量获取终端大小
    local cols = tonumber(os.getenv("COLUMNS"))
    local lines = tonumber(os.getenv("LINES"))
    if cols and lines then
        self._width = cols
        self._height = lines
        return
    end

    -- 尝试通过外部命令获取终端大小
    local is_windows = package.config:sub(1,1) == "\\"
    local cmd = is_windows and "mode con" or "stty size 2>/dev/null"
    local f, err = io.popen(cmd, "r")
    if f then
        local output = f:read("*a")
        f:close()
        if is_windows then
            local c = output:match("Columns:%s*(%d+)")
            local l = output:match("Lines:%s*(%d+)")
            if c and l then
                self._width = tonumber(c)
                self._height = tonumber(l)
            end
        else
            local w, h = output:match("(%d+)%s+(%d+)")
            if w and h then
                self._width = tonumber(w)
                self._height = tonumber(h)
            end
        end
    end
    -- 回退默认值
    if not self._width then self._width = 80 end
    if not self._height then self._height = 24 end
end

--- 设置终端
--- 设置终端 @en Setup terminal
function XiYuanTUI:_setup_terminal()
    -- 启用原始模式
    self:_write_raw("\027[?1049h")  -- 切换到备用屏幕
    self:_write_raw("\027[?25l")     -- 隐藏光标
    self:_write_raw("\027[?2026h")  -- 鼠标追踪开始 (如果启用)

    -- 清除屏幕
    self:clear()

    return true
end

--- 注册清理
--- 注册清理函数 @en Register cleanup
function XiYuanTUI:_register_cleanup()
    -- atexit handler
end

------------------------------------------------------------------------------
-- 屏幕操作
------------------------------------------------------------------------------

--- 清屏 @en Clear
-- @function clear
--- 清屏 @en Clear screen
function XiYuanTUI:clear()
    self:_write("\027[2J")
    self._screen = {}
    for y = 1, self._height do
        self._screen[y] = {}
        for x = 1, self._width do
            self._screen[y][x] = { char = " ", fg = -1, bg = -1, style = 0 }
        end
    end
end

--- 清行
-- @function clear_line
-- @tparam[opt] number y 行号
--- 清行 @en Clear line
function XiYuanTUI:clear_line(y)
    y = y or self._cursor_y
    for x = 1, self._width do
        self._screen[y][x] = { char = " ", fg = -1, bg = -1, style = 0 }
    end
end

--- 设置字符
-- @function set_char
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @tparam string char 字符
-- @tparam[opt] number fg 前景色
-- @tparam[opt] number bg 背景色
-- @tparam[opt] number style 样式
--- 设置字符 @en Set character
function XiYuanTUI:set_char(x, y, char, fg, bg, style)
    if x < 1 or x > self._width or y < 1 or y > self._height then
        return
    end

    self._screen[y][x] = {
        char = char,
        fg = fg or -1,
        bg = bg or -1,
        style = style or 0,
    }
end

--- 获取字符
-- @function get_char
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @treturn table 字符信息
--- 获取字符 @en Get character
function XiYuanTUI:get_char(x, y)
    if x < 1 or x > self._width or y < 1 or y > self._height then
        return nil
    end
    return self._screen[y][x]
end

--- 刷新 @en Refresh UI
-- @function refresh
--- 刷新显示 @en Refresh display
function XiYuanTUI:refresh()
    local cursor_x = self._cursor_x
    local cursor_y = self._cursor_y

    for y = 1, self._height do
        local line = ""
        local last_fg = -1
        local last_bg = -1
        local last_style = -1

        for x = 1, self._width do
            local cell = self._screen[y][x]

            -- 序列化和比较属性
            local attr_changed = false
            if cell.fg ~= last_fg then
                attr_changed = true
                last_fg = cell.fg
            end
            if cell.bg ~= last_bg then
                attr_changed = true
                last_bg = cell.bg
            end
            if cell.style ~= last_style then
                attr_changed = true
                last_style = cell.style
            end

            if attr_changed then
                line = line .. self:_format_attr(cell.fg, cell.bg, cell.style)
            end

            line = line .. cell.char
        end

        -- 移动光标并输出
        if line ~= "" then
            self:_write(string.format("\027[%d;1H", y))
            self:_write(line)
        end
    end

    -- 恢复光标位置
    self:_move_cursor(cursor_x, cursor_y)
    self:_write("\027[0m")  -- 重置属性

    -- 刷新输出
    self:_flush()
end

--- 格式化属性
--- 格式化属性 @en Format attributes
function XiYuanTUI:_format_attr(fg, bg, style)
    local codes = {}

    if fg >= 0 then
        if self._color_mode >= 256 then
            table.insert(codes, string.format("38;5;%d", fg))
        else
            table.insert(codes, tostring(30 + fg))
        end
    end

    if bg >= 0 then
        if self._color_mode >= 256 then
            table.insert(codes, string.format("48;5;%d", bg))
        else
            table.insert(codes, tostring(40 + bg))
        end
    end

    if style > 0 then
        table.insert(codes, tostring(style))
    end

    if #codes > 0 then
        return "\027[" .. table.concat(codes, ";") .. "m"
    end

    return ""
end

------------------------------------------------------------------------------
-- 光标操作
------------------------------------------------------------------------------

--- 移动光标
-- @function move @en Move
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
--- 移动光标 @en Move cursor
function XiYuanTUI:move(x, y)
    self._cursor_x = x
    self._cursor_y = y
    self:_move_cursor(x, y)
end

--- 内部移动光标 @en Internal move cursor
function XiYuanTUI:_move_cursor(x, y)
    self:_write(string.format("\027[%d;%dH", y, x))
end

--- 移动光标 (相对)
-- @function move_relative
-- @tparam number dx X 偏移
-- @tparam number dy Y 偏移
--- 相对移动 @en Move relative
function XiYuanTUI:move_relative(dx, dy)
    self:move(self._cursor_x + dx, self._cursor_y + dy)
end

--- 显示光标
-- @function show_cursor
--- 显示光标 @en Show cursor
function XiYuanTUI:show_cursor()
    self._cursor_visible = true
    self:_write("\027[?25h")
end

--- 隐藏光标
-- @function hide_cursor
--- 隐藏光标 @en Hide cursor
function XiYuanTUI:hide_cursor()
    self._cursor_visible = false
    self:_write("\027[?25l")
end

--- 保存光标位置
-- @function save_cursor
--- 保存光标位置 @en Save cursor position
function XiYuanTUI:save_cursor()
    self:_write("\027[s")
end

--- 恢复光标位置
-- @function restore_cursor
--- 恢复光标位置 @en Restore cursor position
function XiYuanTUI:restore_cursor()
    self:_write("\027[u")
end

------------------------------------------------------------------------------
-- 输出
------------------------------------------------------------------------------

--- 打印文本
-- @function print
-- @tparam string text 文本
-- @tparam[opt] number fg 前景色
-- @tparam[opt] number bg 背景色
-- @tparam[opt] number style 样式
--- 打印文本 @en Print text
function XiYuanTUI:print(text, fg, bg, style)
    for i = 1, #text do
        local char = text:sub(i, i)
        self:set_char(self._cursor_x, self._cursor_y, char, fg, bg, style)
        self._cursor_x = self._cursor_x + 1
        if self._cursor_x > self._width then
            self._cursor_x = 1
            self._cursor_y = self._cursor_y + 1
            if self._cursor_y > self._height then
                self._cursor_y = self._height
            end
        end
    end
end

--- 打印居中文本
-- @function print_center
-- @tparam string text 文本
-- @tparam[opt] number y Y 坐标
-- @tparam[opt] number fg 前景色
function XiYuanTUI:print_center(text, y, fg)
    local x = math.floor((self._width - #text) / 2) + 1
    if y then
        self:move(x, y)
    else
        self:move(x, self._cursor_y)
    end
    self:print(text, fg)
end

--- 打印右对齐文本
-- @function print_right
-- @tparam string text 文本
-- @tparam[opt] number y Y 坐标
-- @tparam[opt] number fg 前景色
function XiYuanTUI:print_right(text, y, fg)
    local x = self._width - #text + 1
    if y then
        self:move(x, y)
    else
        self:move(x, self._cursor_y)
    end
    self:print(text, fg)
end

--- 新行
-- @function newline
function XiYuanTUI:newline()
    self._cursor_x = 1
    self._cursor_y = self._cursor_y + 1
    if self._cursor_y > self._height then
        self._cursor_y = self._height
    end
end

--- 写入原始
function XiYuanTUI:_write(str)
    table.insert(self._output_buffer, str)
end

--- 刷新输出
function XiYuanTUI:_flush()
    local output = table.concat(self._output_buffer)
    io.stdout:write(output)
    io.stdout:flush()
    self._output_buffer = {}
end

--- 写入原始输出
function XiYuanTUI:_write_raw(str)
    io.stdout:write(str)
    io.stdout:flush()
end

------------------------------------------------------------------------------
-- 绘图
------------------------------------------------------------------------------

--- 绘制矩形
-- @function draw_box
-- @tparam number x1 左上 X
-- @tparam number y1 左上 Y
-- @tparam number x2 右下 X
-- @tparam number y2 右下 Y
-- @tparam[opt] string style 样式 (single/double/rounded)
-- @tparam[opt] string title 标题
function XiYuanTUI:draw_box(x1, y1, x2, y2, style, title)
    style = style or "single"
    local chars = BOX_CHARS[style] or BOX_CHARS.SINGLE

    -- 边框
    for x = x1 + 1, x2 - 1 do
        self:set_char(x, y1, chars.HORIZONTAL)
        self:set_char(x, y2, chars.HORIZONTAL)
    end

    for y = y1 + 1, y2 - 1 do
        self:set_char(x1, y, chars.VERTICAL)
        self:set_char(x2, y, chars.VERTICAL)
    end

    -- 角落
    self:set_char(x1, y1, chars.TOP_LEFT)
    self:set_char(x2, y1, chars.TOP_RIGHT)
    self:set_char(x1, y2, chars.BOTTOM_LEFT)
    self:set_char(x2, y2, chars.BOTTOM_RIGHT)

    -- 标题
    if title and #title > 0 then
        local title_x = x1 + 2
        for i = 1, #title do
            self:set_char(title_x + i - 1, y1, title:sub(i, i))
        end
    end
end

--- 绘制水平线
-- @function draw_hline
-- @tparam number y Y 坐标
-- @tparam[opt] number x1 起始 X
-- @tparam[opt] number x2 结束 X
-- @tparam[opt] string char 字符
function XiYuanTUI:draw_hline(y, x1, x2, char)
    x1 = x1 or 1
    x2 = x2 or self._width
    char = char or "─"

    for x = x1, x2 do
        self:set_char(x, y, char)
    end
end

--- 绘制垂直线
-- @function draw_vline
-- @tparam number x X 坐标
-- @tparam[opt] number y1 起始 Y
-- @tparam[opt] number y2 结束 Y
-- @tparam[opt] string char 字符
function XiYuanTUI:draw_vline(x, y1, y2, char)
    y1 = y1 or 1
    y2 = y2 or self._height
    char = char or "│"

    for y = y1, y2 do
        self:set_char(x, y, char)
    end
end

--- 绘制进度条
-- @function draw_progress
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @tparam number width 宽度
-- @tparam number fraction 进度 (0-1)
-- @tparam[opt] string empty 空字符
-- @tparam[opt] string filled 填充字符
function XiYuanTUI:draw_progress(x, y, width, fraction, empty, filled)
    empty = empty or "░"
    filled = filled or "█"

    local filled_width = math.floor(width * math.min(1, math.max(0, fraction)))

    for i = 1, width do
        local char
        if i <= filled_width then
            char = filled
        else
            char = empty
        end
        self:set_char(x + i - 1, y, char)
    end
end

--- 绘制选择条
-- @function draw_selector
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @tparam string text 文本
-- @tparam boolean selected 是否选中
-- @tparam[opt] number fg 前景色
-- @tparam[opt] number bg 背景色
function XiYuanTUI:draw_selector(x, y, text, selected, fg, bg)
    if selected then
        self:move(x, y)
        self:print("▶ ", fg, bg)
        self:print(text, fg, bg)
    else
        self:move(x + 2, y)
        self:print("  " .. text)
    end
end

------------------------------------------------------------------------------
-- 视图
------------------------------------------------------------------------------

--- 切换视图
-- @function switch_view
-- @tparam string view_name 视图名
-- @tparam[opt] table params 参数
function XiYuanTUI:switch_view(view_name, params)
    self._previous_view = self._current_view
    self._current_view = view_name
    self._view_params = params
    self:_emit("view_changed", view_name, params)
end

--- 渲染视图
-- @function render_view
-- @tparam[opt] string view_name 视图名
function XiYuanTUI:render_view(view_name)
    view_name = view_name or self._current_view

    self:clear()

    -- 视图可以携带参数
    local view_params = self._view_params or {}
    local view_renderer = self["_render_" .. view_name]
    if view_renderer then
        view_renderer(self, view_params)
    else
        self:_render_default()
    end

    self:refresh()
end

--- 渲染默认视图
function XiYuanTUI:_render_default()
    self:print_center("XiYuan Mailbox", math.floor(self._height / 2), COLOR.CYAN)
    self:print_center("Terminal Interface", math.floor(self._height / 2) + 1, COLOR.WHITE)
end

--- 渲染标题栏
-- @function render_title_bar
-- @tparam string title 标题
--- 渲染标题栏 @en Render title bar
function XiYuanTUI:render_title_bar(title)
    title = title or self._options.title
    local width = self._width

    self:draw_box(1, 1, width, 3, "single", title)
end

--- 渲染状态栏
-- @function render_status_bar
-- @tparam string status 状态文本
--- 渲染状态栏 @en Render status bar
function XiYuanTUI:render_status_bar(status)
    local y = self._height
    self:draw_hline(y, 1, self._width, "─")

    status = status or ""
    if #status > self._width - 4 then
        status = status:sub(1, self._width - 7) .. "..."
    end

    self:move(3, y)
    self:print(status, COLOR.WHITE, COLOR.BLUE)
end

--- 渲染侧边栏
-- @function render_sidebar
-- @tparam table items 项目列表
-- @tparam number selected 当前选中
--- 渲染侧边栏 @en Render sidebar
function XiYuanTUI:render_sidebar(items, selected)
    local x = 2
    local y = 5
    local max_items = self._height - 7

    for i, item in ipairs(items) do
        if i > max_items then
            break
        end

        local is_selected = (i == selected)
        self:draw_selector(x, y + i - 1, item.label, is_selected, COLOR.WHITE, COLOR.BLUE)
    end
end

--- 渲染邮件列表
-- @function render_mail_list
-- @tparam table emails 邮件列表
-- @tparam number selected 当前选中
-- @tparam number offset 偏移
--- 渲染邮件列表 @en Render mail list
function XiYuanTUI:render_mail_list(emails, selected, offset)
    offset = offset or 1
    local x = 30
    local y = 5
    local max_items = self._height - 7

    for i = offset, math.min(offset + max_items - 1, #emails) do
        local email = emails[i]
        local row = y + (i - offset)
        local is_selected = (i == selected)

        if is_selected then
            self:move(x, row)
            self:print("▶", COLOR.YELLOW)
        else
            self:move(x, row)
            self:print(" ")
        end

        -- 主题
        local subject = email.subject or "(无主题)"
        if #subject > self._width - x - 25 then
            subject = subject:sub(1, self._width - x - 28) .. "..."
        end
        self:print(subject)

        -- 发件人
        local from = email.from or ""
        if #from > 20 then
            from = from:sub(1, 17) .. "..."
        end
        self:move(self._width - 20, row)
        self:print(from, COLOR.CYAN)
    end
end

------------------------------------------------------------------------------
-- 视图：收件箱
------------------------------------------------------------------------------

function XiYuanTUI:_render_inbox(params)
    params = params or {}
    local folders = params.folders or {}
    local emails = params.emails or {}
    local selected_folder = params.selected_folder or 1
    local selected_mail = params.selected_mail or 1
    local unread_count = params.unread_count or 0

    -- 标题栏
    local title = string.format(" 收件箱 [%d 未读]", unread_count)
    self:render_title_bar(title)

    -- 侧边栏（文件夹）
    self:render_sidebar(folders, selected_folder)
    self:draw_vline(28, 4, self._height - 2)

    -- 邮件列表
    if #emails > 0 then
        self:render_mail_list(emails, selected_mail)
    else
        self:move(32, self._height / 2)
        self:print("收件箱为空", COLOR.WHITE)
    end

    -- 状态栏
    local status = string.format(" j/k 移动  Enter 打开  c 撰写  / 搜索  q 退出 | 共 %d 封", #emails)
    self:render_status_bar(status)
end

------------------------------------------------------------------------------
-- 视图：邮件阅读
------------------------------------------------------------------------------

function XiYuanTUI:_render_mail_view(params)
    params = params or {}
    local mail = params.mail or {}
    local show_full = params.show_full ~= false

    -- 标题栏
    self:render_title_bar(" " .. (mail.subject or "(无主题)"))

    -- 邮件头
    local y = 5
    self:move(3, y)
    self:print("发件人: ", COLOR.WHITE)
    self:print(mail.from or "", COLOR.CYAN)
    y = y + 2

    self:move(3, y)
    self:print("收件人: ", COLOR.WHITE)
    self:print(mail.to or "", COLOR.CYAN)
    y = y + 1

    if mail.cc and mail.cc ~= "" then
        self:move(3, y)
        self:print("抄送:   ", COLOR.WHITE)
        self:print(mail.cc, COLOR.CYAN)
        y = y + 1
    end

    self:move(3, y)
    self:print("日期:   ", COLOR.WHITE)
    self:print(mail.date or "", COLOR.WHITE)
    y = y + 2

    -- 分隔线
    self:draw_hline(y, 3, self._width - 2, "─")
    y = y + 1

    -- 正文（简单分页）
    local body = mail.body or ""
    local max_lines = self._height - y - 2
    local lines = {}
    for line in body:gmatch("[^\n]+") do
        table.insert(lines, line)
    end

    local offset = params.body_offset or 0
    for i = 1, max_lines do
        local idx = offset + i
        if idx <= #lines then
            self:move(3, y + i - 1)
            local line = lines[idx]
            if #line > self._width - 6 then
                line = line:sub(1, self._width - 9) .. "..."
            end
            self:print(line, COLOR.WHITE)
        end
    end

    -- 状态栏
    local info = ""
    if mail.attachments and #mail.attachments > 0 then
        info = string.format(" [%d 附件] ", #mail.attachments)
    end
    local status = string.format(" r 回复  f 转发  d 删除  a 归档  q 返回 | 第 %d/%d 行%s",
        offset + 1, #lines, info)
    self:render_status_bar(status)
end

------------------------------------------------------------------------------
-- 视图：撰写
------------------------------------------------------------------------------

function XiYuanTUI:_render_compose(params)
    params = params or {}
    local mode = params.mode or "compose"
    local to = params.to or ""
    local cc = params.cc or ""
    local subject = params.subject or ""
    local body = params.body or ""
    local cursor_field = params.cursor_field or "to"

    -- 标题栏
    local titles = { compose = "撰写新邮件", reply = "回复邮件", forward = "转发邮件" }
    self:render_title_bar(" " .. (titles[mode] or "撰写"))

    local y = 5
    local x_label = 3
    local x_input = 10

    -- 收件人
    self:move(x_label, y)
    self:print("收件人:", COLOR.WHITE)
    self:move(x_input, y)
    self:print(to ~= "" and to or "(输入收件人)", to ~= "" and COLOR.WHITE or COLOR.WHITE)
    y = y + 2

    -- 抄送
    self:move(x_label, y)
    self:print("抄送:", COLOR.WHITE)
    self:move(x_input, y)
    self:print(cc ~= "" and cc or "(可选)", cc ~= "" and COLOR.WHITE or COLOR.WHITE)
    y = y + 2

    -- 主题
    self:move(x_label, y)
    self:print("主题:", COLOR.WHITE)
    self:move(x_input, y)
    self:print(subject ~= "" and subject or "(邮件主题)", subject ~= "" and COLOR.WHITE or COLOR.WHITE)
    y = y + 1

    -- 分隔线
    self:draw_hline(y, 3, self._width - 2, "─")
    y = y + 1

    -- 正文区域
    local body_lines = {}
    for line in (body or ""):gmatch("[^\n]+") do
        table.insert(body_lines, line)
    end
    if #body_lines == 0 then table.insert(body_lines, "") end

    local max_body = self._height - y - 2
    for i = 1, max_body do
        self:move(3, y + i - 1)
        if i <= #body_lines then
            local line = body_lines[i]
            if #line > self._width - 6 then
                line = line:sub(1, self._width - 9)
            end
            self:print(line, COLOR.WHITE)
        end
    end

    -- 状态栏
    local status = " Ctrl+S 保存草稿  Ctrl+Enter 发送  Esc 放弃 | 正在编辑: "
        .. cursor_field
    self:render_status_bar(status)
end

------------------------------------------------------------------------------
-- 视图：设置
------------------------------------------------------------------------------

function XiYuanTUI:_render_settings(params)
    params = params or {}
    local sections = params.sections or {
        { id = "general",    label = "通用设置" },
        { id = "accounts",   label = "账户管理" },
        { id = "appearance", label = "外观主题" },
        { id = "notifications", label = "通知" },
        { id = "security",   label = "安全隐私" },
        { id = "shortcuts",  label = "快捷键" },
        { id = "about",      label = "关于" },
    }
    local selected = params.selected or 1
    local current_section = sections[selected]
    local content = params.content or {}

    -- 标题栏
    self:render_title_bar(" 设置")

    -- 左侧导航
    self:render_sidebar(sections, selected)
    self:draw_vline(28, 4, self._height - 2)

    -- 右侧内容
    if current_section then
        self:move(32, 5)
        self:print(current_section.label, COLOR.WHITE)
        self:draw_hline(6, 32, self._width - 3, "─")

        local row = 8
        for _, item in ipairs(content) do
            if row >= self._height - 2 then break end
            self:move(32, row)
            self:print(item.label or item.key or "", COLOR.WHITE)
            if item.value then
                self:move(self._width - #tostring(item.value) - 2, row)
                self:print(tostring(item.value), COLOR.CYAN)
            end
            row = row + 1
        end
    end

    self:render_status_bar(" j/k 选择  Enter 进入  q 返回")
end

------------------------------------------------------------------------------
-- 视图：搜索
------------------------------------------------------------------------------

function XiYuanTUI:_render_search(params)
    params = params or {}
    local query = params.query or ""
    local results = params.results or {}
    local selected = params.selected or 1
    local is_searching = params.searching or false

    -- 标题栏
    self:render_title_bar(" 搜索邮件")

    -- 搜索框
    self:move(3, 5)
    self:print("搜索: ", COLOR.WHITE)
    self:print(query ~= "" and query or "____________________", COLOR.WHITE)
    if is_searching then
        self:print(" ...", COLOR.YELLOW)
    end
    self:draw_hline(7, 3, self._width - 2, "─")

    -- 结果列表
    if #results > 0 then
        local max_items = self._height - 10
        for i = 1, math.min(#results, max_items) do
            local result = results[i]
            local row = 9 + i - 1
            if i == selected then
                self:move(3, row)
                self:print("▶", COLOR.YELLOW)
            else
                self:move(3, row)
                self:print(" ")
            end

            self:move(6, row)
            local subject = result.subject or "(无主题)"
            if #subject > 40 then subject = subject:sub(1, 37) .. "..." end
            self:print(subject, COLOR.WHITE)

            local from = result.from or ""
            if #from > 20 then from = from:sub(1, 17) .. "..." end
            self:move(self._width - #from - 2, row)
            self:print(from, COLOR.CYAN)
        end
    elseif query ~= "" and not is_searching then
        self:move(3, 10)
        self:print("无搜索结果: " .. query, COLOR.WHITE)
    else
        self:move(3, 10)
        self:print("输入关键词搜索邮件...", COLOR.WHITE)
    end

    self:render_status_bar(" Enter 搜索  j/k 选择  q 返回")
end

------------------------------------------------------------------------------
-- 视图：通讯录
------------------------------------------------------------------------------

function XiYuanTUI:_render_contacts(params)
    params = params or {}
    local contacts = params.contacts or {}
    local selected = params.selected or 1
    local groups = params.groups or {
        { label = "所有联系人" },
        { label = "常用联系人" },
        { label = "群组" },
    }
    local selected_group = params.selected_group or 1

    self:render_title_bar(" 通讯录")

    -- 分组
    self:render_sidebar(groups, selected_group)
    self:draw_vline(28, 4, self._height - 2)

    -- 联系人列表
    if #contacts > 0 then
        local max_items = self._height - 8
        for i = 1, math.min(#contacts, max_items) do
            local c = contacts[i]
            local row = 5 + i - 1
            if i == selected then
                self:move(31, row)
                self:print("▶", COLOR.YELLOW)
            else
                self:move(31, row)
                self:print(" ")
            end

            -- 头像占位
            self:move(34, row)
            self:print("●", COLOR.CYAN)

            self:move(37, row)
            self:print(c.name or "", COLOR.WHITE)

            if c.email then
                self:move(self._width - #c.email - 2, row)
                self:print(c.email, COLOR.WHITE)
            end
        end
    else
        self:move(32, self._height / 2)
        self:print("通讯录为空", COLOR.WHITE)
    end

    local status = string.format(" j/k 选择  Enter 查看  n 新建  q 返回 | %d 位联系人", #contacts)
    self:render_status_bar(status)
end

------------------------------------------------------------------------------
-- 视图：规则管理
------------------------------------------------------------------------------

function XiYuanTUI:_render_rules(params)
    params = params or {}
    local rules = params.rules or {}
    local selected = params.selected or 1

    self:render_title_bar(" 邮件规则")

    local max_items = self._height - 8
    for i = 1, math.min(#rules, max_items) do
        local rule = rules[i]
        local row = 5 + (i - 1) * 3
        if row + 2 < self._height then
            if i == selected then
                self:move(3, row)
                self:print("▶", COLOR.YELLOW)
            else
                self:move(3, row)
                self:print(" ")
            end

            self:move(6, row)
            self:print(rule.name or "未命名规则", COLOR.WHITE)
            self:print("  [" .. (rule.enabled ~= false and "启用" or "禁用") .. "]", COLOR.CYAN)

            self:move(6, row + 1)
            local condition = rule.condition or ""
            if #condition > self._width - 10 then
                condition = condition:sub(1, self._width - 13) .. "..."
            end
            self:print("条件: " .. condition, COLOR.WHITE)

            self:draw_hline(row + 2, 6, self._width - 3, "-")
        end
    end

    if #rules == 0 then
        self:move(3, self._height / 2)
        self:print("暂无规则，按 n 创建", COLOR.WHITE)
    end

    self:render_status_bar(" n 新建  e 编辑  d 删除  Space 启用/禁用  q 返回")
end

------------------------------------------------------------------------------
-- 输入
------------------------------------------------------------------------------

--- 读取按键 @en Read key
-- @function read_key
-- @treturn string 按键名
--- 读取按键 @en Read key
function XiYuanTUI:read_key()
    local key = io.stdin:read(1)
    if not key then
        return nil
    end

    -- ESC 序列
    if key == "\027" then
        local next = io.stdin:read(1)
        if next == "[" then
            local seq = io.stdin:read(1)
            if seq == "A" then return "UP"
            elseif seq == "B" then return "DOWN"
            elseif seq == "C" then return "RIGHT"
            elseif seq == "D" then return "LEFT"
            elseif seq == "H" then return "HOME"
            elseif seq == "F" then return "END"
            elseif seq == "5" then
                io.stdin:read(1)  -- 跳过 ~
                return "PAGE_UP"
            elseif seq == "6" then
                io.stdin:read(1)
                return "PAGE_DOWN"
            end
        elseif next == "O" then
            local seq = io.stdin:read(1)
            if seq == "H" then return "HOME"
            elseif seq == "F" then return "END"
            end
        end
        return "ESC"
    end

    -- 控制字符
    local byte = key:byte(1)
    if byte < 32 then
        if byte == 13 then return "ENTER"
        elseif byte == 9 then return "TAB"
        elseif byte == 127 then return "BACKSPACE"
        elseif byte == 3 then return "CTRL_C"
        end
    end

    return key
end

--- 读取输入
-- @function read_input
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @tparam number max_length 最大长度 @en Read input
-- @tparam[opt] string mask 遮罩字符
-- @treturn string 输入内容
--- 读取输入 @en Read input
function XiYuanTUI:read_input(x, y, max_length, mask)
    self:move(x, y)
    self:show_cursor()

    local input = ""
    local cursor = 1

    while true do
        local key = self:read_key()

        if key == "ENTER" then
            break
        elseif key == "ESC" then
            input = ""
            break
        elseif key == "BACKSPACE" then
            if cursor > 1 then
                cursor = cursor - 1
                input = input:sub(1, -2)
                self:move(x + cursor - 1, y)
                self:print(" ")
                self:move(x + cursor - 1, y)
            end
        elseif key == "LEFT" then
            if cursor > 1 then
                cursor = cursor - 1
                self:move(x + cursor - 1, y)
            end
        elseif key == "RIGHT" then
            if cursor < #input + 1 then
                cursor = cursor + 1
                self:move(x + cursor - 1, y)
            end
        elseif key == "HOME" then
            cursor = 1
            self:move(x, y)
        elseif key == "END" then
            cursor = #input + 1
            self:move(x + cursor - 1, y)
        elseif #key == 1 and (#input < max_length or max_length == 0) then
            -- 普通字符
            local char = key
            if mask then
                self:print(mask)
            else
                self:print(char)
            end
            input = input:sub(1, cursor - 1) .. char .. input:sub(cursor)
            cursor = cursor + 1
        end

        self:refresh()
    end

    self:hide_cursor()
    return input
end

--- 读取选择
-- @function read_selection
-- @tparam table items 项目列表
-- @tparam number x X 坐标
-- @tparam number y Y 坐标
-- @treturn number 选中的索引
--- 读取选择 @en Read selection
function XiYuanTUI:read_selection(items, x, y)
    local selected = 1
    local max_items = self._height - y - 2

    self:render_view()
    self:refresh()

    while true do
        -- 高亮当前选择
        for i, item in ipairs(items) do
            if i <= max_items then
                local row = y + i
                self:move(x, row)
                if i == selected then
                    self:print("▶ " .. item, COLOR.YELLOW)
                else
                    self:print("  " .. item)
                end
            end
        end
        self:refresh()

        local key = self:read_key()

        if key == "UP" then
            if selected > 1 then
                selected = selected - 1
            end
        elseif key == "DOWN" then
            if selected < math.min(#items, max_items) then
                selected = selected + 1
            end
        elseif key == "ENTER" then
            return selected
        elseif key == "ESC" or key == "CTRL_C" then
            return 0
        end
    end
end

------------------------------------------------------------------------------ @en Register listener
-- 事件 @en Register listener
------------------------------------------------------------------------------ @en Register listener

--- 注册事件 @en Register event
function XiYuanTUI:on(event, callback)
    if not self._callbacks[event] then
        self._callbacks[event] = {}
    end
    table.insert(self._callbacks[event], callback)
end

--- 触发事件 @en Emit event
function XiYuanTUI:_emit(event, ...)
    local callbacks = self._callbacks[event]
    if callbacks then
        for _, callback in ipairs(callbacks) do
            pcall(callback, ...)
        end
    end
end

------------------------------------------------------------------------------
-- 默认键盘绑定
------------------------------------------------------------------------------

--- 默认按键绑定 @en Default key bindings
function XiYuanTUI:_default_key_bindings()
    return {
        ["q"] = "quit",
        ["Q"] = "quit",
        ["j"] = "down",
        ["k"] = "up",
        ["h"] = "left",
        ["l"] = "right",
        ["g"] = "goto_top",
        ["G"] = "goto_bottom",
        ["o"] = "open",
        ["r"] = "reply",
        ["n"] = "new",
        ["/"] = "search",
        ["?"] = "help",
        ["i"] = "inbox",
        ["s"] = "sent",
        ["d"] = "draft",
        ["t"] = "trash",
        ["m"] = "compose",
    }
end

------------------------------------------------------------------------------
-- 运行循环 @en Run
------------------------------------------------------------------------------ @en Run

--- 运行 @en Run
-- @function run @en Run
--- 运行应用 @en Run application
function XiYuanTUI:run()
    self._running = true
    self:_emit("started")

    self:render_view()

    while self._running do
        local key = self:read_key()

        if key == "CTRL_C" then
            if self:_confirm_quit() then
                break
            end
        elseif key then
            self:_handle_key(key)
        end

        self:refresh()
    end

    self:_cleanup()
    self:_emit("stopped")
end

--- 处理按键
--- 处理按键 @en Handle key
function XiYuanTUI:_handle_key(key)
    -- 检查绑定
    local action = self._key_bindings[key]
    if action then
        self:_emit("action", action)
    end

    -- 触发视图特定处理
    local handler = self["_handle_" .. self._current_view]
    if handler then
        handler(self, key)
    end
end

--- 确认退出
--- 确认退出 @en Confirm quit
function XiYuanTUI:_confirm_quit()
    self:move(1, self._height)
    self:print("确定退出? (y/n): ")
    local key = self:read_key()
    return key == "y" or key == "Y"
end

--- 清理
--- 清理资源 @en Cleanup resources
function XiYuanTUI:_cleanup()
    self:clear()
    self:move(1, 1)
    self:show_cursor()
    self:_write_raw("\027[?1049l")  -- 切换回主屏幕
end

--- 停止 @en Stop
-- @function stop @en Stop
--- 停止应用 @en Stop application
function XiYuanTUI:stop()
    self._running = false
end

------------------------------------------------------------------------------
-- 模块导出
------------------------------------------------------------------------------

XiYuanTUI.COLOR = COLOR
XiYuanTUI.STYLE = STYLE
XiYuanTUI.ALIGN = ALIGN
XiYuanTUI.BOX_CHARS = BOX_CHARS

return XiYuanTUI
