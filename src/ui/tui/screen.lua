--[[
  xiyuan_tui.screen - TUI 屏幕管理

  处理终端屏幕的初始化、刷新和清理
]]

local M = {}

-- 屏幕状态
local state = {
    initialized = false,
    width = 0,
    height = 0,
    mouse_enabled = false,
    alt_screen = false,
    cursor_x = 1,
    cursor_y = 1,
    cursor_visible = true,
    title = "",
}

-- 终端能力检测
local terms = {
    ["xterm"] = true,
    ["xterm-256color"] = true,
    ["screen"] = true,
    ["tmux"] = true,
    ["linux"] = true,
}

-- 检测终端类型
function M.detect_terminal()
    local term = os.getenv("TERM") or "unknown"

    -- 检查是否为支持的终端
    for t, _ in pairs(terms) do
        if term:find(t) then
            return term
        end
    end

    -- 默认返回检测到的终端
    return term
end

-- 获取终端大小
function M.get_size()
    local size = {width = 80, height = 24}

    -- 优先使用环境变量
    local cols = os.getenv("COLUMNS")
    local lines = os.getenv("LINES")

    if cols and lines then
        size.width = tonumber(cols) or size.width
        size.height = tonumber(lines) or size.height
        return size
    end

    -- 使用 ANSI 查询
    if state.initialized then
        io.write("\027[18t")
        io.flush()
        -- 解析响应 (格式: ESC ] 8 ; height ; width t)
    end

    return size
end

-- 初始化屏幕
function M.init(options)
    options = options or {}

    if state.initialized then
        return true
    end

    local term = M.detect_terminal()

    -- 保存光标位置
    io.write("\027[s")

    -- 进入替代屏幕缓冲区
    if options.enable_alt_screen ~= false then
        io.write("\027[?1049h")
        state.alt_screen = true
    end

    -- 隐藏光标
    io.write("\027[?25l")
    state.cursor_visible = false

    -- 启用鼠标
    if options.enable_mouse then
        -- 启用所有鼠标事件
        io.write("\027[?1002h")  -- 报告移动事件
        io.write("\027[?1015h")  -- 10 进制编码
        io.write("\027[?1006h")  -- 扩展模式
        state.mouse_enabled = true
    end

    -- 启用括号粘贴模式
    if options.enable_bracketed_paste then
        io.write("\027[?2004h")
    end

    -- 启用 UTF-8 模式
    io.write("\027[?6n")

    -- 刷新输出
    io.flush()

    -- 获取终端大小
    local size = M.get_size()
    state.width = size.width
    state.height = size.height
    state.initialized = true

    -- 清屏
    M.clear()

    return true
end

-- 清理屏幕
function M.cleanup()
    if not state.initialized then
        return
    end

    -- 显示光标
    io.write("\027[?25h")

    -- 禁用鼠标
    if state.mouse_enabled then
        io.write("\027[?1002l")
        io.write("\027[?1015l")
        io.write("\027[?1006l")
    end

    -- 禁用括号粘贴模式
    io.write("\027[?2004l")

    -- 离开替代屏幕缓冲区
    if state.alt_screen then
        io.write("\027[?1049l")
    end

    -- 恢复光标位置
    io.write("\027[u")

    -- 刷新输出
    io.flush()

    state.initialized = false
end

-- 清屏
function M.clear()
    -- ESC[2J - 清屏
    io.write("\027[2J")
    -- ESC[H - 光标移到左上角
    io.write("\027[H")
    io.flush()
end

-- 刷新屏幕
function M.refresh()
    io.flush()
end

-- 移动光标
function M.move_cursor(x, y)
    -- ESC[y;xH - 移动光标到 (x, y)
    io.write(string.format("\027[%d;%dH", y, x))
    state.cursor_x = x
    state.cursor_y = y
end

-- 获取光标位置
function M.get_cursor()
    return state.cursor_x, state.cursor_y
end

-- 显示光标
function M.show_cursor()
    if not state.cursor_visible then
        io.write("\027[?25h")
        state.cursor_visible = true
    end
end

-- 隐藏光标
function M.hide_cursor()
    if state.cursor_visible then
        io.write("\027[?25l")
        state.cursor_visible = false
    end
end

-- 设置终端标题
function M.set_title(title)
    -- OSC 0 - 设置窗口/图标标题
    io.write(string.format("\027]0;%s\007", title))
    state.title = title
end

-- 获取终端标题
function M.get_title()
    return state.title
end

-- 滚动区域
function M.scroll_region(top, bottom)
    -- ESC[top;bottom r - 设置滚动区域
    io.write(string.format("\027[%d;%dr", top, bottom))
end

-- 保存屏幕状态
function M.save()
    io.write("\027[s")
end

-- 恢复屏幕状态
function M.restore()
    io.write("\027[u")
end

-- 报告终端大小
function M.resize(width, height)
    state.width = width
    state.height = height
end

-- 获取屏幕尺寸
function M.get_dimensions()
    return state.width, state.height
end

-- 检查是否初始化
function M.is_initialized()
    return state.initialized
end

return M
