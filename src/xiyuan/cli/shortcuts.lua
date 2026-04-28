--[[
    XiYuan Mail - Keyboard Shortcuts
    汐源邮箱 - 键盘快捷键

    Provides keyboard shortcut handling for TUI/CLI.
    为 TUI/CLI 提供键盘快捷键支持。
]]
local _M = {}
local _VERSION = "1.0"

-- ============================================================================
-- Key Definitions
-- ============================================================================

_M.keys = {
    -- Control keys
    CTRL_A = "\1", CTRL_B = "\2", CTRL_C = "\3", CTRL_D = "\4",
    CTRL_E = "\5", CTRL_F = "\6", CTRL_G = "\7", CTRL_H = "\8",
    CTRL_I = "\9", CTRL_J = "\10", CTRL_K = "\11", CTRL_L = "\12",
    CTRL_M = "\13", CTRL_N = "\14", CTRL_O = "\15", CTRL_P = "\16",
    CTRL_Q = "\17", CTRL_R = "\18", CTRL_S = "\19", CTRL_T = "\20",
    CTRL_U = "\21", CTRL_V = "\22", CTRL_W = "\23", CTRL_X = "\24",
    CTRL_Y = "\25", CTRL_Z = "\26", CTRL_ESC = "\27", CTRL_LBRACKET = "\27",

    -- Arrow keys
    UP = "\27[A", DOWN = "\27[B", RIGHT = "\27[C", LEFT = "\27[D",
    HOME = "\27[H", END = "\27[F", PAGE_UP = "\27[5~", PAGE_DOWN = "\27[6~",
    INSERT = "\27[2~", DELETE = "\27[3~",

    -- Function keys
    F1 = "\27[OP", F2 = "\27[OQ", F3 = "\27[OR", F4 = "\27[OS",
    F5 = "\27[15~", F6 = "\27[17~", F7 = "\27[18~", F8 = "\27[19~",
    F9 = "\27[20~", F10 = "\27[21~", F11 = "\27[23~", F12 = "\27[24~",

    -- Special
    ENTER = "\13", TAB = "\9", ESC = "\27", BACKSPACE = "\127",
    SPACE = " ", QUESTION = "?", SLASH = "/",
}

-- ============================================================================
-- Shortcut Definitions
-- ============================================================================

_M.shortcuts = {
    -- Navigation
    {key = "j", action = "next", desc = "下一项"},
    {key = "k", action = "prev", desc = "上一项"},
    {key = "gg", action = "first", desc = "跳到首项"},
    {key = "G", action = "last", desc = "跳到尾项"},
    {key = "h", action = "left", desc = "左面板"},
    {key = "l", action = "right", desc = "右面板"},
    {key = "o", action = "open", desc = "打开/查看"},
    {key = "Enter", action = "open", desc = "打开"},

    -- Email actions
    {key = "r", action = "reply", desc = "回复"},
    {key = "R", action = "reply_all", desc = "全部回复"},
    {key = "f", action = "forward", desc = "转发"},
    {key = "d", action = "delete", desc = "删除"},
    {key = "s", action = "star", desc = "星标"},
    {key = "u", action = "unread", desc = "标记未读"},
    {key = "a", action = "archive", desc = "归档"},

    -- Compose
    {key = "c", action = "compose", desc = "新邮件"},
    {key = "m", action = "send", desc = "发送"},
    {key = "Ctrl+d", action = "draft", desc = "保存草稿"},
    {key = "Ctrl+e", action = "edit_draft", desc = "编辑草稿"},

    -- Search
    {key = "/", action = "search", desc = "搜索"},
    {key = "?", action = "help_keys", desc = "快捷键帮助"},
    {key = "\\", action = "filter", desc = "过滤器"},

    -- Folders
    {key = "gi", action = "goto_inbox", desc = "收件箱"},
    {key = "gs", action = "goto_sent", desc = "已发送"},
    {key = "gd", action = "goto_drafts", desc = "草稿箱"},
    {key = "gt", action = "goto_trash", desc = "垃圾箱"},
    {key = "ga", action = "goto_archive", desc = "归档"},

    -- System
    {key = "q", action = "quit", desc = "退出"},
    {key = "Ctrl+r", action = "refresh", desc = "刷新"},
    {key = "t", action = "toggle_theme", desc = "切换主题"},
    {key = "p", action = "settings", desc = "设置"},
    {key = "z", action = "zoom", desc = "缩放"},

    -- Selection
    {key = "v", action = "visual", desc = "选择模式"},
    {key = "*", action = "select_all", desc = "全选"},
    {key = "n", action = "deselect", desc = "取消选择"},
}

