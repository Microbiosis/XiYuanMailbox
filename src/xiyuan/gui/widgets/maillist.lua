--[[
    xiyuan.gui.widgets.maillist
    邮件列表组件 - ProtonMail 风格邮件列表

    Author: 汐源邮箱团队
    Version: 1.0.0
]]
local _M = {}
local theme = require("xiyuan.gui.themes")

local state = {
    emails = {},
    selected_ids = {},
    current_email = nil,
    sort_by = "date",
    sort_order = "desc",
    listeners = {
        email_selected = {},
        email_action = {},
        selection_changed = {}
    }
}

function _M.set_emails(emails)
    state.emails = emails or {}
    _M.apply_sort()
end

function _M.add_email(email)
    table.insert(state.emails, email)
    _M.apply_sort()
end

function _M.remove_email(email_id)
    for i, email in ipairs(state.emails) do
        if email.id == email_id then
            table.remove(state.emails, i)
            return true
        end
    end
    return false
end

function _M.get_email_by_id(email_id)
    for _, email in ipairs(state.emails) do
        if email.id == email_id then return email end
    end
    return nil
end

function _M.set_current_email(email_id)
    state.current_email = email_id
    local email = _M.get_email_by_id(email_id)
    for _, callback in ipairs(state.listeners.email_selected) do
        callback(email)
    end
end

function _M.get_current_email()
    if state.current_email then
        return _M.get_email_by_id(state.current_email)
    end
    return nil
end

function _M.toggle_select(email_id)
    if state.selected_ids[email_id] then
        state.selected_ids[email_id] = nil
    else
        state.selected_ids[email_id] = true
    end
    for _, callback in ipairs(state.listeners.selection_changed) do
        callback(state.selected_ids)
    end
end

function _M.get_selected_ids()
    local ids = {}
    for id in pairs(state.selected_ids) do
        table.insert(ids, id)
    end
    return ids
end

function _M.apply_sort()
    local field = state.sort_by
    local order = state.sort_order == "asc" and 1 or -1
    table.sort(state.emails, function(a, b)
        local val_a = a[field] or 0
        local val_b = b[field] or 0
        if field == "subject" or field == "from" then
            val_a = (a[field] or ""):lower()
            val_b = (b[field] or ""):lower()
        elseif field == "date" then
            val_a = a.timestamp or 0
            val_b = b.timestamp or 0
        end
        if val_a < val_b then return order == -1 end
        if val_a > val_b then return order == 1 end
        return false
    end)
end

function _M.set_sort(field, order)
    state.sort_by = field or state.sort_by
    state.sort_order = order or state.sort_order
    _M.apply_sort()
end

function _M.toggle_star(email_id)
    local email = _M.get_email_by_id(email_id)
    if email then
        email.starred = not email.starred
        for _, callback in ipairs(state.listeners.email_action) do
            callback("star", email_id, email.starred)
        end
    end
end

function _M.on_email_selected(callback)
    table.insert(state.listeners.email_selected, callback)
end

function _M.on_email_action(callback)
    table.insert(state.listeners.email_action, callback)
end

function _M.on_selection_changed(callback)
    table.insert(state.listeners.selection_changed, callback)
end

local function format_date(timestamp)
    if not timestamp then return "" end
    local diff = os.time() - timestamp
    if diff < 60 then return "刚刚"
    elseif diff < 3600 then return math.floor(diff / 60) .. " 分钟前"
    elseif diff < 86400 then return math.floor(diff / 3600) .. " 小时前"
    elseif diff < 604800 then return math.floor(diff / 86400) .. " 天前"
    else return os.date("%Y-%m-%d", timestamp) end
end

local function truncate(text, max_len)
    text = text or ""
    if #text > max_len then
        return text:sub(1, max_len - 3) .. "..."
    end
    return text
end

