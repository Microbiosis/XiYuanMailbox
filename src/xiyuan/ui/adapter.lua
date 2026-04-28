--[[
    XiYuan Mail - UI Adapter
    汐源邮箱 - UI 适配层

    Unified UI adapter for CLI/TUI/GUI modes.
    为 CLI/TUI/GUI 模式提供统一的 UI 适配。
]]
local _M = {}
local _VERSION = "1.0"

-- ============================================================================
-- UI Modes
-- ============================================================================

_M.mode = {
    CLI = "cli",      -- Command line only
    TUI = "tui",      -- Terminal UI
    GUI = "gui",      -- Graphical UI (HTML/browser)
}

-- ============================================================================
-- Current Mode
-- ============================================================================

local _current_mode = _M.mode.CLI
local _theme = "dark"

-- ============================================================================
-- Mode Management
-- ============================================================================

--- Set UI mode
--- @param mode string Mode name
function _M.set_mode(mode)
    if _M.mode[mode:upper()] then
        _current_mode = _M.mode[mode:upper()]
        return true
    end
    return false
end

--- Get current mode
--- @return string Current mode
function _M.get_mode()
    return _current_mode
end

--- Check if in specific mode
--- @param mode string Mode to check
--- @return boolean Is in mode
function _M.is(mode)
    return _current_mode == _M.mode[mode:upper()]
end

-- ============================================================================
-- Output Adapters
-- ============================================================================

--- Print text (mode-aware)
--- @param text string Text to print
function _M.print(text)
    if _current_mode == _M.mode.CLI then
        print(text)
    elseif _current_mode == _M.mode.TUI then
        print(text)
    elseif _current_mode == _M.mode.GUI then
        -- GUI mode: accumulate for HTML output
        _M._html_buffer = (_M._html_buffer or "") .. text .. "\n"
    end
end

--- Print with style
--- @param text string Text
--- @param style string Style class
function _M.styled_print(text, style)
    if _current_mode == _M.mode.GUI then
        _M._html_buffer = (_M._html_buffer or "") ..
            '<span class="' .. style .. '">' .. text .. '</span>'
    else
        _M.print(text)
    end
end

-- ============================================================================
-- Component Adapters
-- ============================================================================

--- Render sidebar (mode-aware)
--- @param folders table Folders data
--- @param current string Current folder
function _M.sidebar(folders, current)
    if _current_mode == _M.mode.CLI then
        -- Simple list for CLI
        for _, f in ipairs(folders) do
            local marker = (f.name == current) and "[*]" or "[ ]"
            local count = f.unread and ("(" .. f.unread .. ")") or ""
            print(string.format("  %s %s %s", marker, f.name, count))
        end
    elseif _current_mode == _M.mode.TUI then
        local tui = require("xiyuan.cli.tui")
        tui.sidebar(folders, current, tui.layout.sidebar_width)
    elseif _current_mode == _M.mode.GUI then
        _M._render_gui_sidebar(folders, current)
    end
end

--- Render email list (mode-aware)
--- @param emails table Emails data
--- @param current number Current selection
function _M.email_list(emails, current)
    if _current_mode == _M.mode.CLI then
        for i, email in ipairs(emails) do
            local marker = (i == current) and ">" or " "
            local unread = email.read and "" or "*"
            print(string.format("  %s[%s] %s - %s",
                marker, email.id, email.from, email.subject))
        end
    elseif _current_mode == _M.mode.TUI then
        local tui = require("xiyuan.cli.tui")
        tui.email_list(emails, current, tui.layout.list_width)
    elseif _current_mode == _M.mode.GUI then
        _M._render_gui_email_list(emails, current)
    end
end

