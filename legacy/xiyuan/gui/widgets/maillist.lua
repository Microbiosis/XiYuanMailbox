--[[
    XiYuan Mail - Mail List Widget
    汐源邮箱 - 邮件列表组件

    ProtonMail-style email list with selection and sorting.
    ProtonMail 风格的邮件列表，支持选择和排序功能。

    Features:
    - Email list display with preview
    - Multi-selection support
    - Sorting by date, sender, subject
    - Unread/starred indicators
    - Keyboard navigation
    - Event callbacks

    Author: XiYuan Mail Team / 汐源邮箱团队
    Version: 1.0
]]
local _M = {}

-- ============================================================================
-- Module Dependencies / 模块依赖
-- ============================================================================
local theme = require("xiyuan.gui.themes")  -- Theme module / 主题模块

-- ============================================================================
-- Component State / 组件状态
-- ============================================================================
local state = {
    emails = {},                    -- Email list / 邮件列表
    selected_ids = {},               -- Selected email IDs / 选中的邮件 ID
    current_email = nil,             -- Currently viewed email / 当前查看的邮件
    sort_by = "date",                -- Sort field / 排序字段
    sort_order = "desc",             -- Sort order (asc/desc) / 排序顺序
    listeners = {                    -- Event listeners / 事件监听器
        email_selected = {},          -- Email selection callback / 邮件选择回调
        email_action = {},             -- Email action callback / 邮件操作回调
        selection_changed = {}         -- Selection change callback / 选择变更回调
    }
}

-- ============================================================================
-- Email Management / 邮件管理
-- ============================================================================

--- Set email list / 设置邮件列表
--- @param emails table Email array / 邮件数组
function _M.set_emails(emails)
    state.emails = emails or {}
    _M.apply_sort()
end

--- Add email to list / 添加邮件到列表
--- @param email table Email data / 邮件数据
function _M.add_email(email)
    table.insert(state.emails, email)
    _M.apply_sort()
end

--- Remove email from list / 从列表移除邮件
--- @param email_id string Email ID / 邮件 ID
--- @return boolean Success / 成功
function _M.remove_email(email_id)
    for i, email in ipairs(state.emails) do
        if email.id == email_id then
            table.remove(state.emails, i)
            return true
        end
    end
    return false
end

--- Get email by ID / 通过 ID 获取邮件
--- @param email_id string Email ID / 邮件 ID
--- @return table|nil Email data / 邮件数据
function _M.get_email_by_id(email_id)
    for _, email in ipairs(state.emails) do
        if email.id == email_id then
            return email
        end
    end
    return nil
end

-- ============================================================================
-- Selection Management / 选择管理
-- ============================================================================

--- Set current email / 设置当前邮件
--- @param email_id string Email ID / 邮件 ID
function _M.set_current_email(email_id)
    state.current_email = email_id
    local email = _M.get_email_by_id(email_id)
    for _, callback in ipairs(state.listeners.email_selected) do
        callback(email)
    end
end

--- Get current email / 获取当前邮件
--- @return table|nil Current email / 当前邮件
function _M.get_current_email()
    if state.current_email then
        return _M.get_email_by_id(state.current_email)
    end
    return nil
end

--- Toggle email selection / 切换邮件选择状态
--- @param email_id string Email ID / 邮件 ID
function _M.toggle_select(email_id)
    if state.selected_ids[email_id] then
        state.selected_ids[email_id] = nil
    else
        state.selected_ids[email_id] = true
    end
    -- Notify listeners / 通知监听器
    for _, callback in ipairs(state.listeners.selection_changed) do
        callback(state.selected_ids)
    end
end

--- Select all emails / 全选邮件
function _M.select_all()
    for _, email in ipairs(state.emails) do
        state.selected_ids[email.id] = true
    end
end

--- Deselect all emails / 取消全选
function _M.deselect_all()
    state.selected_ids = {}
end

--- Get selected count / 获取选中数量
--- @return number Selected count / 选中数量
function _M.get_selected_count()
    local count = 0
    for _ in pairs(state.selected_ids) do
        count = count + 1
    end
    return count
end

-- ============================================================================
-- Sorting / 排序
-- ============================================================================