function _M.render()
    local t = theme.get_current()
    local html = {}
    local function css(key) return t[key] or "#000000" end

    table.insert(html, string.format([[
<div class="mail-list-toolbar">
    <div class="toolbar-left">
        <input type="checkbox" id="select-all" class="checkbox">
        <button class="toolbar-btn" data-action="refresh" title="刷新">🔄</button>
        <div class="dropdown">
            <button class="toolbar-btn" data-action="more">⋯</button>
        </div>
    </div>
    <div class="toolbar-center"><span class="email-count">%d 封邮件</span></div>
    <div class="toolbar-right">
        <button class="toolbar-btn" data-sort="date-desc">↕️</button>
    </div>
</div>
<div class="mail-list">
]], #state.emails))

    if #state.emails == 0 then
        table.insert(html, [[<div class="empty-state"><div class="empty-icon">📭</div><div class="empty-text">暂无邮件</div></div>]])
    else
        for _, email in ipairs(state.emails) do
            local is_selected = state.selected_ids[email.id]
            local is_current = state.current_email == email.id
            local is_unread = not email.read
            local is_starred = email.starred
            local sender = email.from_name or email.from or "未知"
            local subject = email.subject or "(无主题)"
            local preview = truncate(email.preview or email.body or "", 80)
            local date = format_date(email.timestamp)
            local avatar = sender:sub(1, 1):upper()
            local row_class = "mail-item" .. (is_selected and " selected" or "") .. (is_current and " current" or "") .. (is_unread and " unread" or "")

            table.insert(html, string.format([[
<div class="%s" data-email-id="%s">
    <input type="checkbox" class="mail-checkbox" %s>
    <button class="star-btn%s" data-action="star" data-email-id="%s">%s</button>
    <div class="mail-avatar">%s</div>
    <div class="mail-content">
        <div class="mail-row">
            <span class="mail-sender">%s</span>
            <span class="mail-date">%s</span>
        </div>
        <div class="mail-subject">%s</div>
        <div class="mail-preview">%s</div>
    </div>
</div>]],
                row_class, email.id, is_selected and "checked" or "",
                is_starred and " starred" or "", email.id, is_starred and "⭐" or "☆",
                avatar, sender, date,
                (subject:gsub("<", "&lt;"):gsub(">", "&gt;")),
                (preview:gsub("<", "&lt;"):gsub(">", "&gt;"))
            ))
        end
    end

    table.insert(html, "</div>")

    table.insert(html, string.format([[
<style>
.mail-list-container {
    width: 400px;
    min-width: 300px;
    height: 100vh;
    background: %s;
    border-right: 1px solid %s;
    display: flex;
    flex-direction: column;
}
.mail-list-toolbar {
    display: flex;
    align-items: center;
    padding: 12px 16px;
    border-bottom: 1px solid %s;
    gap: 12px;
}
.toolbar-left, .toolbar-right { display: flex; align-items: center; gap: 8px; }
.toolbar-center { flex: 1; text-align: center; }
.email-count { font-size: 12px; color: %s; }
.toolbar-btn {
    width: 32px;
    height: 32px;
    border: none;
    border-radius: 6px;
    background: transparent;
    cursor: pointer;
    font-size: 16px;
}
.toolbar-btn:hover { background: %s; }
.checkbox { width: 18px; height: 18px; cursor: pointer; }
.mail-list { flex: 1; overflow-y: auto; }
.mail-item {
    display: flex;
    align-items: center;
    padding: 12px 16px;
    border-bottom: 1px solid %s;
    cursor: pointer;
    gap: 8px;
}
.mail-item:hover { background: %s; }
.mail-item.current { background: %s; }
.mail-item.selected { background: %s; }
.mail-item.unread .mail-sender, .mail-item.unread .mail-subject { font-weight: 600; }
.star-btn { width: 24px; height: 24px; border: none; background: transparent; cursor: pointer; font-size: 16px; opacity: 0.5; }
.star-btn:hover, .star-btn.starred { opacity: 1; }
.mail-avatar {
    width: 36px;
    height: 36px;
    border-radius: 50%%;
    background: %s;
    color: white;
    display: flex;
    align-items: center;
    justify-content: center;
    font-weight: 600;
    flex-shrink: 0;
}
.mail-content { flex: 1; min-width: 0; }
.mail-row { display: flex; justify-content: space-between; margin-bottom: 4px; }
.mail-sender { font-size: 14px; color: %s; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.mail-date { font-size: 12px; color: %s; flex-shrink: 0; }
.mail-subject { font-size: 13px; color: %s; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; margin-bottom: 2px; }
.mail-preview { font-size: 12px; color: %s; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
.empty-state { display: flex; flex-direction: column; align-items: center; justify-content: center; height: 100%%; color: %s; }
.empty-icon { font-size: 48px; margin-bottom: 16px; }
.empty-text { font-size: 14px; }
</style>
    ]],
        css("bg_primary"), css("border"), css("border"),
        css("text_secondary"), css("bg_hover"),
        css("border"), css("bg_hover"), css("bg_selected"), css("bg_active"),
        css("accent_info"),
        css("text_primary"), css("text_secondary"), css("text_primary"), css("text_secondary"),
        css("text_tertiary")
    ))

    return table.concat(html, "\n")
end

return _M