--- Render email view (mode-aware)
--- @param email table Email data
function _M.email_view(email)
    if _current_mode == _M.mode.CLI then
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print("主题: " .. (email.subject or "(无)"))
        print("发件人: " .. (email.from or ""))
        print("日期: " .. (email.date or ""))
        print("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
        print("")
        print(email.body or "")
    elseif _current_mode == _M.mode.TUI then
        local tui = require("xiyuan.cli.tui")
        tui.email_view(email)
    elseif _current_mode == _M.mode.GUI then
        _M._render_gui_email_view(email)
    end
end

--- Render status bar (mode-aware)
--- @param info table Status info
function _M.status_bar(info)
    if _current_mode == _M.mode.CLI then
        -- Skip in CLI
    elseif _current_mode == _M.mode.TUI then
        local tui = require("xiyuan.cli.tui")
        tui.status_bar(info)
    elseif _current_mode == _M.mode.GUI then
        _M._render_gui_status_bar(info)
    end
end

-- ============================================================================
-- Theme Support
-- ============================================================================

--- Set theme
--- @param theme string Theme name ("dark" or "light")
function _M.set_theme(theme)
    _theme = theme
end

--- Get current theme
--- @return string Current theme
function _M.get_theme()
    return _theme
end

--- Toggle theme
function _M.toggle_theme()
    _theme = (_theme == "dark") and "light" or "dark"
end

-- ============================================================================
-- Input Adapters
-- ============================================================================

--- Get input (mode-aware)
--- @param prompt string Prompt text
--- @param default string Default value
--- @return string User input
function _M.input(prompt, default)
    if _current_mode == _M.mode.GUI then
        return ""  -- GUI handles input differently
    end
    local cli = require("xiyuan.cli")
    return cli.input(prompt, default)
end

--- Confirm (mode-aware)
--- @param prompt string Prompt
--- @param default boolean Default
--- @return boolean User choice
function _M.confirm(prompt, default)
    if _current_mode == _M.mode.GUI then
        return true  -- GUI handles differently
    end
    local cli = require("xiyuan.cli")
    return cli.confirm(prompt, default)
end

--- Select from list (mode-aware)
--- @param prompt string Prompt
--- @param items table Items
--- @param default number Default index
--- @return number, string Index and item
function _M.select(prompt, items, default)
    if _current_mode == _M.mode.GUI then
        return 1, items[1]  -- GUI handles differently
    end
    local cli = require("xiyuan.cli")
    return cli.select(prompt, items, default)
end

-- ============================================================================
-- GUI Rendering Helpers
-- ============================================================================

function _M._render_gui_sidebar(folders, current)
    _M._html_buffer = (_M._html_buffer or "") .. [[
<div class="sidebar">
    <div class="sidebar-header">汐源邮箱</div>
    <ul class="folder-list">
]]
    for _, f in ipairs(folders) do
        local active = (f.name == current) and " active" or ""
        local unread = f.unread and f.unread > 0
            and ('<span class="unread-badge">' .. f.unread .. '</span>') or ""
        _M._html_buffer = _M._html_buffer .. string.format([[
        <li class="folder-item%s">
            <span class="folder-icon">📁</span>
            <span class="folder-name">%s</span>
            %s
        </li>
]], active, f.name, unread)
    end
    _M._html_buffer = _M._html_buffer .. [[
    </ul>
</div>
]]
end

function _M._render_gui_email_list(emails, current)
    _M._html_buffer = (_M._html_buffer or "") .. [[
<div class="email-list">
    <table>
        <thead>
            <tr><th>发件人</th><th>主题</th><th>日期</th></tr>
        </thead>
        <tbody>
]]
    for i, email in ipairs(emails) do
        local row_class = (i == current) and " selected" or ""
        row_class = row_class .. (email.read and "" or " unread")
        _M._html_buffer = _M._html_buffer .. string.format([[
            <tr class="email-row%s" data-id="%d">
                <td>%s</td><td>%s</td><td>%s</td>
            </tr>
]], row_class, email.id, email.from, email.subject, email.date or "")
    end
    _M._html_buffer = _M._html_buffer .. [[
        </tbody>
    </table>
</div>
]]
end

function _M._render_gui_email_view(email)
    _M._html_buffer = (_M._html_buffer or "") .. [[
<div class="email-view">
    <div class="email-header">
        <h2>]] .. (email.subject or "") .. [[</h2>
        <div class="email-meta">
            <span>发件人: ]] .. (email.from or "") .. [[</span>
            <span>日期: ]] .. (email.date or "") .. [[</span>
        </div>
    </div>
    <div class="email-body">
]] .. (email.body or "") .. [[
    </div>
</div>
]]
end

function _M._render_gui_status_bar(info)
    _M._html_buffer = (_M._html_buffer or "") .. [[
<div class="status-bar">
    <span class="status-left">]] .. (info.left or "") .. [[</span>
    <span class="status-center">]] .. (info.center or "") .. [[</span>
    <span class="status-right">]] .. (info.right or "") .. [[</span>
</div>
]]
end

-- ============================================================================
-- HTML Output
-- ============================================================================

--- Get accumulated HTML buffer
--- @return string HTML content
function _M.get_html()
    return _M._html_buffer or ""
end

--- Clear HTML buffer
function _M.clear_html()
    _M._html_buffer = ""
end

-- ============================================================================
-- Full Page Render
-- ============================================================================

--- Render full HTML page
--- @return string Complete HTML
function _M.render_page()
    local gui = require("xiyuan.gui")
    return gui.render()
end

return _M