--- Apply current sort / 应用当前排序
function _M.apply_sort()
    table.sort(state.emails, function(a, b)
        if state.sort_by == "date" then
            local time_a = a.timestamp or 0
            local time_b = b.timestamp or 0
            if state.sort_order == "desc" then
                return time_a > time_b
            else
                return time_a < time_b
            end
        elseif state.sort_by == "from" then
            return (a.from or "") < (b.from or "")
        elseif state.sort_by == "subject" then
            return (a.subject or "") < (b.subject or "")
        end
        return false
    end)
end

--- Set sort field / 设置排序字段
--- @param field string Field name / 字段名
function _M.set_sort(field)
    if state.sort_by == field then
        -- Toggle order if same field / 同字段则切换顺序
        state.sort_order = state.sort_order == "desc" and "asc" or "desc"
    else
        state.sort_by = field
        state.sort_order = "desc"
    end
    _M.apply_sort()
end

-- ============================================================================
-- Event Listeners / 事件监听
-- ============================================================================

--- Register email selection callback / 注册邮件选择回调
--- @param callback function Callback function / 回调函数
function _M.on_email_selected(callback)
    table.insert(state.listeners.email_selected, callback)
end

--- Register email action callback / 注册邮件操作回调
--- @param callback function Callback function / 回调函数
function _M.on_email_action(callback)
    table.insert(state.listeners.email_action, callback)
end

--- Register selection change callback / 注册选择变更回调
--- @param callback function Callback function / 回调函数
function _M.on_selection_changed(callback)
    table.insert(state.listeners.selection_changed, callback)
end

-- ============================================================================
-- Rendering / 渲染
-- ============================================================================

--- Format date for display / 格式化日期显示
--- @param timestamp number Unix timestamp / Unix 时间戳
--- @return string Formatted date / 格式化的日期
function _M.format_date(timestamp)
    if not timestamp then return "" end
    local diff = os.time() - timestamp
    if diff < 3600 then
        return math.floor(diff / 60) .. "m ago / 分钟前"
    elseif diff < 86400 then
        return math.floor(diff / 3600) .. "h ago / 小时前"
    else
        return os.date("%m-%d", timestamp)
    end
end

--- Render email list HTML / 渲染邮件列表 HTML
--- @param lang string Language code ("zh" or "en") / 语言代码
--- @return string HTML content / HTML 内容
function _M.render(lang)
    lang = lang or "zh"
    local html = {}

    -- List header / 列表头部
    table.insert(html, '<div class="mail-list">')
    table.insert(html, '    <div class="mail-list-header">')
    table.insert(html, string.format(
        '        <span class="select-all">%s</span>',
        lang == "zh" and "全选" or "Select All"
    ))
    table.insert(html, string.format(
        '        <span class="selected-count">%d %s</span>',
        _M.get_selected_count(),
        lang == "zh" and "已选" or "selected"
    ))
    table.insert(html, '    </div>')

    -- Email rows / 邮件行
    table.insert(html, '    <div class="mail-list-body">')
    for _, email in ipairs(state.emails) do
        local is_selected = state.selected_ids[email.id] and " selected" or ""
        local is_current = state.current_email == email.id and " current" or ""
        local unread_class = email.read and "" or " unread"
        local starred = email.starred and "⭐" or ""
        local encrypted = email.encrypted and "🔒" or ""

        table.insert(html, string.format(
            '        <div class="mail-item%s%s%s" data-id="%s">',
            is_selected, is_current, unread_class, email.id
        ))

        -- Sender / 发件人
        table.insert(html, string.format(
            '            <div class="mail-from">%s %s</div>',
            email.from_name or email.from or "",
            starred .. encrypted
        ))

        -- Subject and preview / 主题和预览
        table.insert(html, string.format(
            '            <div class="mail-subject">%s</div>',
            email.subject or (lang == "zh" and "(无主题)" or "(No Subject)")
        ))

        -- Date / 日期
        table.insert(html, string.format(
            '            <div class="mail-date">%s</div>',
            _M.format_date(email.timestamp)
        ))

        table.insert(html, '        </div>')
    end
    table.insert(html, '    </div>')

    table.insert(html, '</div>')

    return table.concat(html, "\n")
end

return _M