-- ============================================================================
-- Shortcut Handler
-- ============================================================================

local _handlers = {}
local _seq_buffer = ""
local _seq_timeout = 0.3  -- seconds for key sequence

--- Register handler for action
--- @param action string Action name
--- @param handler function Handler function
function _M.on(action, handler)
    _handlers[action] = handler
end

--- Handle key press
--- @param key string Pressed key
--- @return boolean|nil Handled action or nil
function _M.handle(key)
    -- Check for sequences (like gg)
    if _seq_buffer ~= "" then
        local seq = _seq_buffer .. key
        for _, shortcut in ipairs(_shortcuts) do
            if shortcut.key == seq and _handlers[shortcut.action] then
                _seq_buffer = ""
                return _handlers[shortcut.action]()
            end
        end
    end

    -- Reset buffer for non-alphabetic keys
    if key:match("[A-Za-z]") then
        _seq_buffer = key
    else
        _seq_buffer = ""
    end

    -- Single key lookup
    for _, shortcut in ipairs(_shortcuts) do
        if shortcut.key == key and _handlers[shortcut.action] then
            return _handlers[shortcut.action]()
        end
    end

    -- Ctrl key check (match control characters)
    local byte = key:byte()
    if byte and byte >= 1 and byte <= 26 then
        local ctrl_key = "CTRL_" .. string.char(64 + byte)
        if _M.keys[ctrl_key] and _handlers[ctrl_key:lower()] then
            return _handlers[ctrl_key:lower()]()
        end
    end

    return nil
end

-- ============================================================================
-- Help & Display
-- ============================================================================

--- Get shortcuts for specific context
--- @param context string Context name
--- @return table Shortcuts
function _M.get_context(context)
    -- Return all for now, can filter by context later
    return _shortcuts
end

--- Show shortcut help
function _M.help()
    local cli = require("xiyuan.cli")
    cli.step("键盘快捷键")
    cli.sep()

    local groups = {
        ["导航"] = {"j", "k", "gg", "G", "h", "l", "o", "Enter"},
        ["邮件"] = {"r", "R", "f", "d", "s", "u", "a"},
        ["编辑"] = {"c", "m", "Ctrl+d", "Ctrl+e"},
        ["搜索"] = {"/", "?", "\\"},
        ["文件夹"] = {"gi", "gs", "gd", "gt", "ga"},
        ["系统"] = {"q", "Ctrl+r", "t", "p", "z"},
    }

    for group, keys in pairs(groups) do
        print(cli.c.bold .. group .. ":" .. cli.c.reset)
        for _, key in ipairs(keys) do
            for _, s in ipairs(_shortcuts) do
                if s.key == key then
                    print(string.format("  %-10s %s", key, s.desc))
                    break
                end
            end
        end
        print("")
    end
end

--- Show key binding summary
--- @param width number Display width
function _M.summary(width)
    width = width or 60
    local cli = require("xiyuan.cli")

    print(cli.c.dim .. string.rep("-", width) .. cli.c.reset)
    print(cli.c.bold .. "快捷键 / Shortcuts" .. cli.c.reset)
    print(cli.c.dim .. string.rep("-", width) .. cli.c.reset)

    for _, s in ipairs(_shortcuts) do
        print(string.format("  %-12s %s", s.key, s.desc))
    end

    print(cli.c.dim .. string.rep("-", width) .. cli.c.reset)
end

return _M
